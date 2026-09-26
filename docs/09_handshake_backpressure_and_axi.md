# 握手、反压、Credit 与 AXI 适配设计

本文从设计角度说明项目如何连接不同处理速率的模块、承受下游停顿，以及避免在途数据超过缓冲容量。重点是当前 RTL 的机制及适用条件，不讨论布局布线时序数值。

文中区分**现有实现**、由代码归纳的**设计作用**和扩展时应遵守的**设计原则**。存在 FIFO、credit 或 skid buffer，不等于已经证明任意反压场景都正确。

## 1. 当前架构与有效参数

当前入口可直接选择 SRAM 或 DRAM/wbuffer，描述符进入 unified VOQ；`queue_manager` 将 `sram_to_dram_dequeue` 固定为零。因此，源码保留的后台 eviction 分支不等于当前有对应流量。

| 参数/粒度 | 当前板级配置 | 含义 |
| --- | ---: | --- |
| `CELL_DATA_WIDTH` | 4096 bit | 一个 cell 为 512 B |
| `PD_CELL_NUM` | 16 | 当前固定包长为 16 个 cell |
| `PACKED_PD_NUM / PACKED_CELL_NUM` | 1 / 16 | 一个 bucket 对应一个这样的包 |
| `WBUFFER_CREDITS` | 256 | wbuffer 的 cell 额度 |
| prefetch 地址空间 | 512 cell | `PREFETCH_ADDR_WIDTH=9` |
| `PORT_BUFFER_CREDITS` | 64/端口 | 8 个端口各自的出口预取额度 |
| `READ_DATA_FIFO_DEPTH` | 64 | SRAM 返回路径的 FIFO 配置深度 |
| `AXI_PORT_NUM` | 8 | 活跃 HBM AXI 通道数 |
| `CHUNK_DATA_WIDTH` | 512 bit | 每个通道处理的 cell 片段，为 64 B |
| `HBM_DATA_WIDTH` | 256 bit | 一个 AXI 数据 beat 为 32 B |
| `TXN_DATA_WIDTH` | 4096 bit | 一笔后端 burst 为 512 B |

这里使用板级参数，不能混用叶模块默认值。代码依据：[hb_switch.sv](../rtl/hb_switch.sv) 的板级参数（约 300–335 行）、[queue_manager.sv](../rtl/queue_manager.sv) 的统一队列及第 143 行。

## 2. 握手语义：`rd` 不一定是读请求

本项目大量内部接口采用 `valid/rd` 或 `valid/rdy` 命名。分析时应先找出真正的接收事件：

```text
fire = valid && ready
```

`fire` 表示在当前时钟边沿接受一个传输单位。单位可能是 PD、cell、chunk、beat 或整个 batch 描述符。

| 接口/信号 | 实际含义 | 接受条件或注意点 |
| --- | --- | --- |
| FIFO `wdata_valid / wdata_rd` | 输入有效 / FIFO 能接收 | 两者同时为真才写入一项 |
| FIFO `rdata_valid / rdata_rd` | 队首有效 / 下游愿意消费 | 两者同时为真才弹出一项 |
| `req_valid / req_rdy` | 请求有效 / 接口可接收 | 接受请求不等于存储访问完成 |
| `pkt_valid / next_pkt` | 包描述符供应与接收控制 | 准入请求连接为 `pkt_valid && next_pkt` |
| `sram_read_to_tx_rd` | 已包含 valid、credit 和本地接收条件 | 更接近接受脉冲，并非独立于 valid 的纯 ready |
| `sram_write_en / sram_read_en` | SRAM 操作使能 | 没有逐操作 ready，依赖上游保证资源 |
| `increase_*_credit` | 一次额度归还事件 | 不是“下游目前可接收”的电平 |
| AXI `xVALID / xREADY` | 对应 AXI 通道的握手 | 各通道独立按握手推进 |

对要求源端保持的接口，`valid=1 && ready=0` 时，必须保留该项及全部附带信息，包括地址、端口、rank、last，直到被接受或复位。`req2axi` 的队首输出采用这种保持方式。

但不能仅凭名字把所有内部仲裁输出都视作严格 AXI 源端；有的内部接口是在接受边沿选择候选，见第 10 节。

代码依据：[fwft_fifo.sv](../rtl/fwft_fifo.sv) 的 `wr_en/rd_en`；[buffer_manager.sv](../rtl/buffer_manager.sv) 第 477 行；[sram_dequeue_scheduler.sv](../rtl/sram_dequeue_scheduler.sv) 第 113–135 行。

## 3. 三个层次的流控

