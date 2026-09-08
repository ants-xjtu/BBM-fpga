# BBM v2 与传统 Evict-DT 的硬件实现对比

本文对比 `bbm_v2` 与传统 evict 模型的 Dynamic Threshold（DT）实现，重点说明 BBM 的硬件组织和相对增量。正文严格分为三个部分：

1. 并行架构；
2. BBM 如何计算队列权重，以及如何按权重区分 DRAM 带宽；
3. 如何以 proactive 方式使用 DRAM。

**对比口径。**

传统 evict-DT 在仓库中由 `motivation_*_dt_v2` 系列分支实现。下文选用 `motivation_3_dt_v2` 作为代表：它和对应 BBM 场景分支成对存在，普通 VOQ 走标准 evict-DT 路径。场景流量参数不计入 BBM 的算法增量。

传统模型的关键定义是：**被接受的新包一律先写 SRAM；当 VOQ 被判为拥塞后，再从 SRAM VOQ 选出旧包，读出 SRAM cell 并批量写入 DRAM。** 下文仅以该传统 eviction 路径为基线。

代码位置使用 `分支:文件:行号` 表示，例如 `bbm_v2:rtl/congestion_manager.sv:594-637`。

| 对比项 | 传统 evict-DT | BBM v2 |
| --- | --- | --- |
| 新包存放 | 被接受的新包全部先写 SRAM | 准入时直接选择 SRAM 或 DRAM |
| VOQ 组织 | 每端口独立的 SRAM VOQ 与 DRAM VOQ | 每端口一个 unified VOQ，PD 的 `location` 位标记 SRAM/DRAM |
| DRAM 使用路径 | SRAM 入队后，拥塞时批量 eviction 到 DRAM | 入口 cell 可绕过 SRAM，直接进入 wbuffer/DRAM |
| 拥塞队列处理 | 固定 batch + round-robin eviction | 每 VOQ 并行计算 `lambda`、`mu`、`step` 和 `rank` |
| DRAM 写请求队列 | 普通 FIFO | 按 rank 排序的 PIFO |
| 带宽区分 | 不区分 VOQ 权重 | 小 step/小 rank 的 VOQ 获得更高的竞争态 DRAM 写服务份额 |
| 物理 HBM 后端 | 8 路 AXI/HBM 并行 | 保持不变；BBM 不把 VOQ 静态绑定到 AXI 通道 |

## 第一部分：并行架构

### 1.1 传统 evict-DT：串联的 SRAM-first 两级缓存

传统 DT 的数据路径如下：

```mermaid
flowchart LR
    IN[Ingress packet/cell] --> J[DT ADMIT/DROP]
    J -->|ADMIT| SRAM[(SRAM)]
    SRAM --> SQ[每端口 SRAM VOQ]
    SQ -->|正常发送| TX[Port TX]
    SQ -->|CONGEST 后 batch eviction| E[sram_to_dram_credit_scheduler]
    E --> SD[sram_to_dram_dequeue]
    SD --> DQ[DRAM bucket / 每端口 DRAM VOQ]
    DQ --> TX
```

传统 `sram_enqueue` 只有一位 `admission_grant_map`。`ADMIT` 时整个包逐 cell 写 SRAM，`DROP` 时只消费输入数据，不存在入口 `dram_write_en` 分支（`motivation_3_dt_v2:rtl/sram_enqueue.sv:32-43,64-116`）。

`queue_manager` 为每个端口并行实例化两套描述符队列：

- `sram_queue_manager` 保存 SRAM PD，核心字段为 `{sram_start_buffer, location=0, port, cell_num}`；
- `dram_queue_manager` 保存 DRAM PD，核心字段为 `{wbuffer, bucket, location=1, port, cell_num}`。

见 `motivation_3_dt_v2:rtl/queue_manager.sv:117-171`。当 `congestion_manager` 把 VOQ 标成 `CONGEST` 后，`sram_to_dram_credit_scheduler` 才从 SRAM VOQ 中选择 PD。它要求新 batch 开始时 `sram_voq_depth >= PACKED_PD_NUM`，按端口 round-robin 选择，并连续搬完默认 4 个 PD（`motivation_3_dt_v2:rtl/sram_to_dram_credit_scheduler.sv:93-127,145-203`）。随后，`sram_to_dram_dequeue` 把 PD 展开为逐 cell SRAM 读请求。

