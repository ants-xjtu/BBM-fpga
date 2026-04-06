# SRAM 子系统

本篇覆盖这些模块：

- `buffer_manager`
- `sram_packet_buffer`
- `sram_enqueue`
- `sram_dequeue`
- `sram_dequeue_scheduler`
- `sram_data_distribution`
- `on_chip_buffer`
- `sram_manager`

核心关注点：

- SRAM cell 如何分配和回收
- 一个新包如何落入 SRAM
- 一个待发送/待搬移包如何从 SRAM 读出
- 片上唯一 SRAM 读口如何在 `to_tx` 和 `to_dram` 之间调度

## 1. 层级和边界

```mermaid
graph TD
    A[buffer_manager_i] --> B[sram_packet_buffer_i]
    A --> C[congestion_manager_i]
    B --> D[sram_enqueue_i]
    B --> E[sram_dequeue_i]
    B --> F[sram_data_distribution_i]
    B --> G[on_chip_buffer_i]
    H[hybrid_buffer_interfac_i] --> I[sram_manager_i]
    E --> H
    D --> H
    I --> F
    C --> D
```

### 关键边界说明

| 模块 | 上游 | 下游 | 管什么 |
| --- | --- | --- | --- |
| `sram_enqueue_i` | 新包输入、`admission_grant_map` | `sram_manager_i`, `sram_queue_manager_i` | 入队、丢包、写 SRAM |
| `on_chip_buffer_i` | `sram_write_en`, `sram_read_en` | `sram_write_addr`, `next_allocated_addr` | cell 地址 free list 和 allocate list |
| `sram_dequeue_i` | `to_tx`, `to_dram` 两类读请求 | `sram_dequeue_scheduler_i` | 两类 SRAM 读请求排队 |
| `sram_dequeue_scheduler_i` | 两类读请求 FIFO、credit | `sram_manager_i` | 单端口 SRAM 读调度 |
| `sram_data_distribution_i` | `sram_manager_i` 返回数据、读 meta | `prefetch_buffer_enqueue_i` 或 `dram_enqueue_i` | 读回数据和 meta 对齐、分流 |
| `sram_manager_i` | `hybrid_buffer_interfac_i` | `sram_packet_buffer_i` | 实际片上双口存储 |

### `buffer_manager`：SRAM 子系统的外层封装