| 机制 | 解决的问题 | 项目例子 |
| --- | --- | --- |
| 局部 ready/valid 与弹性寄存级 | 当前这一级能否接下一项 | `hybrid_buffer_interface`、DRAM 请求检查级 |
| FIFO / 两项浅缓冲 | 吸收短暂停顿，隔离消费节奏 | VOQ 出口、请求入口、分段/重组、回读仲裁输入 |
| Credit / 包级准入 | 为已承诺、尚未到达的数据预留容量 | egress credit、SRAM 返回 credit、wbuffer 额度 |

```mermaid
flowchart LR
    Q[VOQ 中的 PD] --> C[检查并扣除出口 credit]
    C --> B[每端口浅缓冲与调度]
    B --> R[分配 prefetch 地址并发读请求]
    R --> M[SRAM 或 HBM 读取]
    M --> F[回填 prefetch]
    F --> T[端口发送 cell]
    T -. 逐 cell 归还额度 .-> C
```

credit 使调度器不必等待一根从最终消费者逐级组合传回的 ready，才决定是否开始一个包。局部 FIFO 仍需要自己的握手；credit 也不能代替数据、地址、元数据之间的正确对应。

## 4. 单项弹性寄存级：数据已寄存，ready 仍可组合传播

`hybrid_buffer_interface` 的 DRAM request、write-data、read-data 通道都是单项弹性寄存级，可归纳为：

```systemverilog
// 等价结构示意，省略项目中的 TCQ 和具体位宽。
assign in_ready = !valid_reg || out_ready;
assign out_valid = valid_reg;
assign out_data = data_reg;

always @(posedge clk) begin
    if (!rst_n) begin
        valid_reg <= 1'b0;
    end
    else if (in_ready) begin
        valid_reg <= in_valid;
        if (in_valid)
            data_reg <= in_data;
    end
end
```

- 本级为空时，可以接收一项，即使下游暂时不接收。
- 本级有数据且下游接收时，可以同拍交出旧项并接收新项。
- 本级有数据且下游停顿时，保持数据和 valid。

DRAM 控制链也采用同类逻辑：

```systemverilog
assign req_sched_rd = !req_sched_valid_reg || req_checked_rd;
assign req_checked_rd = !req_checked_valid_reg || req_splitted_rd;
```

这些寄存器隔离了前向数据。但各级都占用时，下游 ready 仍能通过多个 `!valid || ready` 表达式组合传回上游。因此，**增加数据寄存级和延迟反压反馈是两件事**。

代码依据：[hybrid_buffer_interface.sv](../rtl/hybrid_buffer_interface.sv) 第 86–96、149–198 行；[dram_control_unit.sv](../rtl/dram_control_unit.sv) 第 529–570 行。

## 5. 两项浅 FIFO 与项目中的 skid buffer

### 5.1 实际结构与隔离效果

多数 `*_skid_buffer*` 实例使用 `fwft_fifo`，配置为 `DEPTH=2, TYPE="distributed"`。该分支是寄存器数组，关键逻辑为：

```systemverilog
assign rdata       = ram[rd_ptr];
assign rdata_valid = (cnt != 0);
assign wdata_rd    = (cnt != DEPTH);

wire wr_en = wdata_valid && wdata_rd;
wire rd_en = rdata_valid && rdata_rd;
// cnt_next = cnt + wr_en - rd_en
```

输入 ready 只依赖**本地已寄存的占用计数**，不直接依赖当前的下游 ready。下游停止后，影响先体现为本地占用增加，再让上游停止。

它通过“本地容量状态 + 额外存储项”切断直接 ready 传播，并没有简单写成 `ready_reg <= downstream_ready`。

代码依据：[fwft_fifo.sv](../rtl/fwft_fifo.sv) 第 140–195 行。

### 5.2 两项缓冲如何吸收停顿

下表按边沿到来前的状态计算握手，队首为 A，后续输入为 B、C。

| 边沿 | 边沿前占用 | 下游 ready | 上游可写 | 动作 | 边沿后占用 |
| --- | ---: | ---: | ---: | --- | ---: |
| E0 | 1，含 A | 0 | 1 | 接收 B，保留 A | 2 |
| E1 | 2 | 0 | 0 | 保持 A、B | 2 |
| E2 | 2 | 1 | 0 | 交出 A | 1 |
| E3 | 1，含 B | 1 | 1 | 交出 B，同时接收 C | 1 |

第二项空间接住下游刚停顿时仍可被接受的输入。持续运行且未满时，可以同时读写。

当前实现的取舍是：**满时即使下游本拍会 pop，上游 ready 仍为低**。没有采用 `!full || pop` 的直通优化，因此满状态恢复时，上游要等本地计数更新；不能称为所有边界都无气泡。

