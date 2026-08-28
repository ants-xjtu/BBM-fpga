# 队列、拥塞和调度子系统

本篇覆盖：

- `congestion_manager`
- `queue_manager`
- `sram_queue_manager`
- `dram_queue_manager`
- `sram_to_dram_credit_scheduler`
- `port_tx_credit_scheduler`
- `sram_to_dram_dequeue`

这部分代码决定三件事：

1. 新写入 SRAM 的包何时被判定为拥塞。
2. SRAM 和 DRAM 两级 VOQ 如何维护。
3. 哪些 PD 被搬到 DRAM，哪些 PD 被拿去发端口。

## 1. 层级关系

```mermaid
graph TD
    A[traffic_manager_i] --> B[queue_manager_i]
    A --> C[sram_to_dram_dequeue_i]
    D[buffer_manager_i] --> E[congestion_manager_i]
    B --> F[sram_queue_manager_i]
    B --> G[dram_queue_manager_i]
    B --> H[sram_to_dram_credit_scheduler_i]
    B --> I[port_tx_credit_scheduler_i]
    H --> C
```

### 关键边界

| 模块 | 输入 | 输出 | 作用 |
| --- | --- | --- | --- |
| `congestion_manager_i` | SRAM/DRAM 入队出队事件、准入请求 | `admission_grant_map`, `voq_state`, 统计量 | 全局阈值和拥塞状态 |
| `sram_queue_manager_i` | `sram_enqueue*` | SRAM VOQ 头部 PD | 每端口 SRAM VOQ |
| `dram_queue_manager_i` | `dram_enqueue*` | DRAM VOQ 头部 PD | 每端口 DRAM VOQ |
| `sram_to_dram_credit_scheduler_i` | SRAM VOQ 头部 PD、`voq_state` | `pd_to_dram` | 选出应搬移到 DRAM 的 PD |
| `port_tx_credit_scheduler_i` | SRAM/DRAM VOQ 头部 PD、egress credit | `pd_to_tx` | 选出应发端口的 PD |
| `sram_to_dram_dequeue_i` | `pd_to_dram` | `sram_read_to_dram*` | 把 PD 展开成逐 cell SRAM 读请求 |

### `queue_manager`：两级 VOQ 与调度器的外层封装