职责：把 `sram_packet_buffer`、`dram_packet_buffer` 和 `congestion_manager` 粘成统一缓存实体层。

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `PD_NUM_WIDTH` | `32` | 包统计位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23` | 单 AXI 端口 HBM 地址位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `SRAM_READ_REQ_FIFO_DEPTH` | `512` | SRAM 读请求 FIFO 深度 |
| `DRAM_READ_REQ_FIFO_DEPTH` | `512` | DRAM 读请求 FIFO 深度 |
| `READ_DATA_FIFO_DEPTH` | `64` | 读返回 FIFO 深度 |
| `VOQ_DEPTH_WIDTH` | `15` | VOQ 统计位宽 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `PACKED_PD_NUM` | `4` | 批量搬移 PD 数 |
| `PACKED_CELL_NUM` | `16` | 单 bucket 聚合 cell 数 |
| `STOP_EVICT_TH` | `20,` | 停止搬移阈值 |
| `AQM_DROP_TH` | `1 << 13,` | AQM 丢包阈值 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1` | 模块配置参数 |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_drop_th` | `output` | `[SRAM_ADDR_WIDTH:0]` | 调试观测信号 |
| `d_evict_th` | `output` | `[SRAM_ADDR_WIDTH:0]` | 调试观测信号 |
| `d_dram_write_en` | `output` | `1` | 调试的使能信号 |
| `d_wbuffer_hit` | `output` | `1` | 调试的 wbuffer 地址/状态 |
| `d_req_checked_valid` | `output` | `1` | 调试的有效指示 |
| `d_req_checked_type` | `output` | `1` | 调试观测信号 |
| `d_tag_lhs` | `output` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | 调试观测信号 |
| `d_tag_lhs_valid` | `output` | `1` | 调试的有效指示 |
| `d_tag_rhs` | `output` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | 调试观测信号 |
| `d_tag_rhs_valid` | `output` | `1` | 调试的有效指示 |
| `d_sched_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_wr_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_next_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_alloc_wbuffer` | `output` | `1` | 调试的 wbuffer 地址/状态 |
| `d_wbuffer_hit_cnt` | `output` | `[31:0]` | 调试的 wbuffer 地址/状态 |
| `d_next_dram_bucket_addr` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | 调试的 bucket 地址 |
| `d_wbuffer_read_queue_len` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 调试的 wbuffer 地址/状态 |
| `d_dram_write_queue_len` | `output` | `[WBUFFER_ADDR_WIDTH+1:0]` | 调试观测信号 |
| `d_dram_read_queue_len` | `output` | `[PREFETCH_ADDR_WIDTH:0]` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `cell_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | 入口包的数据通路信号 |
| `cell_valid_in` | `input` | `1` | 入口包的有效指示 |
| `cell_rd` | `output` | `1` | 入口包的握手确认信号 |
| `port_in` | `input` | `[PORT_WIDTH-1:0]` | 入口包的端口字段 |
| `cell_num_in` | `input` | `[CELL_NUM_WIDTH-1:0]` | 入口包的 cell 数字段 |
| `pkt_valid` | `input` | `1` | 入口包的有效指示 |
| `next_pkt` | `output` | `1` | 入口包的控制或状态信号 |
| `sram_enqueue` | `output` | `1` | SRAM 入队的控制或状态信号 |
| `sram_enqueue_port` | `output` | `[PORT_WIDTH-1:0]` | SRAM 入队的端口字段 |
| `sram_enqueue_cell_num` | `output` | `[CELL_NUM_WIDTH-1:0]` | SRAM 入队的 cell 数字段 |
| `sram_enqueue_start_buffer` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 入队的控制或状态信号 |
| `sram_read_to_tx_in` | `input` | `1` | 发端口 SRAM 读请求的控制或状态信号 |
| `sram_dequeue_tx_port_in` | `input` | `[PORT_WIDTH-1:0]` | 发端口 SRAM 读请求的端口字段 |
| `sram_dequeue_tx_start_buffer_in` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | 发端口 SRAM 读请求的控制或状态信号 |
| `sram_dequeue_tx_prefetch_buffer_in` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | 发端口 SRAM 读请求的 prefetch 地址 |
| `sram_read_to_tx_first_in` | `input` | `1` | 发端口 SRAM 读请求的首拍标志 |
| `sram_dequeue_tx_in` | `input` | `1` | 发端口 SRAM 读请求的控制或状态信号 |
| `sram_read_to_dram_in` | `input` | `1` | 发 DRAM SRAM 读请求的控制或状态信号 |
| `sram_dequeue_dram_port_in` | `input` | `[PORT_WIDTH-1:0]` | 发 DRAM SRAM 读请求的端口字段 |
| `sram_dequeue_dram_start_buffer_in` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | 发 DRAM SRAM 读请求的控制或状态信号 |
| `sram_read_to_dram_first_in` | `input` | `1` | 发 DRAM SRAM 读请求的首拍标志 |
| `sram_dequeue_dram_in` | `input` | `1` | 发 DRAM SRAM 读请求的控制或状态信号 |
| `sram_read_to_dram_rd_in` | `output` | `1` | 发 DRAM SRAM 读请求的握手确认信号 |
| `dram_enqueue` | `output` | `1` | DRAM 入队的控制或状态信号 |
| `dram_enqueue_port` | `output` | `[PORT_WIDTH-1:0]` | DRAM 入队的端口字段 |
| `dram_enqueue_bucket` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | DRAM 入队的 bucket 地址 |
| `dram_enqueue_cell_num` | `output` | `[CELL_NUM_WIDTH-1:0]` | DRAM 入队的 cell 数字段 |
| `dram_enqueue_wbuffer` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | DRAM 入队的 wbuffer 地址/状态 |
| `dram_read_en` | `input` | `1` | DRAM 出队的使能信号 |
| `dram_dequeue_bucket` | `input` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | DRAM 出队的 bucket 地址 |
| `dram_dequeue_port` | `input` | `[PORT_WIDTH-1:0]` | DRAM 出队的端口字段 |
| `dram_dequeue_prefetch_buffer` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | DRAM 出队的 prefetch 地址 |
| `dram_dequeue_wbuffer` | `input` | `[WBUFFER_ADDR_WIDTH-1:0]` | DRAM 出队的 wbuffer 地址/状态 |
| `wdata_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | DRAM 物理接口的数据通路信号 |
| `wdata_valid_out` | `output` | `1` | DRAM 物理接口的有效指示 |
| `wdata_rd_out` | `input` | `1` | DRAM 物理接口的握手确认信号 |
| `req_out` | `output` | `[REQ_WIDTH-1:0]` | DRAM 物理接口的控制或状态信号 |
| `req_valid_out` | `output` | `1` | DRAM 物理接口的有效指示 |
| `req_rd_out` | `input` | `1` | DRAM 物理接口的握手确认信号 |
| `rdata_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | DRAM 物理接口的数据通路信号 |
| `rdata_valid_in` | `input` | `1` | DRAM 物理接口的有效指示 |
| `rdata_rd_in` | `output` | `1` | DRAM 物理接口的握手确认信号 |
| `sram_write_en` | `output` | `1` | SRAM 写请求的使能信号 |
| `sram_write_addr` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 写请求的地址信号 |
| `sram_write_data` | `output` | `[CELL_DATA_WIDTH-1:0]` | SRAM 写请求的数据通路信号 |
| `sram_read_en` | `output` | `1` | SRAM 读请求的使能信号 |
| `sram_read_addr` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 读请求的地址信号 |
| `sram_read_data_valid_in` | `input` | `1` | SRAM 读返回的有效指示 |
| `sram_read_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | SRAM 读返回的数据通路信号 |
| `sram_read_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | SRAM 读返回的数据通路信号 |
| `sram_read_meta_out` | `output` | `[SRAM_READ_META_WIDTH-1:0]` | SRAM 读返回的控制或状态信号 |
| `sram_read_to_tx_out` | `output` | `1` | SRAM 读返回的控制或状态信号 |
| `dram_read_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | DRAM 读返回的数据通路信号 |
| `dram_read_meta_out` | `output` | `[SRAM_READ_META_WIDTH-1:0]` | DRAM 读返回的控制或状态信号 |
| `dram_read_to_tx` | `output` | `1` | DRAM 读返回的控制或状态信号 |
| `dram_read_to_tx_rd_out` | `input` | `1` | DRAM 读返回的握手确认信号 |
| `total_pkt` | `output` | `[PD_NUM_WIDTH-1:0]` | 拥塞控制的控制或状态信号 |
| `accepted_pkt` | `output` | `[PD_NUM_WIDTH-1:0]` | 拥塞控制的控制或状态信号 |
| `dropped_pkt` | `output` | `[PD_NUM_WIDTH-1:0] [0:PORT_NUM-1]` | 拥塞控制的丢弃控制/统计 |
| `total_dropped_pkt` | `output` | `[PD_NUM_WIDTH-1:0]` | 拥塞控制的丢弃控制/统计 |
| `free_sram_cells` | `output` | `[SRAM_ADDR_WIDTH:0]` | 拥塞控制的控制或状态信号 |
| `sram_voq_len` | `output` | `[SRAM_ADDR_WIDTH-1:0] [0:PORT_NUM-1]` | 拥塞控制的 VOQ 状态信号 |
| `voq_len` | `output` | `[VOQ_DEPTH_WIDTH-1:0] [0:PORT_NUM-1]` | numbered as cells |
| `dram_voq_len` | `output` | `[VOQ_DEPTH_WIDTH-1:0] [0:PORT_NUM-1]` | numbered as cells |
| `voq_state` | `output` | `[0:PORT_NUM-1]` | 拥塞控制的 VOQ 状态信号 |
| `increase_cell_tx_fifo_credit` | `input` | `1` | credits manager的 credit/容量信号 |
| `wbuffer_usage` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 统计的 wbuffer 地址/状态 |
| `running` | `output` | `1` | 模块运行完成标志 |

#### 参数传递

- 向 `sram_packet_buffer_i` 传 SRAM 地址宽度、读 FIFO 深度、prefetch 宽度和 credit 相关参数。
- 向 `dram_packet_buffer_i` 传 bucket/wbuffer/HBM 参数。
- 向 `congestion_manager_i` 传阈值和 VOQ 统计宽度。

#### 核心代码

```systemverilog
sram_packet_buffer sram_packet_buffer_i (...);
dram_packet_buffer dram_packet_buffer_i (...);
congestion_manager congestion_manager_i (...);