### 5.3 与旁路型 skid buffer 的区别

常见 skid buffer 可以带空闲直通路径，平时直接转发，只在停顿时捕获额外数据。本项目这里主要是**固定两项 FIFO**：输入先写入存储，没有空 FIFO 时的输入到输出组合旁路。

FWFT 表示已有队首可以直接查看，不必先发一次读命令；不表示新输入一定零延迟穿过 FIFO。

| 位置 | 缓冲内容 | 作用 |
| --- | --- | --- |
| `unified_queue_manager` | PD | 深 VOQ 与后续调度之间暂存队首 |
| `port_tx_credit_scheduler` | 已扣 credit 的 PD | 分开逐端口取 PD 与统一仲裁 |
| `req2axi` | 地址、长度、类型 | 隔离上游请求与 AXI 地址 ready |
| `segmentation` | 完整 chunk | 下游逐 beat 消费时保持原始 chunk |
| `integration` | beat 与 last | 接住短时返回流，等待组装寄存器可用 |
| 两个 cell arbitrator | data 与 metadata | 每路独立缓冲，再选择一路输出 |
| `fwft_pifo` | 描述符与 rank | 将 PIFO 返回包装成队首消费接口 |

代码入口：[unified_queue_manager.sv](../rtl/unified_queue_manager.sv)、[port_tx_credit_scheduler.sv](../rtl/port_tx_credit_scheduler.sv)、[req2axi.sv](../rtl/req2axi.sv)、[segmentation.sv](../rtl/segmentation.sv)、[integration.sv](../rtl/integration.sv)、[fwft_pifo.sv](../rtl/fwft_pifo.sv)。

### 5.4 深 block FIFO 的容量含义不同

`fwft_fifo` 的 block 分支还有 `rdata_reg/rdata_valid_reg`，会提前把队首从 RAM 移入输出寄存器。其 `cnt`、`depth_reg` 和输出 valid 承担不同角色，判满使用 `cnt != DEPTH`。

容量核算要区分 RAM 内数据与已预取到输出寄存器的数据，不能照搬 distributed 分支，也不要未经验证就把额外输出槽位作为可用 credit。

代码依据：[fwft_fifo.sv](../rtl/fwft_fifo.sv) 第 24–38、49–62、100–133 行。

## 6. “把反压多打一拍”需要配套什么

### 6.1 延迟停止反馈意味着额外在途数据

下游停止后，上游如果还要过一拍才知道，已经获得发送许可的数据仍可能到达。必须预留空间保存它；不能只给 ready 加寄存器而保持原有容量和接收规则。

每拍最多继续到达 `R` 项、停止传播延迟 `L` 拍时，额外在途量的保守估计为 `R × L`。还必须计入此前已发出、未来必然返回的 RAM read、PIFO pop 或不可撤销的事务。

```text
已经占用的槽位 + 已承诺但尚未到达的数据 <= 可承接总容量
```

这是设计原则，不是本文声称当前每条通路都已完成形式证明。

### 6.2 本项目对应的三种做法

1. **两项 FIFO：**用本地占用状态停止上游，额外项吸收短暂停顿。
2. **整包 credit 预留：**接受 PD 时就为未来 cell 占用记账，后续读取不必逐步等待最终出口。
3. **寄存 credit 归还：**`prefetch_buffer_enqueue` 寄存 SRAM 返回 FIFO 的消费事件；`dram_control_unit` 寄存 `wbuffer_read_en`，然后归还对应 credit。

额度晚归还一拍通常只让上游暂时保守；额度过早归还可能允许两个事务共享一个容量预算。因此，**寄存归还事件与延迟停止信号不能混为一谈**。

代码依据：[prefetch_buffer_enqueue.sv](../rtl/prefetch_buffer_enqueue.sv) 第 64–70 行；[dram_control_unit.sv](../rtl/dram_control_unit.sv) 第 317–324 行。

### 6.3 延迟返回的生产者还需要 pending 预算

如果本拍发出 pop/read，下拍才出现返回 valid，仅检查“现在 FIFO 未满”还不够，必须计入已经发出且未返回的操作。

`fwft_pifo` 将输出 FIFO 的 `wdata_rd` 接给 PIFO 的 `pop`，而 PIFO 内部有 `FLOP_IDX=1` 的延迟。因此需要验证：

```text
FIFO 已占用项数 + 已发出且未返回的 pop 数 <= 接收容量
```

不能仅凭两项 skid FIFO 就断言任意停顿安全。连续 pop 与输出突然停顿的交界需要专门覆盖；这里记录容量检查条件，不将静态分析当作测试通过结论。