因此传统 evict-DT 的片外路径会额外消耗一次 SRAM 写和一次 SRAM 读，并与正常 SRAM→Port 读取竞争 SRAM 读口。`sram_dequeue_scheduler` 用 wbuffer credit 和 port-read credit 约束两条路径，并在包/batch 边界仲裁（`motivation_3_dt_v2:rtl/sram_dequeue_scheduler.sv:110-179,183-220`）。

### 1.2 BBM：入口分流的 SRAM/DRAM 并行路径

BBM 把存放位置的选择前移到 ingress 准入阶段：

```mermaid
flowchart LR
    IN[Ingress packet/cell] --> AC[congestion_manager<br/>四路准入]
    AC -->|ENQ_SRAM| SP[SRAM write path]
    AC -->|ENQ_DRAM| DP[DRAM write path]
    AC -->|AQM_DROP / DT_DROP| DROP[Drop]
    SP --> UQ[每端口 unified VOQ]
    DP --> WB[wbuffer + bucket]
    DP --> UQ
    UQ --> EG[统一 egress scheduler]
    WB --> HBM[DRAM/HBM]
    HBM --> EG
```

`buffer_manager` 顶层新增独立的 `sram_enqueue` 实例，并同时连接 SRAM 与 DRAM 两条数据路径：

- `ENQ_SRAM`：拉高 `sram_write_en`，cell 写入片上 SRAM；
- `ENQ_DRAM`：拉高 `dram_write_en`，同一个 `cell_in` 直接送入 `dram_packet_buffer`。

连接关系见 `bbm_v2:rtl/buffer_manager.sv:223-259`，执行状态机见 `bbm_v2:rtl/sram_enqueue.sv:65-98`。

这里的“并行”表示两条物理执行路径并存，并由包级判决选择，而不是说同一个单入口可以在一个周期接收两个包。它消除了传统 DT 的强制串联关系：进入 DRAM 的包无需先写 SRAM，也无需随后从 SRAM 读出。

### 1.3 Unified VOQ 保证两种存储位置的包顺序

入口直接分流后，同一个输出端口的相邻包可能分别位于 SRAM 和 DRAM。若继续使用传统的两套 VOQ，出口必须额外恢复跨存储层的到达顺序。BBM 因此新增 `unified_queue_manager`：

- 每个端口只维护一个 FIFO；
- SRAM PD 和 DRAM PD 按产生顺序写入同一 FIFO；
- PD 中的 `location` 位区分数据位置；
- `port_tx_credit_scheduler` 只调度 unified VOQ 的队首 PD。

SRAM/DRAM PD 的封装见 `bbm_v2:rtl/unified_queue_manager.sv:62-94`，8 个端口 FIFO 的 generate 结构见 `:96-134`，替换关系见 `bbm_v2:rtl/queue_manager.sv:107-140`。

BBM 同时关闭传统搬移链路：

```systemverilog
assign sram_to_dram_dequeue = 1'b0;
```

见 `bbm_v2:rtl/queue_manager.sv:143`。`traffic_manager` 中原来的 `sram_to_dram_dequeue` 实例仍保留，但不会收到有效搬移请求。出口 `port_tx_credit_scheduler` 仍在端口之间 round-robin，不过只面对一组 unified PD 输入（`bbm_v2:rtl/queue_manager.sv:145-174`，`bbm_v2:rtl/port_tx_credit_scheduler.sv:121-180`）。

这一变化不只是少一个 FIFO：架构从“先入 SRAM、后台分层搬移”变成“入口决定物理层级、统一逻辑队列维持顺序”。

### 1.4 并行数据路径的硬件组织与增量

第一部分所说的并行，核心是 **SRAM 与 DRAM 两条可直接选择的数据路径同时存在**。入口对一个包只作一次存放位置选择；选中 SRAM 时直接写 SRAM，选中 DRAM 时直接写 wbuffer 并进一步写入 DRAM，不再执行“先写 SRAM、再从 SRAM 搬出”的串联过程。两条路径产生的 PD 都进入同一端口的 unified VOQ，因此存储位置不同不会破坏包的到达顺序。

相对传统 evict-DT，这一数据路径的硬件变化集中在以下几项：