assign d_dram_write_en = sram_read_to_dram;
```

## 2. `sram_packet_buffer`：SRAM 侧总控

`sram_packet_buffer` 本身不做复杂算法，它主要把四个职责拼在一起：

1. `sram_enqueue_i` 负责入包和写 SRAM。
2. `sram_dequeue_i` 负责把读请求排队并送去调度。
3. `sram_data_distribution_i` 负责把读回的数据对齐后发往端口或 DRAM。
4. `on_chip_buffer_i` 负责地址生命周期。

它暴露出来的关键接口分两类：

- 对外：
  - `sram_write_en/addr/data`
  - `sram_read_en/addr`
  - `sram_read_data_out/meta_out`
- 对队列系统：
  - `sram_enqueue*`
  - `sram_dequeue_out`
  - `sram_dequeue_port_out`
  - `sram_dequeue_to_dram_out`

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `SRAM_READ_REQ_FIFO_DEPTH` | `512` | SRAM 读请求 FIFO 深度 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `CELL_ID_WIDTH` | `64` | 模块配置参数 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `PACKED_CELL_NUM` | `16` | 单 bucket 聚合 cell 数 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `READ_DATA_FIFO_DEPTH` | `64` | 读返回 FIFO 深度 |
| `READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `cell_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | 入口包的数据通路信号 |
| `cell_valid_in` | `input` | `1` | 入口包的有效指示 |
| `cell_rd` | `output` | `1` | 入口包的握手确认信号 |
| `port_in` | `input` | `[PORT_WIDTH-1:0]` | 入口包的端口字段 |
| `cell_num_in` | `input` | `[CELL_NUM_WIDTH-1:0]` | 入口包的 cell 数字段 |
| `pkt_valid` | `input` | `1` | 入口包的有效指示 |
| `next_pkt` | `output` | `1` | 入口包的控制或状态信号 |
| `pkt_drop` | `output` | `1` | pkt decision的丢弃控制/统计 |
| `admission_grant_map` | `input` | `[0:PORT_NUM-1]` | 拥塞控制的控制或状态信号 |
| `sram_write_en` | `output` | `1` | SRAM 写请求的使能信号 |
| `sram_write_addr` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 写请求的地址信号 |
| `sram_write_data` | `output` | `[CELL_DATA_WIDTH-1:0]` | SRAM 写请求的数据通路信号 |
| `sram_enqueue` | `output` | `1` | SRAM 入队的控制或状态信号 |
| `sram_enqueue_port` | `output` | `[PORT_WIDTH-1:0]` | SRAM 入队的端口字段 |
| `sram_enqueue_cell_num` | `output` | `[CELL_NUM_WIDTH-1:0]` | SRAM 入队的 cell 数字段 |
| `sram_enqueue_start_buffer` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 入队的控制或状态信号 |
| `sram_read_to_tx_in` | `input` | `1` | 发端口 SRAM 读请求的控制或状态信号 |
| `sram_dequeue_tx_port_in` | `input` | `[PORT_WIDTH-1:0]` | 发端口 SRAM 读请求的端口字段 |
| `sram_dequeue_tx_start_buffer_in` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | 发端口 SRAM 读请求的控制或状态信号 |
| `sram_dequeue_tx_prefetch_buffer_in` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | 发端口 SRAM 读请求的 prefetch 地址 |
| `sram_read_to_tx_first_in` | `input` | `1` | 发端口 SRAM 读请求的首拍标志 |
| `sram_dequeue_tx_in` | `input` | `1` | 发端口 SRAM 读请求的控制或状态信号 |
| `sram_read_to_dram_in` | `input` | `1` | 发 DRAM SRAM 读请求的控制或状态信号 |
| `sram_dequeue_dram_port_in` | `input` | `[PORT_WIDTH-1:0]` | 发 DRAM SRAM 读请求的端口字段 |
| `sram_dequeue_dram_start_buffer_in` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | 发 DRAM SRAM 读请求的控制或状态信号 |
| `sram_read_to_dram_first_in` | `input` | `1` | 发 DRAM SRAM 读请求的首拍标志 |
| `sram_dequeue_dram_in` | `input` | `1` | 发 DRAM SRAM 读请求的控制或状态信号 |
| `sram_read_to_dram_rd_in` | `output` | `1` | 发 DRAM SRAM 读请求的握手确认信号 |
| `sram_read_en` | `output` | `1` | SRAM 读请求的使能信号 |
| `sram_read_addr` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 读请求的地址信号 |
| `sram_dequeue_out` | `output` | `1` | SRAM 出队的控制或状态信号 |
| `sram_dequeue_port_out` | `output` | `[PORT_WIDTH-1:0]` | SRAM 出队的端口字段 |
| `sram_dequeue_to_dram_out` | `output` | `1` | SRAM 出队的控制或状态信号 |
| `sram_read_data_valid_in` | `input` | `1` | SRAM 读返回输入的有效指示 |
| `sram_read_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | SRAM 读返回输入的数据通路信号 |
| `sram_read_to_tx_out` | `output` | `1` | SRAM 读返回输出的控制或状态信号 |
| `sram_read_to_dram_out` | `output` | `1` | SRAM 读返回输出的控制或状态信号 |
| `sram_read_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | SRAM 读返回输出的数据通路信号 |
| `sram_read_port_out` | `output` | `[PORT_WIDTH-1:0]` | to dram |
| `sram_read_meta_out` | `output` | `[READ_META_WIDTH-1:0]` | to port |
| `increase_wbuffer_credit` | `input` | `1` | credit的 wbuffer 地址/状态 |
| `increase_cell_tx_fifo_credit` | `input` | `1` | credit的 credit/容量信号 |
| `wbuffer_usage` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 统计的 wbuffer 地址/状态 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- 向 `sram_enqueue_i` 传包输入和地址宽度。
- 向 `sram_dequeue_i` 传两类读请求 FIFO 深度和 credit 相关参数。
- 向 `sram_data_distribution_i` 传读 meta 的宽度。
- 向 `on_chip_buffer_i` 仅传 `ADDR_WIDTH = SRAM_ADDR_WIDTH`。

### 核心代码

```systemverilog
assign sram_read_en = sram_read_to_dram | sram_read_to_tx;
assign sram_read_addr = (sram_read_first) ? first_cell_addr : sram_next_allocated_addr;