代码依据：[fwft_pifo.sv](../rtl/fwft_pifo.sv) 第 48–80 行；[pifo.sv](../rtl/pifo.sv) 的 `FLOP_IDX/pop_0_hit_del`。

## 7. 长链 credit：四份账本的单位与归还点

### 7.1 总表

| 账本 | 单位/初值 | 扣除或消耗 | 增加或归还 | 保护的对象 |
| --- | --- | --- | --- | --- |
| `egress_buffer_balance[p]` | cell，64/端口 | PD 进入本端口调度浅 FIFO 时扣 16 | 每发送一个 cell 加 1 | 该端口已承诺的 prefetch/出口容量 |
| `cell_tx_fifo_balance` | cell，64 | 接受 SRAM→TX 读请求时扣 1 | 返回 data/meta 离开 FIFO 时加 1 | SRAM 返回路径的在途与排队数据 |
| `wbuffer_balance` | cell，256 | 当前入口 `dram_write_en` 时扣 1 | wbuffer cell 被读出释放后加 1 | 写缓冲分配与使用额度 |
| `write_req_credit[k]` | 后端事务，0 | 事务的最后 chunk 交给 engine 后减 1 | engine 接受写请求时加 1 | 写数据与已送入 engine 的请求对应 |

最后一项表示“允许发送多少笔写事务的数据”，前三项主要表示剩余存储额度，不能使用同一种 free-space 解释。

### 7.2 出口 credit：整包预扣，逐 cell 归还

`port_tx_credit_scheduler` 的准入逻辑为：

```systemverilog
port_credit_grant[i] = (egress_buffer_balance[i] >= PD_CELL_NUM);
port_can_be_scheduled[i] = voq_pd_valid_in[i] && port_credit_grant[i];
decrease_egress_buffer_credit[i] = port_can_be_scheduled[i] && port_rdy[i];
```

`port_rdy` 来自本端口两项 PD FIFO 的写 ready。**PD 进入此缓冲时就扣额度**，无需等待统一仲裁、数据返回或开始发送。已经进入浅 FIFO、等待仲裁或正在预取的包都算在预留中。

```text
C_next = C - PD_CELL_NUM × reserve_packet + return_cell
```

同拍预扣与归还时，代码减 `PD_CELL_NUM - 1`。64 个 cell 额度、每包 16 个 cell，意味着账本最多承诺 4 个完整包的未归还额度，不表示每个局部 FIFO 都能存 4 个 PD。

`prefetch_buffer_manager` 按 `port_tx/cell_tx` 分发归还事件。这一映射由组合 `always @(*)` 驱动；虽然赋值使用 `<=`/部分 `#TCQ`，仍不是新增时钟寄存级。`cell_tx` 本身来自发送流水。

代码依据：[port_tx_credit_scheduler.sv](../rtl/port_tx_credit_scheduler.sv) 第 72–133 行；[prefetch_buffer_manager.sv](../rtl/prefetch_buffer_manager.sv) 第 138–153 行。

### 7.3 SRAM 返回 credit：包级门槛，逐 cell 扣除

SRAM 读操作发出后，数据会沿存储接口和返回流水到达 FIFO。不能等 FIFO 满了，再撤销已经发生的读操作。

`cell_tx_fifo_balance >= cell_tx_credit_req` 决定是否接受请求。`cell_tx_credit_req` 从 `PD_CELL_NUM` 开始，每接受一个 cell 请求减一，包结束后重装。它形成“开始一包时确保整包空间，之后跟踪剩余需求”的门槛。

余额本身每接受一个 cell 请求扣一，**不是首拍直接扣掉整个包**，与 egress credit 不同。

```text
接受 SRAM 读请求，扣返回 FIFO credit
  -> 请求与数据在途
  -> data/meta 进入返回 FIFO
  -> 两者共同交给下级仲裁缓冲
  -> 寄存归还事件
  -> 恢复读取额度
```

归还点是 `prefetch_buffer_enqueue` 中 SRAM data/meta 共同出队的 `sram_read_data_rd`。这里释放的是返回 FIFO 空间，不必等端口发送；后续 prefetch/出口容量由 egress credit 另行覆盖。

代码依据：[sram_dequeue_scheduler.sv](../rtl/sram_dequeue_scheduler.sv) 第 113–171 行；[prefetch_buffer_enqueue.sv](../rtl/prefetch_buffer_enqueue.sv) 第 58–70 行。

### 7.4 wbuffer 账本仍在使用，旧 eviction 分支已关闭