| 增量 | 关键文件 | 作用 |
| --- | --- | --- |
| 入口 SRAM/DRAM 四路判决 | `congestion_manager.sv`、`sram_enqueue.sv` | 在包到达时直接选择 SRAM、DRAM 或丢弃 |
| 直接 DRAM 写入接口 | `sram_enqueue.sv`、`dram_packet_buffer.sv` | 让 ingress cell 绕过 SRAM，直接进入 wbuffer/DRAM 路径 |
| Unified VOQ | `unified_queue_manager.sv`、`queue_manager.sv` | 将 SRAM PD 与 DRAM PD 按到达顺序放入同一逻辑队列 |
| 关闭后台 eviction | `queue_manager.sv` | 取消传统 SRAM→DRAM 搬移请求，避免额外 SRAM 读写与读口竞争 |

因此，第一部分的架构增量可以概括为：**在入口建立 SRAM/DRAM 直接并行放置能力，再用统一逻辑队列连接两种物理存储。** 如何选择 DRAM 队列、如何形成权重以及如何调度 DRAM 写带宽，属于第二部分的控制机制。

## 第二部分：BBM 如何计算队列权重，并按权重区分 DRAM 带宽

### 2.1 权重控制面的逐 VOQ 并行组织

`congestion_manager` 为每个端口增加四组 BBM 状态：

- `lambda[i]`：该 VOQ 测量窗口内的入队 cell 事件数；
- `mu[i]`：该 VOQ 测量窗口内的出队 cell 事件数；
- `step[i]`：由净增长量得到的虚拟 rank 步长；
- `rank[i]`：该 VOQ 下一次 DRAM 准入使用的虚拟 rank。

这些数组与已有的 `sram_voq_len_reg[i]`、`voq_len_reg[i]` 和 `voq_state_reg[i]` 一起，在常量边界 `for` 循环中更新。综合时循环通常展开成每 VOQ 一套计数器、比较器和寄存器，所以 8 个 VOQ 可以同周期统计和更新，而不是逐队列扫描（`bbm_v2:rtl/congestion_manager.sv:551-637`）。

`step_lut` 在源码中是一份逻辑 ROM，但每个 VOQ 同周期可能用不同地址读取。Vivado 可能为多读口复制 LUT 逻辑，因此实际 LUT/布线成本应以综合报告为准，不能简单按“一个 128×8 ROM”估算。

### 2.2 以 cell 活动量测量到达和服务

BBM 对每个 VOQ 使用以下事件：

```text
arrival_i = sram_write_en_reg[i] OR dram_write_en_reg[i]
service_i = sram_read_en_reg[i]  OR dram_read_en_reg[i]
```

有入队 cell 时 `lambda[i]` 加一，有从 SRAM 或 DRAM 向端口读出的 cell 时 `mu[i]` 加一。这里统计的是 cell 活动，不是包数。SRAM→DRAM 的内部搬移不作为端到端 service；在 BBM 中该搬移路径本身也已关闭（`bbm_v2:rtl/congestion_manager.sv:607-637`）。

测量窗口是固定活动量而非固定周期。当旧值满足 `lambda[i] + mu[i] < 127` 时继续累计；达到边界后计算一次 step，并把边界周期的新事件作为下一窗口的初值。这样空闲 VOQ 不会只因时间流逝而反复更新，窗口边界事件也不会丢失。

### 2.3 step 是权重倒数，而不是直接权重

定义净增长：

```text
d_i = max(lambda_i - mu_i, 1)
```

`scripts/generate_inverse.py` 离线生成 128 项、每项 8 bit 的 ROM：

```text
step_i = min(floor((128 × 2^4) / d_i), 255)
       = min(floor(2048 / d_i), 255)
```

见 `bbm_v2:scripts/generate_inverse.py:7-26`。RTL 在 `lambda <= mu` 时查地址 0，否则用 `lambda-mu` 作为地址（`bbm_v2:rtl/congestion_manager.sv:594-637`）。典型值为：

| `lambda-mu` | `step` | 含义 |
| ---: | ---: | --- |
| `<= 0` | 255 | 队列不增长，rank 推进最快，隐式权重最低 |
| 16 | 128 | 中等压力 |
| 32 | 64 | 较高压力 |
| 127 | 16 | 净增长最快，rank 推进最慢，隐式权重最高 |

这些点由 `bbm_v2:sim/bbm_step_lut_tb.sv:73-102` 和 ROM 内容共同确认。