sram_enqueue sram_enqueue_i (...);
sram_dequeue sram_dequeue_i (...);
sram_data_distribution sram_data_distribution_i (...);
on_chip_buffer on_chip_buffer_i (...);
```

## 3. `sram_enqueue`：从包到 SRAM cell

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `PORT_NUM` | `8` | 端口数量 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `port_in` | `input` | `[PORT_WIDTH-1:0]` | 入口包的端口字段 |
| `cell_num_in` | `input` | `[CELL_NUM_WIDTH-1:0]` | 入口包的 cell 数字段 |
| `pkt_valid` | `input` | `1` | 入口包的有效指示 |
| `next_pkt` | `output` | `1` | 入口包的控制或状态信号 |
| `pkt_drop` | `output` | `1` | SRAM 入队的丢弃控制/统计 |
| `sram_enqueue` | `output` | `1` | SRAM 入队的控制或状态信号 |
| `sram_enqueue_port` | `output` | `[PORT_WIDTH-1:0]` | SRAM 入队的端口字段 |
| `sram_enqueue_cell_num` | `output` | `[CELL_NUM_WIDTH-1:0]` | SRAM 入队的 cell 数字段 |
| `sram_enqueue_start_buffer` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 入队的控制或状态信号 |
| `cell_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | cell 输入的数据通路信号 |
| `cell_valid_in` | `input` | `1` | cell 输入的有效指示 |
| `cell_rd` | `output` | `1` | cell 输入的握手确认信号 |
| `cell_write_to_sram` | `output` | `[CELL_DATA_WIDTH-1:0]` | cell 输出的数据通路信号 |
| `sram_write_en` | `output` | `1` | cell 输出的使能信号 |
| `sram_write_addr` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | cell 输出的地址信号 |
| `admission_grant_map` | `input` | `[0:PORT_NUM-1]` | 拥塞控制的控制或状态信号 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- 由 `sram_packet_buffer` 原样透传，不派生额外局部参数。

### 核心代码