职责：维护 SRAM/DRAM 两级 VOQ，并用两个 scheduler 决定搬移和发包顺序。

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `DRAM_VOQ_FIFO_DEPTH` | `1 << 11` | DRAM VOQ 深度 |
| `SRAM_VOQ_FIFO_DEPTH` | `1 << 10` | SRAM VOQ 深度 |
| `PACKED_PD_NUM` | `4` | 批量搬移 PD 数 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `PACKED_CELL_NUM` | `30` | 单 bucket 聚合 cell 数 |
| `VOQ_DEPTH_WIDTH` | `15` | VOQ 统计位宽 |
| `MAX_DRAM_VOQ_DEPTH` | `1 << 11` | DRAM VOQ 上限 |
| `TCQ` | `1` | 寄存器延迟常量 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_decrease_egress_buffer_credit` | `output` | `[0:PORT_NUM-1]` | 调试的 credit/容量信号 |
| `d_egress_buffer_balance` | `output` | `[PREFETCH_ADDR_WIDTH:0] [0:PORT_NUM-1]` | 调试的 credit/容量信号 |
| `d_sram_voq_depth` | `output` | `[$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] [0:PORT_NUM-1]` | 调试的 VOQ 状态信号 |
| `d_sram_to_dram_rd` | `output` | `[0:PORT_NUM-1]` | 调试的握手确认信号 |
| `d_port_tx_rd` | `output` | `[0:PORT_NUM-1]` | 调试的端口字段 |
| `d_sram_voq_rd` | `output` | `[0:PORT_NUM-1]` | 调试的握手确认信号 |
| `d_sram_voq_valid` | `output` | `[0:PORT_NUM-1]` | 调试的有效指示 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `sram_enqueue` | `input` | `1` | SRAM 入队的控制或状态信号 |
| `sram_enqueue_port` | `input` | `[PORT_WIDTH-1:0]` | SRAM 入队的端口字段 |
| `sram_enqueue_cell_num` | `input` | `[CELL_NUM_WIDTH-1:0]` | SRAM 入队的 cell 数字段 |
| `sram_enqueue_start_buffer` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 入队的控制或状态信号 |
| `dram_enqueue` | `input` | `1` | DRAM 入队的控制或状态信号 |
| `dram_enqueue_port` | `input` | `[PORT_WIDTH-1:0]` | DRAM 入队的端口字段 |
| `dram_enqueue_cell_num` | `input` | `[CELL_NUM_WIDTH-1:0]` | DRAM 入队的 cell 数字段 |
| `dram_enqueue_bucket` | `input` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | DRAM 入队的 bucket 地址 |
| `dram_enqueue_wbuffer` | `input` | `[WBUFFER_ADDR_WIDTH-1:0]` | DRAM 入队的 wbuffer 地址/状态 |
| `sram_to_dram_dequeue` | `output` | `1` | 发 DRAM SRAM 调度输入的控制或状态信号 |
| `pd_to_dram` | `output` | `[PD_WIDTH-1:0]` | 发 DRAM SRAM 调度输入的控制或状态信号 |
| `pd_to_dram_rd` | `input` | `1` | 发 DRAM SRAM 调度输入的握手确认信号 |
| `port_tx_dequeue` | `output` | `1` | port tx dequeue的端口字段 |
| `pd_to_tx` | `output` | `[PD_WIDTH-1:0]` | port tx dequeue的控制或状态信号 |
| `pd_to_tx_rd` | `input` | `1` | port tx dequeue的握手确认信号 |
| `increase_egress_buffer_credit` | `input` | `[0:PORT_NUM-1]` | credit的 credit/容量信号 |
| `voq_state` | `input` | `[0:PORT_NUM-1]` | voq state的 VOQ 状态信号 |
| `dram_voq_len` | `input` | `[VOQ_DEPTH_WIDTH-1:0] [0:PORT_NUM-1]` | voq state的 VOQ 状态信号 |
| `running` | `output` | `1` | need reset |
| `turn` | `output` | `[31:0]` | 运行状态的控制或状态信号 |

#### 参数传递

- `sram_queue_manager_i` 只继承 SRAM PD 相关宽度与深度。
- `dram_queue_manager_i` 只继承 DRAM PD 相关宽度与深度。
- `sram_to_dram_credit_scheduler_i` 继承 `PACKED_PD_NUM` 和 `SRAM_VOQ_FIFO_DEPTH`。
- `port_tx_credit_scheduler_i` 继承 egress credit 相关参数。

#### 核心代码

```systemverilog
always @(*) begin
    for (i = 0; i < PORT_NUM; i++) begin
        sram_voq_pd_rd[i] = sram_voq_pd_to_dram_rd[i] || sram_voq_pd_to_tx_rd[i];
    end
end