源码没有名为 `weight` 的寄存器。`step` 是虚拟完成时间的增量，可将有效权重理解为：

```text
weight_i ∝ 1 / step_i ∝ max(lambda_i - mu_i, 1)
```

因此要注意数值方向：队列压力越大，step 越小，权重反而越高。由于 step 上限饱和为 255，`lambda-mu` 在 1～8 左右的低压力区间会得到相同 step，不再进一步区分。

### 2.4 每 VOQ rank 的推进

每个 VOQ 保存 `rank[i]`。新包申请准入时先计算：

```text
request_rank_i = max(rank_i, min_rank)
```

`min_rank` 是最近一次从写 PIFO 弹出的 rank，用作全局虚拟时间下界，避免长期空闲队列重新活跃时携带过旧的小 rank。若新包最终判为 `ENQ_DRAM`：

```text
current_rank <- request_rank_i
rank_i       <- request_rank_i + step_i
```

若包进入 SRAM，则不推进 rank；当 `voq_len_reg[i]==0` 时将该 VOQ 的 rank 清零（`bbm_v2:rtl/congestion_manager.sv:379-429`）。

`current_rank` 经 `buffer_manager -> dram_packet_buffer -> dram_enqueue -> dram_control_unit` 送到写 PIFO。PIFO 弹出时把 `rrank` 更新为新的 `min_rank`，同时组合输出当前中位 `median_rank` 返回准入端（`bbm_v2:rtl/dram_control_unit.sv:407-434`）。

### 2.5 PIFO 将虚拟 rank 转成相对写带宽

传统 evict-DT 的 DRAM 写请求进入普通 FIFO，到达顺序决定服务顺序（`motivation_3_dt_v2:rtl/dram_control_unit.sv:403-417`）。在更上游，传统 eviction scheduler 也只是固定 4-PD batch 和端口 round-robin，没有 per-VOQ 权重。

BBM 用 `fwft_pifo` 替换写 FIFO：

```systemverilog
.wdata({wr_dram_bucket_addr, wr_wbuffer_addr}),
.wrank(current_rank),
.rrank(min_rank_candidate),
.current_rank_median(median_rank)
```

见 `bbm_v2:rtl/dram_control_unit.sv:407-425`。PIFO 按 rank 从小到大排序，每次弹出当前最小 rank。

例如持续积压的 A、B 两队列 step 分别为 32 和 128，它们的理想 rank 序列近似为：

```text
A: 0, 32, 64, 96, 128, 160, ...
B: 0, 128, 256, 384, ...
```

A 的 rank 更密集，在两者都持续有请求时，会更频繁地位于 PIFO 前部。长期写服务份额可近似写成：

```text
share_i ≈ (1 / step_i) / Σ_j(1 / step_j)
```

所以示例中 A 的理想竞争态写服务份额约为 B 的 4 倍。这是虚拟时钟/PIFO 形成的相对服务比例，不是硬编码的绝对带宽保证。

在硬件组织上，DRAM 前端保留两条请求流：读请求进入普通 `fwft_fifo`，写 bucket 请求进入新增的 `fwft_pifo` 并携带 16-bit rank。两条请求流在 `read_first_scheduler` 汇合；存在读请求时优先服务读，否则才弹出写 PIFO（`bbm_v2:rtl/dram_control_unit.sv:407-481`，`bbm_v2:rtl/read_first_scheduler.sv:72-107`）。因此权重只重排写请求，不改变原有 read-first 策略。

PIFO 内部使用并行比较结构：新 rank 与所有有效 `pf_prio[i]` 同时比较，经优先编码得到插入位置，再由 generate 展开的寄存器阵列并行移动条目（`bbm_v2:rtl/pifo.sv:171-220,316-330`）。默认 `WBUFFER_ADDR_WIDTH=8`、`BATCH_SIZE=16`、`NUMPIFO=DEPTH/BATCH=16`，即排序 16 个 bucket 请求，而不是 256 个单 cell。

### 2.6 median rank 在 wbuffer 紧张时进行二次筛选

PIFO 的 `median_rank` 定义为当前有序数组中间项 `pf_prio[pf_cnt/2]`（`bbm_v2:rtl/pifo.sv:40-45`）。BBM 的 DRAM admission 条件为：

```text
VOQ 已处于 CONGEST
AND (wbuffer 未过半 OR request_rank < median_rank)
AND wbuffer 保留一个整包的安全余量
AND step != 0
```