`wbuffer_balance` 位于 `sram_dequeue_scheduler` 内，但当前 `buffer_manager` 将扣除输入接到入口 `dram_write_en`。所以旧 eviction 被关闭后，**账本仍用于直接 DRAM 准入**。

```systemverilog
assign wbuffer_usage = WBUFFER_CREDITS - wbuffer_balance;
```

`wbuffer_usage` 是账本推导值，不是从 RAM/FIFO 直接读取的物理深度。`congestion_manager` 用它判断准入，并将 `容量 - PD_CELL_NUM - 1` 作为边界之一，留出一个包及额外余量。

wbuffer cell 被读出交给写出或命中返回流水时释放地址；`wbuffer_read_en` 寄存后归还 credit。**它不等待 AXI B 响应**，因此数据在释放后必须由后续流水/缓冲承接。

保留的 `wbuffer_credit_req` 是旧 eviction batch 门槛。应区分当前有效的 wbuffer 计数/准入与当前禁用的 eviction 调度。

代码依据：[buffer_manager.sv](../rtl/buffer_manager.sv) 第 320–325 行；[sram_dequeue_scheduler.sv](../rtl/sram_dequeue_scheduler.sv) 第 110、132、137–179 行；[congestion_manager.sv](../rtl/congestion_manager.sv) 第 370–374 行；[dram_control_unit.sv](../rtl/dram_control_unit.sv) 第 317–347 行。

### 7.5 Credit 回传延迟的含义

空间型 credit 可以抽象为：

```text
本地可用额度 + 尚未完成归还的资源承诺 = 总额度
```

尚未完成归还包括前向在途、目标缓冲占用，以及已释放但归还事件仍在回传途中。归还延迟让本地账本暂时低估空闲量，但只要不重复归还，就不会增加虚假的容量。

增加流水时，要同步检查计量单位、扣除/归还点、计数位宽、同拍加减和复位时的在途事务。增加归还延迟可能降低吞吐，不能用超过真实容量的初始 credit 补偿。

## 8. 数据、元数据与 last 必须共同推进

### 8.1 分开排队，共同消费

返回 metadata 包含 prefetch 地址、bucket 地址或 cell 序号。`prefetch_buffer_enqueue` 的出队条件为：

```systemverilog
data_rd = data_valid && meta_valid && downstream_ready;
meta_rd = data_valid && meta_valid && downstream_ready;
```

`dram_control_unit` 对 HBM 返回与 wbuffer 命中返回也分别设置 data/meta FIFO，配齐后共同出队。`sram_data_distribution` 在 FIFO 后还有独立暂存寄存器，允许哪一半先到就先保存。

这种组织容纳返回时间差，仍依赖每条配对流顺序一致，没有用事务 ID 搜索匹配。写入端也要保证两侧接受次数一致，不能让其中一条独自丢项。

两个 cell arbitrator 进一步把 `{data, metadata}` 放进同一个浅 FIFO 项；`fwft_pifo` 同样打包 `{descriptor, rank}`，避免后续独立握手导致错配。

代码依据：[prefetch_buffer_enqueue.sv](../rtl/prefetch_buffer_enqueue.sv) 第 34–62 行；[sram_data_distribution.sv](../rtl/sram_data_distribution.sv) 第 40–117 行；[dram_control_unit.sv](../rtl/dram_control_unit.sv) 第 726–732 行。

### 8.2 描述符存在，不代表数据已经回填

`port_tx_dequeue` 在最后一个读请求发出时即可产生出口 PD，不等待全部存储返回。`prefetch_buffer_manager` 因此用 `cell_rdy_map` 区分已分配地址与已回填数据：写入后置位，读取前检查，消费后清位。

这让描述符调度、存储读取和端口发送重叠，又不因 PD 已到就读未就绪数据。

代码依据：[port_tx_dequeue.sv](../rtl/port_tx_dequeue.sv) 第 135–149 行；[prefetch_buffer_manager.sv](../rtl/prefetch_buffer_manager.sv) 第 158–205 行。

## 9. AXI 适配：独立管理请求、数据宽度与通道状态

### 9.1 从内部请求到 AXI

```text
bucket 请求
  -> split_request 展开为通道地址请求
  -> hybrid_buffer_interface 弹性寄存级
  -> dram_load_balance 每通道请求 FIFO
  -> req2axi 两项请求 FIFO
  -> AXI AW / AR

wbuffer 的 4096-bit cell
  -> 接口弹性寄存级
  -> 8 个通道的 512-bit chunk FIFO
  -> write_req_credit 门控
  -> segmentation
  -> AXI W：256-bit beat 与 WLAST

AXI R
  -> integration 组装 chunk
  -> 每通道返回 FIFO
  -> 8 路片段配齐为 cell
  -> 返回接口与 data/meta 配对
```