sram_queue_manager sram_queue_manager_i (...);
dram_queue_manager dram_queue_manager_i (...);
sram_to_dram_credit_scheduler sram_to_dram_credit_scheduler_i (...);
port_tx_credit_scheduler port_tx_credit_scheduler_i (...);
```

## 2. `congestion_manager`：所有阈值的来源

`congestion_manager` 并不直接保存包数据，但它维护系统最关键的控制状态：

- `free_sram_cells`
- `sram_voq_len[port]`
- `voq_len[port]`
- `dram_voq_len[port]`
- `voq_state[port]`
- `accepted_pkt`, `dropped_pkt`, `total_pkt`

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `PD_NUM_WIDTH` | `32` | 包统计位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `VOQ_DEPTH_WIDTH` | `15` | VOQ 统计位宽 |
| `PACKED_PD_NUM` | `10` | 批量搬移 PD 数 |
| `PD_CELL_NUM` | `3` | 单包 cell 数 |
| `LOW_EVICT_TH` | `256` | 停止搬移阈值，单位为 cell（128KB） |
| `AQM_DROP_TH` | `1 << 13,` | AQM 丢包阈值 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_drop_th` | `output` | `[SRAM_ADDR_WIDTH:0]` | 调试观测信号 |
| `d_evict_th` | `output` | `[SRAM_ADDR_WIDTH:0]` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `total_pkt` | `output` | `[PD_NUM_WIDTH-1:0]` | total numbers of pkts entered switch |
| `accepted_pkt` | `output` | `[PD_NUM_WIDTH-1:0]` | total numbers of accepted pkts |
| `dropped_pkt` | `output` | `[PD_NUM_WIDTH-1:0] [0:PORT_NUM-1]` | total numbers of dropped pkts |
| `total_dropped_pkt` | `output` | `[PD_NUM_WIDTH-1:0]` | pkt num的丢弃控制/统计 |
| `free_sram_cells` | `output` | `[SRAM_ADDR_WIDTH:0]` | cell num的控制或状态信号 |
| `sram_voq_len` | `output` | `[SRAM_ADDR_WIDTH-1:0] [0:PORT_NUM-1]` | numbered as cells |
| `voq_len` | `output` | `[VOQ_DEPTH_WIDTH-1:0] [0:PORT_NUM-1]` | numbered as cells |
| `dram_voq_len` | `output` | `[VOQ_DEPTH_WIDTH-1:0] [0:PORT_NUM-1]` | numbered as cells |
| `voq_state` | `output` | `[0:PORT_NUM-1]` | voq info的 VOQ 状态信号 |
| `sram_enqueue` | `input` | `1` | SRAM 入队的控制或状态信号 |
| `sram_write_en` | `input` | `1` | SRAM 入队的使能信号 |
| `sram_enqueue_port` | `input` | `[PORT_WIDTH-1:0]` | SRAM 入队的端口字段 |
| `sram_dequeue` | `input` | `1` | SRAM 出队的控制或状态信号 |
| `sram_read_en` | `input` | `1` | SRAM 出队的使能信号 |
| `sram_dequeue_port` | `input` | `[PORT_WIDTH-1:0]` | SRAM 出队的端口字段 |
| `sram_dequeue_to_dram` | `input` | `1` | SRAM 出队的控制或状态信号 |
| `dram_enqueue` | `input` | `1` | DRAM 入队的控制或状态信号 |
| `dram_write_en` | `input` | `1` | DRAM 入队的使能信号 |
| `dram_enqueue_port` | `input` | `[PORT_WIDTH-1:0]` | DRAM 入队的端口字段 |
| `dram_dequeue` | `input` | `1` | DRAM 出队的控制或状态信号 |
| `dram_read_en` | `input` | `1` | DRAM 出队的使能信号 |
| `dram_dequeue_port` | `input` | `[PORT_WIDTH-1:0]` | DRAM 出队的端口字段 |
| `pkt_drop` | `input` | `1` | 丢包控制的丢弃控制/统计 |
| `admission_request` | `input` | `1` | 准入控制的控制或状态信号 |
| `admission_cell_num` | `input` | `[CELL_NUM_WIDTH-1:0]` | 准入控制的 cell 数字段 |
| `admission_port` | `input` | `[PORT_WIDTH-1:0]` | 准入控制的端口字段 |
| `admission_grant_map` | `output` | `[0:PORT_NUM-1]` | 准入控制的控制或状态信号 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- 由 `buffer_manager` 统一传入，内部不再向下分解。

### 核心代码

```systemverilog
if (voq_len[admission_port] + admission_cell_num > AQM_DROP_TH * PD_CELL_NUM) begin
    admission_grant_map[admission_port] = 0;
end

if (sram_write_en && (i == sram_enqueue_port)) begin
    sram_write_en_reg[i] <= #TCQ 1;
end
```

### 2.1 准入控制

准入输出是 `admission_grant_map[port]`，判定顺序如下：

1. 如果 `voq_len[port] + admission_cell_num > AQM_DROP_TH * PD_CELL_NUM`
   - 直接 AQM drop
2. 如果 `free_sram_cells <= admission_cell_num`
   - 空间不足，drop
3. 如果 `sram_voq_len[port] + admission_cell_num > 2 * free_sram_cells`
   - 执行 DT，drop
4. 否则 admit

因此，`sram_enqueue` 的行为完全是 `congestion_manager` 的执行器。

### 2.2 拥塞状态机

`voq_state` 有两态：

- `STABLE`
- `CONGEST`

状态转换条件：

#### SRAM-only VOQ

- `sram_only_flags[i] = 1` 时强制保持 `STABLE`，不触发搬移。
- 若 SRAM-only 与 DRAM-only flag 同时置位，以 SRAM-only 为高优先级。

#### DRAM-only VOQ

- `voq_len[i] > LOW_EVICT_TH` 时进入或保持 `CONGEST`。
- `voq_len[i] <= LOW_EVICT_TH` 时进入或保持 `STABLE`。

#### 普通 DT VOQ