```systemverilog
localparam IDLE = 3'b000;
localparam PD_JUDGE = 3'b001;
localparam PD_ENQ_SRAM = 3'b010;
localparam PD_ENQ_SRAM_LAST = 3'b011;
localparam PD_DROP = 3'b100;
localparam PD_DROP_LAST = 3'b101;

if (admission_grant_map[port_in_reg] == DROP) begin
    pd_judge_result = DROP;
    sram_write_en = 0;
end
else begin
    pd_judge_result = ADMIT;
    sram_write_en = 1;
end
```

### 3.1 状态机

`IDLE -> PD_JUDGE -> PD_ENQ_SRAM/PD_DROP -> *_LAST`

含义：

- `IDLE`
  - 等待一个新包开始
  - 通过 `next_pkt` 告诉上游是否可以发下一个包
- `PD_JUDGE`
  - 读取 `admission_grant_map[port]`
  - 决定进入写 SRAM 还是整包丢弃
- `PD_ENQ_SRAM`
  - 逐 cell 写入 SRAM
- `PD_ENQ_SRAM_LAST`
  - 最后一个 cell 写完时拉高 `sram_enqueue`
- `PD_DROP / PD_DROP_LAST`
  - 丢弃整包，不写 SRAM，最后一个 cell 时拉高 `pkt_drop`

### 3.2 与 `congestion_manager` 的关系

`sram_enqueue_i` 自己不做阈值判断，所有准入决策来自 `congestion_manager_i` 输出的 `admission_grant_map`。

也就是说：

- 准入策略在 `congestion_manager`
- 执行动作在 `sram_enqueue`

### 3.3 与 `on_chip_buffer` 的关系

`sram_enqueue_i` 不自己生成写地址，而是直接消费 `on_chip_buffer_i.next_free_addr`。

所以一条新 cell 的写入链是：

```text
on_chip_buffer_i.next_free_addr
  -> sram_enqueue_i.sram_write_addr
  -> hybrid_buffer_interfac_i
  -> sram_manager_i
```

包的首地址在 `PD_JUDGE` 阶段被记入 `start_sram_buffer_reg`，最终写入 SRAM PD。

## 4. `on_chip_buffer`：SRAM cell 地址生命周期

`on_chip_buffer` 维护两套逻辑：

- free list：谁是下一个可分配地址
- allocate list：某个已分配地址的“下一个地址”是谁

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `DATA_WIDTH` | `4096` | 数据位宽 |
| `ADDR_WIDTH` | `12` | 地址位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `next_free_addr` | `output` | `[ADDR_WIDTH-1:0]` | 分配端口的地址信号 |
| `alloc_en` | `input` | `1` | 分配端口的使能信号 |
| `return_addr` | `input` | `[ADDR_WIDTH-1:0]` | 释放端口的地址信号 |
| `free_en` | `input` | `1` | 释放端口的使能信号 |
| `next_allocated_addr` | `output` | `[ADDR_WIDTH-1:0]` | 释放端口的地址信号 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- `sram_packet_buffer` 仅把 `ADDR_WIDTH = SRAM_ADDR_WIDTH` 映射进来；`DATA_WIDTH` 不实际参与逻辑宽度计算。

### 核心代码

```systemverilog
fwft_fifo on_chip_buffer_free_list_i (...);
global_addr_mem global_addr_mem_allocate_list_i (...);

assign free_w_en = (state == RST) ? 1'b1 : free_en;
assign free_w_data = (state == RST) ? rst_addr : return_addr;
```

### 4.1 资源结构

- `on_chip_buffer_free_list_i : fwft_fifo`
  - 保存空闲地址
- `global_addr_mem_allocate_list_i`
  - 保存“地址到下一地址”的链接关系

### 4.2 关键行为

| 事件 | 动作 |
| --- | --- |
| `alloc_en` | 从 free list 弹出一个新地址，作为当前写入地址 |
| `free_en` | 把 `return_addr` 放回 free list，并从 allocate list 读出它的后继地址 |

`sram_packet_buffer` 中的：

- `sram_write_addr = next_free_addr`
- `sram_read_addr = sram_read_first ? first_cell_addr : sram_next_allocated_addr`

意味着首 cell 读用 PD 中的起始地址，后续 cell 读靠 `on_chip_buffer` 中保存的链接关系沿链表前进。

## 5. `sram_dequeue`：把两类读请求排队

`sram_dequeue` 不直接决定谁先读，它只做三件事：