### 9.2 地址握手不代表事务完成

`req2axi` 使用：

```systemverilog
assign prev_req_done = axi_awvalid ? axi_awready :
                       (axi_arvalid ? axi_arready : 1'b1);
```

该信号只控制地址请求 FIFO 出队，不检查 `BVALID/RLAST`。前一笔访问未完成时，下一笔地址仍可发送，允许多个存储访问在途；FIFO 深度也不能直接当作最大 outstanding 数。

`axi_awvalid/axi_arvalid` 由队首 valid 和类型产生，不由 AXI ready 门控。未握手时队首保持，地址、长度、类型保持，AWID 只在 AW 握手后推进。

AW/AR 共用一个请求队首，因此某个队首地址停顿会挡住后续地址请求；W/R 数据通路则有自己的缓冲和握手，可以独立推进。

代码依据：[req2axi.sv](../rtl/req2axi.sv) 第 64–108 行。

### 9.3 Chunk、beat 和 burst 是三个粒度

| 单位 | 当前大小 | 关系 |
| --- | ---: | --- |
| cell | 4096 bit / 512 B | 拆到 8 个通道 |
| 通道 chunk | 512 bit / 64 B | 2 个 AXI beat |
| AXI beat | 256 bit / 32 B | 一次数据通道握手 |
| AXI burst | 16 beat / 512 B | 8 个 chunk，`AxLEN=15` |

`BURST_LENGTH=4` 是长度字段位宽，不表示一个 burst 为 4 拍。实际计算为：

```systemverilog
burst_len = TXN_DATA_WIDTH / HBM_DATA_WIDTH - 1;
CHUNKS_PER_TXN = TXN_DATA_WIDTH / CHUNK_DATA_WIDTH;
```

每次 cell 接受后，8 个片段一起进入通道 FIFO；各通道从连续 cell 收集片段形成 burst。`split_request` 用 `batch_cnt % AXI_PORT_NUM` 选择通道，用 `batch_cnt / AXI_PORT_NUM` 选择 slot。当前 16-cell bucket 在每个通道对应两笔 burst。

代码依据：[dram_load_balance.sv](../rtl/dram_load_balance.sv) 第 50–57、119–133、194–202 行；[split_request.sv](../rtl/split_request.sv) 第 61–74 行；[hbm_manager.sv](../rtl/hbm_manager.sv) 的 `CHUNK_DATA_WIDTH/N`。

### 9.4 写请求 credit 约束写数据

```systemverilog
req_write_fire[k] = req_valid_out[k] && req_rd_out[k] && req_out[k][0];
wdata_valid_out[k] = wchunk_fifo_rvalid[k] && (write_req_credit[k] != 0);
```

- 写请求被 **engine 输入请求 FIFO** 接收时，credit 加一。
- 该事务最后一个 chunk 被 engine 接收时，credit 减一。
- 同拍加减时保持不变。

一份额度对应一笔 4096-bit 事务，即 8 个 chunk、16 个 AXI beat。它既不是一个 chunk，也不是一个空闲 FIFO 槽位。

授信点可以早于 AW 握手，所以这里没有强制等待 `AWREADY` 才送 W 数据。额度消耗点也是 chunk 交给 engine，不是 B 响应返回。它确保数据具有已送入 engine 的请求配额，而不追踪 HBM 写入完成。

代码依据：[dram_load_balance.sv](../rtl/dram_load_balance.sv) 第 153–158、211–236 行。

### 9.5 分段、重组与 last 的同步

`segmentation` 保存完整 chunk，仅在 `valid_out && rdy_out` 时推进 beat 索引，最后一个 beat 被消费才弹出输入 chunk。停顿时不得跳过分段。

`integration` 将 `{last_in, data_in}` 一起放入一个深度为 2 的 FIFO；组装寄存器为空或旧输出被消费时，才接收下一项。组装完成但下游停顿时，保持完整输出。

`wr_engine` 使用并行的 payload 与 last-mask 分段/重组通路，取两侧 ready/valid 的交集：

```systemverilog
wdata_rdy = seg_data_rdy_in && seg_last_rdy_in;
seg_valid_in = wdata_valid && wdata_rdy;
axi_wvalid = seg_data_valid_out && seg_last_valid_out;
seg_rdy_out = axi_wready && axi_wvalid;

axi_rready = inte_data_rdy_in && inte_last_rdy_in;
inte_valid_in = axi_rvalid && axi_rready;
```

某些内部写入脉冲由接受事件门控，是为两支路同时入队；AXI 出口 `WVALID` 则来自已缓冲的数据，并不等待 `WREADY` 才置位。