- 在 motivation 1 DT 分支中，动态启动阈值为 `evict_th = free_sram_cells_reg`。
- `STABLE -> CONGEST`：`voq_len[i] > LOW_EVICT_TH`，且
  `sram_voq_len[i] > evict_th`。
- `CONGEST -> STABLE`：`voq_len[i] <= LOW_EVICT_TH`。

换句话说：

- 普通 DT 队列进入拥塞主要看 SRAM 局部堆积是否超过全局剩余空间阈值。
- DRAM-only 队列不看动态 SRAM 阈值，只看总 VOQ 低水位。
- SRAM-only 队列不进入搬移状态。
- 退出拥塞主要看该端口总 VOQ 是否已经降到停止搬移阈值以下。

### 2.3 长度统计的更新来源

| 统计量 | 增加事件 | 减少事件 |
| --- | --- | --- |
| `free_sram_cells` | `sram_free` | `sram_alloc` |
| `sram_voq_len[port]` | `sram_write_en` | `sram_read_en` 或 `sram_evict_en` |
| `voq_len[port]` | `sram_write_en` | `sram_read_en` 或 `dram_read_en` |
| `dram_voq_len[port]` | 组合得到 `voq_len - sram_voq_len` | 组合逻辑 |

注意：

- `voq_len` 统计的是端口总 backlog，单位也是 cell。
- `dram_voq_len` 不是单独维护，而是组合逻辑计算。

## 3. `sram_queue_manager`：每端口 SRAM VOQ

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `SRAM_VOQ_FIFO_DEPTH` | `1 << 10` | SRAM VOQ 深度 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `sram_enqueue` | `input` | `1` | SRAM 入队的控制或状态信号 |
| `sram_enqueue_port` | `input` | `[PORT_WIDTH-1:0]` | SRAM 入队的端口字段 |
| `sram_enqueue_cell_num` | `input` | `[CELL_NUM_WIDTH-1:0]` | SRAM 入队的 cell 数字段 |
| `sram_enqueue_start_buffer` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 入队的控制或状态信号 |
| `sram_voq_pd_valid_out` | `output` | `[0:PORT_NUM-1]` | SRAM 出队的有效指示 |
| `sram_voq_pd_out` | `output` | `[PD_WIDTH-1:0] [0:PORT_NUM-1]` | SRAM 出队的 VOQ 状态信号 |
| `sram_voq_pd_rd_out` | `input` | `[0:PORT_NUM-1]` | SRAM 出队的握手确认信号 |
| `sram_voq_depth` | `output` | `[$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] [0:PORT_NUM-1]` | VOQ 深度的 VOQ 状态信号 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `queue_manager` 传入；内部再分给深 FIFO 和 skid buffer。

### 核心代码

```systemverilog
sram_voq_pd_in[j] <= #TCQ {sram_enqueue_start_buffer, 1'b0, sram_enqueue_port, sram_enqueue_cell_num};

fwft_fifo sram_voq_i (...);
fwft_fifo sram_voq_skid_buffer_i (...);
```

### 3.1 PD 形成

当 `sram_enqueue` 拉高时，对应端口写入：

```text
{sram_enqueue_start_buffer, 1'b0, sram_enqueue_port, sram_enqueue_cell_num}
```

也就是一个标准 SRAM PD。

### 3.2 队列结构

每个端口有两级：

1. `sram_voq_set[i].sram_voq_i : fwft_fifo`
2. `sram_voq_skid_buffer_set[i].sram_voq_skid_buffer_i : fwft_fifo`

原因是：

- 深 FIFO 负责容量
- 2 深 skid buffer 负责改善下游 handshake

`sram_voq_depth[i]` 也是两级深度之和。

## 4. `dram_queue_manager`：每端口 DRAM VOQ

与 SRAM VOQ 完全对应，只是 PD 形式不同：

```text
{dram_enqueue_wbuffer, dram_enqueue_bucket, 1'b1, dram_enqueue_port, dram_enqueue_cell_num}
```

这里 `dram_enqueue_cell_num` 固定为 `PACKED_CELL_NUM`。

队列结构同样是：