对应 `bbm_v2:rtl/congestion_manager.sv:381-388`。默认 `WBUFFER_ADDR_WIDTH=8`、`PD_CELL_NUM=4` 时：

- `wbuffer_usage < 128`：所有满足其他条件的拥塞 VOQ 都可直接入 DRAM；
- `128 <= wbuffer_usage < 251`：只允许 `request_rank < median_rank` 的较高权重请求；
- `wbuffer_usage >= 251`：停止新的直接 DRAM 准入；
- 复位后 step 为 0，在完成第一个统计窗口前不直接入 DRAM。

因此 BBM 有两层队列区分：

1. **准入层**：wbuffer 紧张时，较小 rank 的 VOQ 更容易获得 DRAM 缓冲空间；
2. **服务层**：已经进入写队列后，较小 rank 的 bucket 更早获得 HBM 写服务。

### 2.7 “区分 DRAM 带宽”的准确边界

BBM 没有为每个 VOQ 静态分配 AXI 通道，也没有 per-VOQ 令牌桶。权重主要控制 DRAM 写 admission 和写请求次序：

- DRAM 读请求仍使用普通 FIFO，且 read-first 调度优先于写请求；
- 一个 PIFO 项对应一个聚合后的 16-cell bucket，不是一个字节或 AXI beat；
- 实际比例还受 wbuffer、PIFO 深度、HBM backpressure、读流量和各队列是否持续积压影响；
- 8 路 HBM 后端继续按地址静态 striping，不读取 VOQ 权重。

所以更准确的表述是：**BBM 按队列权重区分共享 DRAM 写服务机会，进而形成不同的竞争态写带宽份额；它不提供物理通道级硬隔离，也不对 DRAM 读带宽做同样的加权。**

物理 HBM 并行层本身没有因 BBM 改变。`hbm_manager` 仍默认实例化 8 个 `wr_engine`，`dram_load_balance` 仍按编码地址分发请求，并把 4096-bit cell 切为 8 个 512-bit chunk（`bbm_v2:rtl/hbm_manager.sv:3-18,163-281`，`bbm_v2:rtl/dram_load_balance.sv:50-63,99-160`）。BBM 增加的是多通道之前的队列感知调度，而不是更多 HBM 通道。

### 2.8 权重与带宽控制的主要硬件增量

| 增量 | 关键文件 | 作用 |
| --- | --- | --- |
| 每 VOQ `lambda/mu/step/rank` | `congestion_manager.sv` | 动态估计队列压力并构造权重 |
| step ROM 与生成脚本 | `fpga/bbm_step.mem`、`scripts/generate_inverse.py` | 查表实现倒数，避免运行时除法器 |
| rank 反馈环 | `buffer_manager.sv`、`dram_packet_buffer.sv`、`dram_enqueue.sv`、`dram_control_unit.sv` | 在准入与写请求队列之间传递 `current/min/median_rank` |
| 写请求 PIFO | `fwft_pifo.sv`、`pifo.sv` | 按 rank 排序写 bucket |
| 专用验证 | `bbm_step_lut_tb.sv`、`bbm_dt_evict_table_tb.sv`、`pifo_tb.sv`、`fwft_pifo_tb.sv` | 验证 step、提前阈值和 PIFO 行为 |

## 第三部分：proactive 方式使用 DRAM

### 3.1 传统 evict-DT 为什么是 reactive

传统 DT 的入口只接受或丢弃，准入顺序为（`motivation_3_dt_v2:rtl/congestion_manager.sv:321-355`）：

```text
1. voq_len + packet_cells > AQM_DROP_TH × PD_CELL_NUM -> DROP
2. free_sram_cells <= packet_cells                    -> DROP
3. sram_voq_len + packet_cells > 2 × free_sram_cells -> DROP
4. 其他                                               -> ADMIT SRAM
```

被接受的包全部先写 SRAM。普通 VOQ 只有在以下条件成立后才变为 `CONGEST`：

```text
voq_len > LOW_EVICT_TH
AND sram_voq_len > free_sram_cells
```

退出条件为 `voq_len <= LOW_EVICT_TH`（`motivation_3_dt_v2:rtl/congestion_manager.sv:357-389`）。进入 `CONGEST` 后，后台 scheduler 才从已经写入 SRAM 的队列中批量取出 PD，经 SRAM 读口搬到 DRAM。