写侧 WLAST 位于一笔事务最后一个 chunk 的最后一个 beat。读侧按内部相位每两拍组装一个 chunk，并在预计 chunk 末尾采样 RLAST；没有完整的错误长度校验或异常恢复。

代码依据：[segmentation.sv](../rtl/segmentation.sv) 第 42–64 行；[integration.sv](../rtl/integration.sv) 第 39–90 行；[wr_engine.sv](../rtl/wr_engine.sv) 第 107–149、185–254 行。

### 9.6 多通道原子接受与返回汇合

```text
写 cell 的 ready = 所有通道 chunk FIFO write-ready 的 AND
读 cell 的 valid = 所有通道返回 FIFO valid 的 AND
```

写侧只有全部通道有空间，才一起接受 cell 的片段。读侧只有片段配齐，才宣布完整 cell 有效；消费整 cell 时各通道一起弹出。

较早返回的通道可在本地 FIFO 等待，因此不要求 HBM 同拍返回，但最终重组仍受最慢一路限制。请求 ready 则仅查看目标通道的请求 FIFO，与写数据的全通道条件不同。

代码依据：[dram_load_balance.sv](../rtl/dram_load_balance.sv) 第 163–207 行。

### 9.7 ID 与响应处理边界

当前 ARID 固定为零，依赖每通道同 ID 的有序读返回，再按 FIFO 队首拼接，没有多 ID 乱序重排表。AWID 在地址握手后递增。

`wr_engine` 固定 `BREADY=1`，输出写响应 valid/ID，但 `hbm_manager` 未继续使用；当前没有针对 BRESP/RRESP 的错误处理或重试策略。应将其理解为面向当前 HBM 正常响应、固定传输格式的适配器。

代码依据：[req2axi.sv](../rtl/req2axi.sv) 第 84–108 行；[wr_engine.sv](../rtl/wr_engine.sv) 第 104–128 行；[hbm_manager.sv](../rtl/hbm_manager.sv) 第 239–240 行。

## 10. 实际反压如何传播

### 10.1 HBM 写数据停止的因果链

```text
AXI WREADY 降低
  -> segmentation 保持当前 beat/chunk
  -> 本地浅 FIFO 逐渐占满
  -> engine wdata_rdy 降低
  -> 对应通道 chunk FIFO 停止出队并逐渐占满
  -> 全通道 ready 的 AND 降低
  -> hybrid_buffer_interface 保持 cell
  -> wbuffer 读出流水暂停
  -> wbuffer credit 不再归还
  -> 后续 DRAM 准入受到限制
```

这是因果链，不是一条同周期贯穿整机的组合 ready。FIFO 和账本将它分成局部握手与较长的容量反馈闭环。

### 10.2 仍然存在的组合反压段

目标通道请求 FIFO 的本地 ready，经接口弹性寄存级、`split_request` 的 batch 完成条件，传到 `req_checked_rd/req_sched_rd`，仍存在组合依赖。

所以当前实现同时具有 FIFO 形成的反压边界、弹性级之间的组合 ready，以及跨阶段 credit 闭环。不能泛称所有反压都已寄存。

`_reg` 后缀也不能证明由触发器驱动，例如 `sram_read_to_tx_rd_reg` 在组合块赋值。`#TCQ` 是仿真赋值延迟，不代表一个额外硬件流水级。

### 10.3 内部候选选择与严格源端保持

两个 cell arbitrator 使用组合优先选择。当低优先级项受阻、较高优先级项随后到达时，候选输出可能改变；未接受的项仍保留在各自浅 FIFO。

这种“接受边沿选择候选”的内部用法不能直接等同于严格 AXI 源端。`sram_cell_arbitrator` 当前下游 ready 被接为常一，独立复用时仍应检查条件。读优先请求仲裁也需要检查停顿时是否应锁定选中项。

`req2axi` 则用固定 FIFO 队首驱动 AXI 地址。若要把组合仲裁输出接到要求源端稳定的接口，应锁定 grant 或增加输出保持寄存器，并重新核对接受事件。

代码依据：[sram_cell_arbitrator.sv](../rtl/sram_cell_arbitrator.sv) 第 85–110 行；[dram_cell_arbitrator.sv](../rtl/dram_cell_arbitrator.sv) 的输出仲裁；[prefetch_buffer_manager.sv](../rtl/prefetch_buffer_manager.sv) 第 332 行；[read_first_scheduler.sv](../rtl/read_first_scheduler.sv) 第 88–106 行。

## 11. 复用和修改时的接口条件