- 深 FIFO `dram_voq_i`
- 2 深 skid buffer `dram_voq_skid_buffer_i`

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `DRAM_VOQ_FIFO_DEPTH` | `1 << 11` | DRAM VOQ 深度 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `dram_enqueue` | `input` | `1` | DRAM 入队的控制或状态信号 |
| `dram_enqueue_port` | `input` | `[PORT_WIDTH-1:0]` | DRAM 入队的端口字段 |
| `dram_enqueue_cell_num` | `input` | `[CELL_NUM_WIDTH-1:0]` | DRAM 入队的 cell 数字段 |
| `dram_enqueue_bucket` | `input` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | DRAM 入队的 bucket 地址 |
| `dram_enqueue_wbuffer` | `input` | `[WBUFFER_ADDR_WIDTH-1:0]` | DRAM 入队的 wbuffer 地址/状态 |
| `dram_voq_pd_valid_out` | `output` | `[0:PORT_NUM-1]` | DRAM 出队的有效指示 |
| `dram_voq_pd_out` | `output` | `[PD_WIDTH-1:0] [0:PORT_NUM-1]` | DRAM 出队的 VOQ 状态信号 |
| `dram_voq_pd_rd_out` | `input` | `[0:PORT_NUM-1]` | DRAM 出队的握手确认信号 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `queue_manager` 传入，内部再分给深 FIFO 和 skid buffer。

### 核心代码

```systemverilog
dram_voq_pd_in[j] <= #TCQ {dram_enqueue_wbuffer, dram_enqueue_bucket, 1'b1, dram_enqueue_port, dram_enqueue_cell_num};

fwft_fifo dram_voq_i (...);
fwft_fifo dram_voq_skid_buffer_i (...);
```

## 5. `sram_to_dram_credit_scheduler`：谁该被搬到 DRAM

这是“拥塞 VOQ 选择器”。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `SRAM_VOQ_FIFO_DEPTH` | `1 << 10` | SRAM VOQ 深度 |
| `PACKED_PD_NUM` | `4` | 批量搬移 PD 数 |
| `MAX_DRAM_VOQ_DEPTH` | `1 << 11` | DRAM VOQ 上限 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `pd_in` | `input` | `[PD_WIDTH-1:0] [0:PORT_NUM-1]` | PD 输入的控制或状态信号 |
| `pd_valid_in` | `input` | `[0:PORT_NUM-1]` | PD 输入的有效指示 |
| `sram_voq_depth` | `input` | `[$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] [0:PORT_NUM-1]` | PD 输入的 VOQ 状态信号 |
| `pd_rd_in` | `output` | `[0:PORT_NUM-1]` | PD 输入的握手确认信号 |
| `sram_to_dram_pd` | `output` | `[PD_WIDTH-1:0]` | PD 输出的控制或状态信号 |
| `sram_to_dram_pd_valid` | `output` | `1` | PD 输出的有效指示 |
| `sram_to_dram_pd_rd` | `input` | `1` | PD 输出的握手确认信号 |
| `voq_state` | `input` | `[0:PORT_NUM-1]` | voq state的 VOQ 状态信号 |
| `running` | `output` | `1` | need reset |
| `turn` | `output` | `[31:0]` | 运行状态的控制或状态信号 |

### 参数传递

- 由 `queue_manager` 传入，不再继续分层。

### 核心代码

```systemverilog
if (batch_cnt[i] == 0) begin
    if (voq_state_reg[i] == CONGEST) begin
        port_can_be_scheduled[i] = pd_valid_in[i] & (sram_voq_depth[i] >= PACKED_PD_NUM);
    end
end
```

### 5.1 它的输入条件

一个端口要想进入候选集，必须同时满足：

- `voq_state[i] == CONGEST`
- `sram_voq_depth[i] >= PACKED_PD_NUM`

也就是说：

- 不拥塞，不搬
- SRAM backlog 不够凑成一个 batch，也不搬

### 5.2 为什么要看 `PACKED_PD_NUM`

因为 DRAM 写入不是按单个包，而是按一个 batch 聚成一个 bucket。  
因此搬移调度器只在能组成一个完整 batch 时才放行。

### 5.3 调度方式

- 每个端口前面有一个 2 深 `voq_pd_skid_buffer_i`
- 调度器按 round-robin 选择端口
- 一旦开始服务某端口，就连续取 `PACKED_PD_NUM` 个 PD
- 这 `PACKED_PD_NUM` 个 PD 会被 `sram_to_dram_dequeue_i` 进一步展开成逐 cell SRAM 读取

所以这里的 batch 粒度是“按 PD”，不是按 cell。

## 6. `sram_to_dram_dequeue`：把 SRAM PD 展开成逐 cell 读请求

`sram_to_dram_dequeue` 是一个简单状态机：