这种方式是在 SRAM 已经形成足够积压后再搬移：启动条件固定，所有队列相同，而且迁移本身占用 SRAM 读带宽。

### 3.2 BBM 用 step 自适应地提前进入 DRAM 状态

BBM 保留 `STABLE/CONGEST` 两态，但把进入拥塞的 SRAM 条件改为：

```text
sram_voq_len_i > free_sram_cells >> shift(step_i)
```

`dt_evict_th_table` 把 step 映射为右移量（`bbm_v2:rtl/congestion_manager.sv:352-368,453-478`）：

| step 范围 | 右移量 | 进入拥塞的 SRAM 阈值 | 对应净增长 |
| --- | ---: | ---: | --- |
| `16..31` | 2 | `free_sram_cells / 4` | 约 `lambda-mu=65..127`，最快增长 |
| `32..95` | 1 | `free_sram_cells / 2` | 约 `lambda-mu=22..64`，中等增长 |
| `0..15`、`96..255` | 0 | `free_sram_cells` | 初始或低增长，退化为原 eviction 阈值 |

`voq_len > LOW_EVICT_TH` 仍是必要条件，避免短队列只因瞬时估计而进入 DRAM；退出条件也仍是 `voq_len <= LOW_EVICT_TH`。专用 testbench 用 `free_sram_cells=400` 验证 step 0、32、16 分别对应严格大于 400、200、100 的触发点（`bbm_v2:sim/bbm_dt_evict_table_tb.sv:112-138`）。

这实现了 proactive 的第一步：预测意义上的“未来 SRAM 压力”越大，越早把 VOQ 标成可用 DRAM，而不等所有队列共同使用固定阈值。

### 3.3 四路准入把新包直接送入 DRAM

BBM 将一位 `ADMIT/DROP` 扩展为 2-bit 四路结果：

```text
AQM_DROP = 00
DT_DROP  = 01
ENQ_SRAM = 10
ENQ_DRAM = 11
```

最终决策优先级是（`bbm_v2:rtl/congestion_manager.sv:389-403`）：

```text
1. 超过 AQM 总队列上限                     -> AQM_DROP
2. CONGEST 且通过 rank/wbuffer/step 门控    -> ENQ_DRAM
3. SRAM 物理空间不足                        -> DT_DROP
4. SRAM 动态准入阈值（2 × free SRAM）被突破 -> DT_DROP
5. 其他                                     -> ENQ_SRAM
```

关键点是 `ENQ_DRAM` 的优先级高于 SRAM full 和 SRAM DT drop。一旦 VOQ 被提前标为 `CONGEST` 且 DRAM 门控允许，即使 SRAM 尚未满，新包也会主动绕过 SRAM；这既提前利用了 DRAM，也可在 SRAM 压力本应导致丢包时利用片外容量接住数据。

若 VOQ 已拥塞但 DRAM 门控暂时失败，BBM 仍会继续检查 SRAM；只要 SRAM 空间和 DT 准入阈值允许，就回退 `ENQ_SRAM`，而不是仅因提前进入拥塞状态立即丢包。

### 3.4 proactive 数据路径的具体状态机

`sram_enqueue` 新增 `PD_ENQ_DRAM` 和 `PD_ENQ_DRAM_LAST` 两个状态（`bbm_v2:rtl/sram_enqueue.sv:42-54`）。`PD_JUDGE` 根据准入结果选择：

```text
ENQ_SRAM: sram_write_en=1, dram_write_en=0
ENQ_DRAM: sram_write_en=0, dram_write_en=1
DROP:     sram_write_en=0, dram_write_en=0
```

随后整个包保持在对应状态，确保包内所有 cell 走同一存储路径（`bbm_v2:rtl/sram_enqueue.sv:73-142,169-253`）。完整直写链路为：

```text
pkt_valid && next_pkt
  -> congestion_manager 计算四路准入
  -> admission_grant_map[port] = ENQ_DRAM
  -> sram_enqueue.PD_JUDGE / PD_ENQ_DRAM
  -> cell_write_to_dram + dram_write_en
  -> dram_packet_buffer
  -> 每 cell 分配 wbuffer
  -> 每 16 cells 聚成 bucket
  -> 生成 DRAM PD 写入 unified VOQ
  -> bucket 写请求携带 rank 进入 PIFO
```