| 当前条件 | 修改时需要注意 |
| --- | --- |
| 入口固定 cell 流约定 | `sram_enqueue` 未逐 cell 用 `cell_valid_in` 门控推进；任意停顿数据源需要适配 |
| 多处 FIFO `wdata_rd` 未向上游使用 | 依赖准入、credit 或容量关系，不能仅凭 FIFO 假定可无限反压 |
| `PD_CELL_NUM` 参与 credit 与展开计数 | 变长包需重查预扣、归还及 packet/batch 关系 |
| FIFO 指针依靠位宽自然回绕 | 当前常用深度是 2 的幂，不能未经检查换成任意深度 |
| data/meta 按顺序配对 | 增加乱序 ID 或选择性丢弃，要同步修改元数据匹配和重组 |
| 各层释放事件不同 | wbuffer 释放、返回 FIFO credit、prefetch 释放、AXI B 响应不可混用 |
| 存储容量与额度参数需要一致 | 核对 `WBUFFER_CREDITS`、`2**WBUFFER_ADDR_WIDTH`、实际存储宏容量及准入阈值；不能只改单个参数 |
| 某些生产者延迟返回 | 容量必须覆盖 pending read/pop，而非只看当前 FIFO 占用 |

代码依据：[sram_enqueue.sv](../rtl/sram_enqueue.sv)、[sram_data_distribution.sv](../rtl/sram_data_distribution.sv)、[dram_control_unit.sv](../rtl/dram_control_unit.sv)、[fwft_fifo.sv](../rtl/fwft_fifo.sv)。

## 12. 与机制对应的验证项目

以下是验证建议，不表示本次文档整理已执行或通过这些测试。

| 对象 | 关键场景或不变量 |
| --- | --- |
| 严格 ready/valid 源端 | 停顿后仍保持 valid 与完整 payload，复位除外 |
| FIFO | 空/满、同时读写、满后恢复；接受数减消费数等于未消费项数 |
| 延迟生产者 | 连续 RAM read/PIFO pop 后突然停顿；占用加 pending 不越界 |
| data/meta/last | 两侧接受次数一致，无错配、重复或丢失 |
| egress credit | PD 只预扣一次、发送 cell 只归还一次、同拍加减正确 |
| SRAM 返回 credit | 接受请求即计入在途，交给下一缓冲后才归还 |
| wbuffer credit | 分配与释放对应，命中读取和后台写回不重复归还 |
| AXI 通道 | 分别长期阻塞 AW、AR、W，不依赖它们同时 ready |
| 分段/重组 | chunk 中间和 burst 末尾停顿，检查 beat 顺序、AxLEN、WLAST |
| 多通道 | 单通道较慢、单 FIFO 满、返回不同步，仍正确拼接 |
| 复位 | valid、credit、pending 一致，不误计复位前迟到响应 |

已有 `fwft_fifo_tb`、`segmentation_N_1/N_4_tb`、`integration_N_1/N_4_tb`、`wr_engine_tb`、`dram_load_balance_tb` 等 bench。部分含 `$fatal` 自检查，但文件存在不证明已覆盖随机反压、所有容量边界或完整 AXI 协议。

`make test` 当前仅递归到 `tb/`，没有自动运行这组 bench 的具体规则。后续验证应明确仿真 top、参数、刺激和通过条件。

代码入口：[sim/](../sim)、[Makefile](../Makefile)、[tb/Makefile](../tb/Makefile)。

## 13. 修改入口导航

| 目标 | 主要文件 | 同步检查 |
| --- | --- | --- |
| 切断 ready 组合传播 | `fwft_fifo`、`hybrid_buffer_interface` | 容量、满后恢复、源端保持、在途项 |
| 改浅缓冲结构/深度 | `req2axi`、arbitrator、`segmentation/integration`、`fwft_pifo` | 延迟返回、指针、配对字段 |
| 增加出口并发 | `port_tx_credit_scheduler`、`prefetch_buffer_manager` | 每端口额度、总地址空间、归还端口对齐 |
| 改 SRAM 返回流水 | `sram_dequeue_scheduler`、`sram_data_distribution`、`prefetch_buffer_enqueue` | 在途预算、配对顺序、归还点 |
| 改 wbuffer 路径 | `buffer_manager`、`dram_control_unit`、`congestion_manager` | 分配/释放、命中取消写回、准入余量 |
| 改 AXI burst/宽度 | `split_request`、`dram_load_balance`、`wr_engine` | 地址步进、chunk/beat、credit、last |
| 支持乱序/错误响应 | `req2axi`、`wr_engine`、`hbm_manager` | ID、元数据、重排、异常完成及资源回收 |