- `IDLE`
- `PD_FIRST`
- `PD_MID`
- `PD_LAST`

它读取一个 SRAM PD 后：

- 先输出第一拍 `sram_read_to_dram_first=1`
- 中间拍持续拉高 `sram_read_to_dram`
- 最后一拍拉高 `sram_dequeue_dram`

因此它把“一个包在 SRAM 中的起始地址和 cell 数”翻译成了“连续若干次读 SRAM，并在最后一次通知该包已完成从 SRAM 逻辑出队”。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `pd_in` | `input` | `[PD_WIDTH-1:0]` | PD 输入的控制或状态信号 |
| `pd_valid_in` | `input` | `1` | PD 输入的有效指示 |
| `pd_in_rd` | `output` | `1` | PD 输入的握手确认信号 |
| `sram_read_to_dram` | `output` | `1` | SRAM 出队的控制或状态信号 |
| `sram_read_to_dram_rd` | `input` | `1` | SRAM 出队的握手确认信号 |
| `sram_dequeue_dram_port` | `output` | `[PORT_WIDTH-1:0]` | SRAM 出队的端口字段 |
| `sram_dequeue_dram_start_buffer` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 出队的控制或状态信号 |
| `sram_read_to_dram_first` | `output` | `1` | SRAM 出队的首拍标志 |
| `sram_dequeue_dram` | `output` | `1` | SRAM 出队的控制或状态信号 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `traffic_manager` 传入，不再继续传递。

### 核心代码

```systemverilog
localparam IDLE = 2'b00;
localparam PD_FIRST = 2'b01;
localparam PD_LAST = 2'b10;
localparam PD_MID = 2'b11;

assign {sram_start_addr, location, port, cell_num} = pd_reg[SRAM_PD_END-1:0];
```

## 7. `port_tx_credit_scheduler`：谁去发端口

这是系统里最关键的“出端口前选择器”。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `VOQ_DEPTH_WIDTH` | `15` | VOQ 统计位宽 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `PACKED_CELL_NUM` | `16` | 单 bucket 聚合 cell 数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_egress_buffer_balance` | `output` | `[PREFETCH_ADDR_WIDTH:0] [0:PORT_NUM-1]` | 调试的 credit/容量信号 |
| `d_decrease_egress_buffer_credit` | `output` | `[0:PORT_NUM-1]` | 调试的 credit/容量信号 |
| `d_port_can_be_scheduled` | `output` | `[0:PORT_NUM-1]` | 调试的端口字段 |
| `d_next_gnt` | `output` | `[PORT_WIDTH-1:0]` | 调试观测信号 |
| `d_last_gnt` | `output` | `[PORT_WIDTH-1:0]` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `sram_voq_pd_in` | `input` | `[PD_WIDTH-1:0] [0:PORT_NUM-1]` | PD 输入的 VOQ 状态信号 |
| `sram_voq_pd_valid_in` | `input` | `[0:PORT_NUM-1]` | PD 输入的有效指示 |
| `sram_voq_pd_rd_in` | `output` | `[0:PORT_NUM-1]` | PD 输入的握手确认信号 |
| `dram_voq_pd_in` | `input` | `[PD_WIDTH-1:0] [0:PORT_NUM-1]` | PD 输入的 VOQ 状态信号 |
| `dram_voq_pd_valid_in` | `input` | `[0:PORT_NUM-1]` | PD 输入的有效指示 |
| `dram_voq_pd_rd_in` | `output` | `[0:PORT_NUM-1]` | PD 输入的握手确认信号 |
| `port_tx_pd` | `output` | `[PD_WIDTH-1:0]` | PD 输出的端口字段 |
| `port_tx_pd_valid` | `output` | `1` | PD 输出的端口字段 |
| `port_tx_pd_rd` | `input` | `1` | PD 输出的端口字段 |
| `voq_state` | `input` | `[0:PORT_NUM-1]` | voq state的 VOQ 状态信号 |
| `dram_voq_len` | `input` | `[VOQ_DEPTH_WIDTH-1:0] [0:PORT_NUM-1]` | voq state的 VOQ 状态信号 |
| `increase_egress_buffer_credit` | `input` | `[0:PORT_NUM-1]` | credit的 credit/容量信号 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `queue_manager` 传入，内部只实例化 2 深 skid buffer。

### 核心代码

```systemverilog
if (voq_state_reg[i] == STABLE && dram_voq_len_reg[i] == 0) begin
    port_credit_grant[i] = (egress_buffer_balance[i] >= PD_CELL_NUM);
    port_pd[i] = sram_voq_pd_in[i];