`dram_enqueue` 在 batch 第一个 cell 申请 bucket，每个 cell 申请一个 wbuffer 地址，在 `batch_cnt==PACKED_CELL_NUM-1` 时产生 `dram_enqueue`（`bbm_v2:rtl/dram_enqueue.sv:59-104`）。这条路径完全绕过 SRAM 数据阵列和 SRAM eviction scheduler。

### 3.5 一次 proactive 决策示例

假设一个 VOQ 在活动量窗口内测得 `lambda=100`、`mu=27`：

1. `d=73`，查表得到 `step=floor(2048/73)=28`。
2. step 28 落入 `16..31`，进入拥塞的 SRAM 阈值从 `free_sram_cells` 降为 `free_sram_cells/4`。
3. 当 `voq_len > LOW_EVICT_TH` 且该 VOQ 的 SRAM 占用刚超过剩余 SRAM 的四分之一时，状态便切为 `CONGEST`。
4. 下一包计算 `request_rank=max(rank_i,min_rank)`。若 wbuffer 未过半，或该 rank 小于 PIFO 中位数，并且保留空间充足，则判为 `ENQ_DRAM`。
5. 包的 cell 直接进入 wbuffer，不发生 SRAM 写/读；形成 bucket 后以 `current_rank` 进入 PIFO。
6. `rank_i` 增加 28。小步长使该 VOQ 后续 rank 更密集，在与低压力队列竞争时更早得到 DRAM 写服务。

闭环可概括为：

```text
快速净增长
  -> 小 step / 高隐式权重
  -> 更低的 DRAM 启用阈值
  -> 更早直接准入 DRAM
  -> 更密集的 rank
  -> PIFO 中更靠前
  -> 更高的竞争态 DRAM 写服务份额
```

### 3.6 实现边界与验证重点

- **统计、rank 与调度粒度不同**：`lambda/mu` 按 cell 事件计数，`rank` 在每个直接 DRAM 准入包上推进，PIFO 项则在 16-cell bucket 完成时产生。实验分析必须区分三种粒度。
- **bucket 的 rank 锁存**：`dram_enqueue` 的 `next_rank` 直接等于输入 `current_rank`，没有在 bucket 第一个 cell 处单独锁存（`bbm_v2:rtl/dram_enqueue.sv:80-84`）。若一个 bucket 可能混合多个包或端口，需要确认完成时 rank 与 bucket 所属 VOQ 一致，或增加显式锁存。
- **有限位宽回绕**：`rank/min_rank/median_rank` 默认 16 bit，当前使用普通无符号加法和比较，没有显式 wrap-around 处理；长时间压力测试应覆盖回绕。
- **PIFO 容量保护**：默认仅有 16 个 bucket 排序槽，`fwft_pifo` 没有向上游返回独立的写就绪信号；安全性依赖 wbuffer 水位门控和系统级不超额约束，应专门验证满队列边界。
- **中位数空队列语义**：`median_rank` 直接读取排序阵列的 `pf_prio[pf_cnt/2]`。复位后 step=0 会阻止过早 DRAM 准入，但仍应在仿真中覆盖 PIFO 空/近空时的中位数反馈。
- **调试接口残留**：`read_first_scheduler.wbuffer_rank` 在 `bbm_v2` 中声明但未赋值/未连接；原 `d_dram_write_queue_len` 也没有从 PIFO 获得 depth。这两项当前不参与功能逻辑，但会影响调试观测完整性。
- **读带宽未加权**：read-first 策略和普通读 FIFO 保持不变；不能把当前实现描述成对 DRAM 总读写带宽都提供 per-VOQ weighted fairness。

### 3.7 总结

传统 evict-DT 的核心是“所有包先进入 SRAM，固定阈值检测到拥塞后再批量搬到 DRAM”；BBM v2 的核心是“并行估计每个 VOQ 的净增长，在入口选择 SRAM/DRAM，并用 unified VOQ 保序，再以虚拟 rank/PIFO 区分共享 DRAM 写服务”。

所以 BBM 的硬件增量不是增加更多 DRAM 控制器，而是在既有 8 路 HBM 数据面之前增加一个按 VOQ 感知的闭环控制层。该闭环同时回答三个问题：**哪个队列应提前使用 DRAM、wbuffer 紧张时优先接收谁、多个已准入写请求中先服务谁。**