1. 把 `to_tx` 请求写入 `sram_read_to_tx_fifo_i`
2. 把 `to_dram` 请求写入 `sram_read_to_dram_fifo_i`
3. 把两个 FIFO 的头部请求送给 `sram_dequeue_scheduler_i`

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `SRAM_READ_REQ_FIFO_DEPTH` | `512` | SRAM 读请求 FIFO 深度 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `CELL_ID_WIDTH` | `64` | 模块配置参数 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `PACKED_CELL_NUM` | `16` | 单 bucket 聚合 cell 数 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `READ_DATA_FIFO_DEPTH` | `64` | 读返回 FIFO 深度 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_wbuffer_balance` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 调试的 wbuffer 地址/状态 |
| `d_cell_tx_fifo_balance` | `output` | `[$clog2(READ_DATA_FIFO_DEPTH):0]` | 调试的 credit/容量信号 |
| `d_wbuffer_credit_req` | `output` | `[CELL_NUM_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_cell_tx_credit_req` | `output` | `[CELL_NUM_WIDTH-1:0]` | 调试的 credit/容量信号 |
| `d_decrease_wbuffer_credit` | `output` | `1` | 调试的 wbuffer 地址/状态 |
| `d_decrease_cell_tx_credit` | `output` | `1` | 调试的 credit/容量信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `sram_read_to_tx_in` | `input` | `1` | 发端口 SRAM 读请求的控制或状态信号 |
| `sram_dequeue_tx_port_in` | `input` | `[PORT_WIDTH-1:0]` | 发端口 SRAM 读请求的端口字段 |
| `sram_dequeue_tx_start_buffer_in` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | 发端口 SRAM 读请求的控制或状态信号 |
| `sram_dequeue_tx_prefetch_buffer_in` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | 发端口 SRAM 读请求的 prefetch 地址 |
| `sram_read_to_tx_first_in` | `input` | `1` | 发端口 SRAM 读请求的首拍标志 |
| `sram_dequeue_tx_in` | `input` | `1` | 发端口 SRAM 读请求的控制或状态信号 |
| `sram_read_to_dram_in` | `input` | `1` | 发 DRAM SRAM 读请求的控制或状态信号 |
| `sram_dequeue_dram_port_in` | `input` | `[PORT_WIDTH-1:0]` | 发 DRAM SRAM 读请求的端口字段 |
| `sram_dequeue_dram_start_buffer_in` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | 发 DRAM SRAM 读请求的控制或状态信号 |
| `sram_read_to_dram_first_in` | `input` | `1` | 发 DRAM SRAM 读请求的首拍标志 |
| `sram_dequeue_dram_in` | `input` | `1` | 发 DRAM SRAM 读请求的控制或状态信号 |
| `sram_read_to_dram_rd_in` | `output` | `1` | 发 DRAM SRAM 读请求的握手确认信号 |
| `sram_dequeue` | `output` | `1` | SRAM 读请求的控制或状态信号 |
| `sram_dequeue_port_out` | `output` | `[PORT_WIDTH-1:0]` | SRAM 读请求的端口字段 |
| `sram_dequeue_prefetch_buffer_out` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | SRAM 读请求的 prefetch 地址 |
| `sram_read_to_dram_out` | `output` | `1` | SRAM 读请求的控制或状态信号 |
| `sram_read_to_tx_out` | `output` | `1` | SRAM 读请求的控制或状态信号 |
| `sram_read_addr` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 读请求的地址信号 |
| `sram_read_first` | `output` | `1` | SRAM 读请求的首拍标志 |
| `increase_wbuffer_credit` | `input` | `1` | credit的 wbuffer 地址/状态 |
| `increase_cell_tx_fifo_credit` | `input` | `1` | credit的 credit/容量信号 |
| `wbuffer_usage` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 统计的 wbuffer 地址/状态 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- 自身主要作为装配层，向内部 `fwft_fifo` 和 `sram_dequeue_scheduler_i` 透传这些参数。

### 核心代码

```systemverilog
fwft_fifo sram_read_to_tx_fifo_i (...);
fwft_fifo sram_read_to_dram_fifo_i (...);
sram_dequeue_scheduler sram_dequeue_scheduler_i (...);
```

### 5.1 两类 FIFO

| FIFO 实例 | 存的内容 |
| --- | --- |
| `sram_read_to_tx_fifo_i` | `{prefetch_buffer, port, start_buffer, first, dequeue_last}` |
| `sram_read_to_dram_fifo_i` | `{port, start_buffer, first, dequeue_last}` |

两类请求都保留：

- 当前是否首 cell
- 当前读出后是否应视为该包在 SRAM 的最后一次出队

这样调度器在发起读请求时就知道：

- 本次读出的数据最终去端口还是去 DRAM
- 本次读是否意味着该包在 SRAM 中已经完成逻辑出队

## 6. `sram_dequeue_scheduler`：片上唯一读口的仲裁点

这是 SRAM 子系统最关键的控制模块。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `CELL_ID_WIDTH` | `64` | 模块配置参数 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `PACKED_CELL_NUM` | `16` | 单 bucket 聚合 cell 数 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `READ_DATA_FIFO_DEPTH` | `64` | 读返回 FIFO 深度 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_wbuffer_balance` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 调试的 wbuffer 地址/状态 |
| `d_cell_tx_fifo_balance` | `output` | `[$clog2(READ_DATA_FIFO_DEPTH):0]` | 调试的 credit/容量信号 |
| `d_wbuffer_credit_req` | `output` | `[CELL_NUM_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_cell_tx_credit_req` | `output` | `[CELL_NUM_WIDTH-1:0]` | 调试的 credit/容量信号 |
| `d_decrease_wbuffer_credit` | `output` | `1` | 调试的 wbuffer 地址/状态 |
| `d_decrease_cell_tx_credit` | `output` | `1` | 调试的 credit/容量信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `sram_read_to_tx_in` | `input` | `1` | 发端口 SRAM 调度输入的控制或状态信号 |
| `sram_dequeue_tx_port` | `input` | `[PORT_WIDTH-1:0]` | 发端口 SRAM 调度输入的端口字段 |
| `sram_dequeue_tx_start_buffer` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | 发端口 SRAM 调度输入的控制或状态信号 |
| `sram_dequeue_tx_prefetch_buffer` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | 发端口 SRAM 调度输入的 prefetch 地址 |
| `sram_read_to_tx_first` | `input` | `1` | 发端口 SRAM 调度输入的首拍标志 |
| `sram_dequeue_tx` | `input` | `1` | 发端口 SRAM 调度输入的控制或状态信号 |
| `sram_read_to_tx_rd` | `output` | `1` | 发端口 SRAM 调度输入的握手确认信号 |
| `sram_read_to_dram_in` | `input` | `1` | 发 DRAM SRAM 调度输入的控制或状态信号 |
| `sram_dequeue_dram_port` | `input` | `[PORT_WIDTH-1:0]` | 发 DRAM SRAM 调度输入的端口字段 |
| `sram_dequeue_dram_start_buffer` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | 发 DRAM SRAM 调度输入的控制或状态信号 |
| `sram_read_to_dram_first` | `input` | `1` | 发 DRAM SRAM 调度输入的首拍标志 |
| `sram_dequeue_dram` | `input` | `1` | 发 DRAM SRAM 调度输入的控制或状态信号 |
| `sram_read_to_dram_rd` | `output` | `1` | 发 DRAM SRAM 调度输入的握手确认信号 |
| `sram_dequeue` | `output` | `1` | sram read req out的控制或状态信号 |
| `sram_dequeue_port_out` | `output` | `[PORT_WIDTH-1:0]` | sram read req out的端口字段 |
| `sram_dequeue_prefetch_buffer_out` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | sram read req out的 prefetch 地址 |
| `sram_read_to_dram_out` | `output` | `1` | sram read req out的控制或状态信号 |
| `sram_read_to_tx_out` | `output` | `1` | sram read req out的控制或状态信号 |
| `sram_read_addr` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | sram read req out的地址信号 |
| `sram_read_first` | `output` | `1` | sram read req out的首拍标志 |
| `sram_read_rd` | `input` | `1` | sram read req out的握手确认信号 |
| `increase_wbuffer_credit` | `input` | `1` | credit的 wbuffer 地址/状态 |
| `increase_cell_tx_fifo_credit` | `input` | `1` | credit的 credit/容量信号 |
| `wbuffer_usage` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 统计的 wbuffer 地址/状态 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- 由 `sram_dequeue` 传入，并向外只暴露控制结果，不再继续传递。

### 核心代码

```systemverilog
assign sram_read_to_dram_credit_grant = wbuffer_balance >= wbuffer_credit_req;
assign sram_read_to_tx_credit_grant = cell_tx_fifo_balance >= cell_tx_credit_req;

if (last_pkt_tx_done) begin
    if (sram_read_to_tx_reg) begin
        next_gnt = 0;
    end
    else if (sram_read_to_dram_reg) begin
        next_gnt = 1;
    end
end
```

### 6.1 它调度什么

它在两类请求之间选择一类去驱动唯一的 `sram_read_en/sram_read_addr`：

- `sram_read_to_tx_in`
- `sram_read_to_dram_in`

### 6.2 优先级

当上一个包传输结束时：

1. 如果当前有 `to_tx` 请求，则优先发 `to_tx`
2. 否则再发 `to_dram`

这和 README 中“片上发包优先于片上搬移到片外”是一致的。

### 6.3 credit 约束

调度器内部维护两个余额：

- `wbuffer_balance`
  - 控制是否允许 SRAM 向 DRAM 方向继续搬移
- `cell_tx_fifo_balance`
  - 控制是否允许 SRAM 向 prefetch/tx 方向继续送数据

对应关系：

| 方向 | 所需 credit |
| --- | --- |
| `to_tx` | `cell_tx_credit_req`，周期性按 `PD_CELL_NUM` 归零 |
| `to_dram` | `wbuffer_credit_req`，周期性按 `PACKED_CELL_NUM` 归零 |

含义是：

- 端口发送路径至少要有足够 prefetch / read FIFO 容量
- DRAM 搬移路径至少要有足够 wbuffer 容量

### 6.4 它产生的输出

调度器输出：

- `sram_read_addr`
- `sram_read_first`
- `sram_dequeue_port_out`
- `sram_dequeue_prefetch_buffer_out`
- `sram_read_to_tx_out` / `sram_read_to_dram_out`
- `sram_dequeue`

其中 `sram_dequeue` 的含义不是“发起一次读”这么简单，它表示：

- 如果这是该包对应方向上的最后一次 cell 读出，那么队列/统计系统可以把这次视为真正出队

## 7. `sram_manager`：实际片上存储

`sram_manager` 是一个很薄的封装层，核心存储宏是：

- `global_cell_mem`

它做的事情只有：

- 把来自 `hybrid_buffer_interface` 的写请求打一拍后写入 BRAM
- 把读地址打一拍后发起 BRAM 读
- 用两级 `sram_read_data_valid_r1/r2` 形成读数据有效信号

因此可以把它理解成：

- 物理 SRAM 宏的统一访问口
- 对上隐藏具体 BRAM 时序

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `sram_write_en` | `input` | `1` | SRAM 写请求的使能信号 |
| `sram_write_data` | `input` | `[CELL_DATA_WIDTH-1:0]` | SRAM 写请求的数据通路信号 |
| `sram_write_addr` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 写请求的地址信号 |
| `sram_read_en` | `input` | `1` | SRAM 读请求的使能信号 |
| `sram_read_addr` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 读请求的地址信号 |
| `sram_read_data` | `output` | `[CELL_DATA_WIDTH-1:0]` | SRAM 读返回的数据通路信号 |
| `sram_read_data_valid` | `output` | `1` | SRAM 读返回的有效指示 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- 由 `switch_top_hybrid` 传入，不再向下传播，直接绑定存储宏宽度。

### 核心代码

```systemverilog
assign sram_read_data_valid = sram_read_data_valid_r2;

always @(posedge clk) begin
    sram_read_data_valid_r1 <= sram_read_en;
    sram_read_data_valid_r2 <= sram_read_data_valid_r1;
end
```

## 8. `sram_data_distribution`：读回数据与 meta 对齐

SRAM 读口只有一条数据流，但上层逻辑需要知道这条数据应该：

- 发往端口 prefetch
- 还是发往 DRAM batch 写入

`sram_data_distribution` 用两个 FIFO 做对齐：

- `sram_read_meta_fifo_i`
- `sram_read_data_fifo_i`

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `sram_read_to_dram_in` | `input` | `1` | sram read meta in的控制或状态信号 |
| `sram_read_to_tx_in` | `input` | `1` | sram read meta in的控制或状态信号 |
| `sram_read_port_in` | `input` | `[PORT_WIDTH-1:0]` | sram read meta in的端口字段 |
| `sram_read_meta_in` | `input` | `[SRAM_READ_META_WIDTH-1:0]` | sram read meta in的控制或状态信号 |
| `sram_read_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | SRAM 读返回输入的数据通路信号 |
| `sram_read_data_valid_in` | `input` | `1` | SRAM 读返回输入的有效指示 |
| `sram_read_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | SRAM 读返回输出的数据通路信号 |
| `sram_read_port_out` | `output` | `[PORT_WIDTH-1:0]` | SRAM 读返回输出的端口字段 |
| `sram_read_meta_out` | `output` | `[SRAM_READ_META_WIDTH-1:0]` | SRAM 读返回输出的控制或状态信号 |
| `sram_read_to_dram_out` | `output` | `1` | need reset |
| `sram_read_to_tx_out` | `output` | `1` | need reset |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- 由 `sram_packet_buffer` 传入，只实例化两个对齐 FIFO。

### 核心代码

```systemverilog
assign data_valid = sram_read_meta_valid_reg & sram_read_data_valid_reg;
assign sram_read_to_tx_out = data_valid & sram_read_to_tx_reg;
assign sram_read_to_dram_out = data_valid & sram_read_to_dram_reg;

fwft_fifo sram_read_meta_fifo_i (...);
fwft_fifo sram_read_data_fifo_i (...);
```

### 8.1 它的输入

- `sram_read_to_tx_in`
- `sram_read_to_dram_in`
- `sram_read_port_in`
- `sram_read_meta_in`
- `sram_read_data_in`

### 8.2 它的输出

- `sram_read_data_out`
- `sram_read_port_out`
- `sram_read_meta_out`
- `sram_read_to_tx_out`
- `sram_read_to_dram_out`

因此它相当于把“SRAM 返回数据”和“当时那次读请求的上下文”重新配对。

## 9. SRAM 子系统的典型互联表

| 上游实例 | 下游实例 | 信号/数据 | 作用 |
| --- | --- | --- | --- |
| `congestion_manager_i` | `sram_enqueue_i` | `admission_grant_map` | 控制该包是否准入 |
| `on_chip_buffer_i` | `sram_enqueue_i` | `next_free_addr` | 提供写 SRAM 地址 |
| `sram_enqueue_i` | `sram_manager_i` | `sram_write_en/addr/data` | 实际写 cell |
| `sram_enqueue_i` | `sram_queue_manager_i` | `sram_enqueue*` | 形成 SRAM PD 入队 |
| `port_tx_dequeue_i` | `sram_dequeue_i` | `sram_read_to_tx*` | 请求把 SRAM 包读到发包路径 |
| `sram_to_dram_dequeue_i` | `sram_dequeue_i` | `sram_read_to_dram*` | 请求把 SRAM 包读到 DRAM 搬移路径 |
| `sram_dequeue_i` | `sram_dequeue_scheduler_i` | 两类读请求 FIFO 头部 | 仲裁单一读口 |
| `sram_dequeue_scheduler_i` | `sram_manager_i` | `sram_read_addr`, `sram_read_en` | 发起实际片上读 |
| `sram_manager_i` | `sram_data_distribution_i` | `sram_read_data*` | 返回 cell |
| `sram_data_distribution_i` | `prefetch_buffer_enqueue_i` | `to_tx` 数据流 | 回填 prefetch |
| `sram_data_distribution_i` | `dram_enqueue_i` | `to_dram` 数据流 | 聚合成 DRAM bucket |

## 10. 读这部分代码时最关键的结论

- SRAM 数据实体由 `sram_packet_buffer` 管，但真正的统计和阈值在 `congestion_manager`。
- SRAM 地址生命周期完全交给 `on_chip_buffer`，上层模块只消费“当前地址”和“下一地址”。
- 单一 SRAM 读口的仲裁集中在 `sram_dequeue_scheduler`，它也是 SRAM 与 DRAM/prefetch 两个后续子系统的分叉点。
- `sram_data_distribution` 是读回路径的“上下文重建器”，确保数据不会脱离原请求语义。