end
else begin
    port_credit_grant[i] = (egress_buffer_balance[i] >= PACKED_CELL_NUM);
    port_pd[i] = dram_voq_pd_in[i];
end
```

### 7.1 选择 SRAM 还是 DRAM

对每个端口，它先判断当前应该从哪一级 VOQ 取 PD：

- 如果 `voq_state == STABLE` 且 `dram_voq_len == 0`
  - 从 SRAM VOQ 取
- 否则
  - 从 DRAM VOQ 取

含义是：

- 正常情况下，优先直发 SRAM 包
- 只要该端口已经进入拥塞或 DRAM 中还有 backlog，就优先清理 DRAM backlog

### 7.2 egress credit 的含义

每个端口维护 `egress_buffer_balance`。

消耗规则：

- 发 SRAM PD 时，需要至少 `PD_CELL_NUM` 个 credit
- 发 DRAM PD 时，需要至少 `PACKED_CELL_NUM` 个 credit

回收规则：

- 每发送出一个 cell，`prefetch_buffer_manager` 对应端口回加 1 个 credit

### 7.3 为什么 DRAM PD 和 SRAM PD 消耗不同

- SRAM PD 通常对应一个原始包，大小是 `PD_CELL_NUM`
- DRAM 路径会按 bucket 粒度回读，端口侧需要提前预留更大的 prefetch 预算

因此调度器用不同阈值保证 prefetch buffer 不会被提前耗空。

### 7.4 调度方式

和 `sram_to_dram_credit_scheduler` 一样，它也使用：

- 每端口 2 深 skid buffer
- round-robin 选择 `next_gnt`

不同点在于，它要在 SRAM VOQ 和 DRAM VOQ 之间二选一。

## 8. 三个调度点的关系

系统实际上有三个不同层级的调度：

| 调度器 | 决定什么 | 作用范围 |
| --- | --- | --- |
| `sram_to_dram_credit_scheduler` | 哪个端口的 SRAM PD 应搬移到 DRAM | 端口级、批量搬移 |
| `port_tx_credit_scheduler` | 哪个端口的哪一级 VOQ 应该进入发包路径 | 端口级、按 credit 发包 |
| `sram_dequeue_scheduler` | 当前 SRAM 读口服务 `to_tx` 还是 `to_dram` | 物理读口级仲裁 |

它们不是同一级逻辑：

- 前两个是“PD 级”调度器
- 最后一个是“cell 级 / SRAM 读口级”调度器

## 9. 子系统互联总表

| 上游 | 下游 | 传递内容 | 含义 |
| --- | --- | --- | --- |
| `congestion_manager_i` | `sram_enqueue_i` | `admission_grant_map` | 准入 |
| `congestion_manager_i` | `queue_manager_i` | `voq_state`, `dram_voq_len` | 调度策略输入 |
| `sram_enqueue_i` | `sram_queue_manager_i` | SRAM PD | SRAM VOQ 入队 |
| `dram_enqueue_i` | `dram_queue_manager_i` | DRAM PD | DRAM VOQ 入队 |
| `sram_queue_manager_i` | `sram_to_dram_credit_scheduler_i` | SRAM VOQ 头部 PD | 拥塞搬移候选 |
| `sram_queue_manager_i` | `port_tx_credit_scheduler_i` | SRAM VOQ 头部 PD | 直发端口候选 |
| `dram_queue_manager_i` | `port_tx_credit_scheduler_i` | DRAM VOQ 头部 PD | DRAM 发端口候选 |
| `sram_to_dram_credit_scheduler_i` | `sram_to_dram_dequeue_i` | `pd_to_dram` | 展开为逐 cell 读请求 |
| `port_tx_credit_scheduler_i` | `port_tx_dequeue_i` | `pd_to_tx` | 展开为端口发送读请求 |

## 10. 读这部分代码时最关键的结论

- `congestion_manager` 决定什么时候“该搬移”，`queue_manager` 决定“具体搬哪个 PD”。
- SRAM 和 DRAM VOQ 是并存的，端口级调度器根据端口状态在两者之间切换。
- 进入 DRAM 不是单包策略，而是 batch 策略，因此搬移调度器按 `PACKED_PD_NUM` 为单位工作。
