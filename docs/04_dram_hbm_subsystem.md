# DRAM / HBM 后端子系统

本篇覆盖：

- `dram_packet_buffer`
- `dram_enqueue`
- `dram_dequeue`
- `dram_bucket_list`
- `dram_bucket_ref_cnt`
- `dram_control_unit`
- `wbuffer`
- `wbuffer_tag`
- `check_cache`
- `read_first_scheduler`
- `dram_cell_arbitrator`
- `hbm_manager`
- `dram_load_balance`
- `wr_engine`
- `req2axi`
- `segmentation`
- `integration`

这是整个项目里层级最深的一段：  
前端把“需要写/读 DRAM 的抽象请求”交进来，后端把它变成多 AXI 通道的 HBM 事务。

## 1. 分层总图

```mermaid
graph TD
    A[dram_packet_buffer_i] --> B[dram_enqueue_i]
    A --> C[dram_dequeue_i]
    A --> D[dram_bucket_list_i]
    A --> E[dram_bucket_ref_cnt_i]
    A --> F[dram_control_unit_i]
    F --> G[wbuffer_i]
    F --> H[read_first_scheduler_i]
    F --> I[wbuffer_tag_i]
    F --> J[check_cache_i]
    F --> K[dram_cell_arbitrator_i]
    L[hbm_manager_i] --> M[dram_load_balance_i]
    L --> N[wr_eng_set[i].wr_engine_i]
    N --> O[req2axi_i]
    N --> P[segmentation_i]
    N --> Q[integration_i]
    N --> R[hbm_0]
    F --> L
```

## 2. `dram_packet_buffer`：DRAM 侧总装

`dram_packet_buffer` 的职责可以概括成一句话：

把来自 SRAM 的搬移数据聚成 bucket，交给 HBM 后端，并在回读时负责 bucket 生命周期。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23` | 单 AXI 端口 HBM 地址位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `DRAM_READ_REQ_FIFO_DEPTH` | `512` | DRAM 读请求 FIFO 深度 |
| `PACKED_CELL_NUM` | `16` | 单 bucket 聚合 cell 数 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1` | 模块配置参数 |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `DRAM_READ_META_WIDTH` | `SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_free_dram_bucket` | `output` | `1` | 调试的 bucket 地址 |
| `d_next_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_wbuffer_hit` | `output` | `1` | 调试的 wbuffer 地址/状态 |
| `d_req_checked_valid` | `output` | `1` | 调试的有效指示 |
| `d_req_checked_type` | `output` | `1` | 调试观测信号 |
| `d_tag_lhs` | `output` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | 调试观测信号 |
| `d_tag_lhs_valid` | `output` | `1` | 调试的有效指示 |
| `d_tag_rhs` | `output` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | 调试观测信号 |
| `d_tag_rhs_valid` | `output` | `1` | 调试的有效指示 |
| `d_sched_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_wr_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_alloc_wbuffer` | `output` | `1` | 调试的 wbuffer 地址/状态 |
| `d_wbuffer_hit_cnt` | `output` | `[31:0]` | 调试的 wbuffer 地址/状态 |
| `d_next_dram_bucket_addr` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | 调试的 bucket 地址 |
| `d_wbuffer_read_queue_len` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 调试的 wbuffer 地址/状态 |
| `d_dram_write_queue_len` | `output` | `[WBUFFER_ADDR_WIDTH+1:0]` | 调试观测信号 |
| `d_dram_read_queue_len` | `output` | `[PREFETCH_ADDR_WIDTH:0]` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `dram_write_en` | `input` | `1` | dram write的使能信号 |
| `cell_sram_to_dram` | `input` | `[CELL_DATA_WIDTH-1:0]` | dram write的数据通路信号 |
| `cell_sram_to_dram_port` | `input` | `[PORT_WIDTH-1:0]` | dram write的端口字段 |
| `dram_enqueue` | `output` | `1` | DRAM 入队的控制或状态信号 |
| `dram_enqueue_port` | `output` | `[PORT_WIDTH-1:0]` | DRAM 入队的端口字段 |
| `dram_enqueue_cell_num` | `output` | `[CELL_NUM_WIDTH-1:0]` | DRAM 入队的 cell 数字段 |
| `dram_enqueue_bucket` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | DRAM 入队的 bucket 地址 |
| `dram_enqueue_wbuffer` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | DRAM 入队的 wbuffer 地址/状态 |
| `dram_read_en` | `input` | `1` | DRAM 出队的使能信号 |
| `dram_dequeue_bucket` | `input` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | DRAM 出队的 bucket 地址 |
| `dram_dequeue_port` | `input` | `[PORT_WIDTH-1:0]` | DRAM 出队的端口字段 |
| `dram_dequeue_prefetch_buffer` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | DRAM 出队的 prefetch 地址 |
| `dram_dequeue_wbuffer` | `input` | `[WBUFFER_ADDR_WIDTH-1:0]` | DRAM 出队的 wbuffer 地址/状态 |
| `dram_dequeue` | `output` | `1` | DRAM 出队的控制或状态信号 |
| `dram_read_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | dram read data out的数据通路信号 |
| `read_meta_out` | `output` | `[SRAM_READ_META_WIDTH-1:0]` | dram read data out的控制或状态信号 |
| `dram_read_to_tx` | `output` | `1` | dram read data out的控制或状态信号 |
| `dram_read_to_tx_rd` | `input` | `1` | dram read data out的握手确认信号 |
| `wdata_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | DRAM 物理接口的数据通路信号 |
| `wdata_valid_out` | `output` | `1` | DRAM 物理接口的有效指示 |
| `wdata_rd_out` | `input` | `1` | DRAM 物理接口的握手确认信号 |
| `req_out` | `output` | `[REQ_WIDTH-1:0]` | DRAM 物理接口的控制或状态信号 |
| `req_valid_out` | `output` | `1` | DRAM 物理接口的有效指示 |
| `req_rd_out` | `input` | `1` | DRAM 物理接口的握手确认信号 |
| `rdata_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | DRAM 物理接口的数据通路信号 |
| `rdata_valid_in` | `input` | `1` | DRAM 物理接口的有效指示 |
| `rdata_rd_in` | `output` | `1` | DRAM 物理接口的握手确认信号 |
| `increase_wbuffer_credit` | `output` | `1` | credit的 wbuffer 地址/状态 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- `dram_enqueue_i` 消费 bucket / wbuffer 地址宽度和 `PACKED_CELL_NUM`。
- `dram_dequeue_i` 消费 DRAM PD 解包所需的宽度。
- `dram_control_unit_i` 消费大部分 HBM 事务相关参数。
- `dram_bucket_list_i` 和 `dram_bucket_ref_cnt_i` 只消费 bucket 宽度。

### 核心代码

```systemverilog
dram_enqueue dram_enqueue_i (...);
dram_dequeue dram_dequeue_i (...);
dram_bucket_list dram_bucket_list_i (...);
dram_bucket_ref_cnt dram_bucket_ref_cnt_i (...);
dram_control_unit dram_control_unit_i (...);
```

### 2.1 五个子块的角色

| 实例名 | 模块 | 作用 |
| --- | --- | --- |
| `dram_enqueue_i` | `dram_enqueue` | 把 SRAM 搬移来的 cell 聚成一个 bucket，并生成写请求 |
| `dram_dequeue_i` | `dram_dequeue` | 把一个 DRAM PD 展开成逐 cell 读请求 |
| `dram_bucket_list_i` | `dram_bucket_list` | 分配和回收 bucket 地址 |
| `dram_bucket_ref_cnt_i` | `dram_bucket_ref_cnt` | 跟踪每个 bucket 已经被发出多少个 cell |
| `dram_control_unit_i` | `dram_control_unit` | 管理 wbuffer、调度读写请求、处理 HBM 返回数据 |

## 3. `dram_enqueue`：把 SRAM 读流聚成 DRAM bucket

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23` | 单 AXI 端口 HBM 地址位宽 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `PACKED_CELL_NUM` | `16` | 单 bucket 聚合 cell 数 |
| `PD_META_WIDTH` | `PORT_WIDTH + CELL_NUM_WIDTH + DRAM_BUCKET_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `dram_write_en` | `input` | `1` | cell 输入的使能信号 |
| `cell_sram_to_dram` | `input` | `[CELL_DATA_WIDTH-1:0]` | cell 输入的数据通路信号 |
| `cell_sram_to_dram_port` | `input` | `[PORT_WIDTH-1:0]` | cell 输入的端口字段 |
| `next_dram_bucket_addr` | `input` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | dram bucket addr alloc的 bucket 地址 |
| `alloc_dram_bucket` | `output` | `1` | dram bucket addr alloc的 bucket 地址 |
| `next_wbuffer_addr` | `input` | `[WBUFFER_ADDR_WIDTH-1:0]` | wbuffer alloc的 wbuffer 地址/状态 |
| `alloc_wbuffer` | `output` | `1` | wbuffer alloc的 wbuffer 地址/状态 |
| `cell_write_out` | `output` | `[CELL_DATA_WIDTH-1:0] = 0` | do not need reset |
| `wr_en` | `output` | `1` | need reset |
| `wr_dram_addr` | `output` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | data to wbuffer的地址信号 |
| `wr_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | data to wbuffer的 wbuffer 地址/状态 |
| `dram_enqueue` | `output` | `1` | DRAM 入队的控制或状态信号 |
| `dram_enqueue_port` | `output` | `[PORT_WIDTH-1:0]` | DRAM 入队的端口字段 |
| `dram_enqueue_cell_num` | `output` | `[CELL_NUM_WIDTH-1:0]` | DRAM 入队的 cell 数字段 |
| `dram_enqueue_bucket` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | DRAM 入队的 bucket 地址 |
| `dram_enqueue_wbuffer` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | DRAM 入队的 wbuffer 地址/状态 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 来自 `dram_packet_buffer`，输出的 `wr_dram_addr` 和 `dram_enqueue_*` 被下游 `dram_control_unit`、`dram_queue_manager` 消费。

### 核心代码

```systemverilog
assign wr_dram_addr = {next_dram_bucket_addr_reg, cnt, 1'b0};

if (cnt == PACKED_CELL_NUM - 1) begin
    dram_enqueue <= 1;
    dram_enqueue_cell_num <= PACKED_CELL_NUM;
end
```

### 3.1 入口

它接收来自 `sram_data_distribution` 的流：

- `dram_write_en`
- `cell_sram_to_dram`
- `cell_sram_to_dram_port`

### 3.2 资源申请

对一个新的 bucket：

- 当 `cnt == 0` 且 `wr_en` 时，申请一个新的 `dram_bucket`
- 每个 cell 到来时，都申请一个新的 `wbuffer` 地址

### 3.3 地址形成

写 HBM 时使用的地址是：

```text
wr_dram_addr = {next_dram_bucket_addr_reg, cnt, 1'b0}
```

其中：

- `next_dram_bucket_addr_reg` 标识 bucket
- `cnt` 标识 bucket 内第几个 cell
- 最低位固定 0，对应更低层事务对齐

### 3.4 何时产生 DRAM PD

只有当累计到 `PACKED_CELL_NUM` 个 cell 时，才拉高：

- `dram_enqueue`

并输出：

```text
{dram_enqueue_wbuffer, dram_enqueue_bucket, port, cell_num=PACKED_CELL_NUM}
```

这就是放入 `dram_queue_manager` 的 DRAM PD。

## 4. `dram_bucket_list`：bucket 空闲链表

`dram_bucket_list` 在复位阶段先初始化一条线性 free list。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `alloc_en` | `input` | `1` | 分配端口的使能信号 |
| `next_dram_bucket_addr` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | 分配端口的 bucket 地址 |
| `free_en` | `input` | `1` | 释放端口的使能信号 |
| `dram_bucket_addr_returned` | `input` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | 释放端口的 bucket 地址 |
| `running` | `output` | `1` | need reset |
| `d_dram_bucket_addr_tail` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | 调试的 bucket 地址 |

### 参数传递

- 由 `dram_packet_buffer` 传入，不再下发。

### 核心代码

```systemverilog
assign b_free_w_data = (state == RST) ? b_rst_data : b_dram_bucket_addr_returned;
assign b_free_w_addr = (state == RST) ? b_rst_addr : b_dram_bucket_addr_tail;
assign b_free_w_en = (state == RST) ? 1'b1 : free_en;

dram_bucket_mem dram_bucket_mem_i (...);
```

### 4.1 资源结构

- `dram_bucket_mem_i`
  - 实际保存“某个 bucket 的下一个空闲 bucket 是谁”

### 4.2 运行期行为

| 事件 | 动作 |
| --- | --- |
| `alloc_en` | 从 free list 头部取出一个 bucket |
| `free_en` | 把 `dram_bucket_addr_returned` 接回 free list 尾部 |

因此它本质上就是一个 bucket 地址池。

## 5. `dram_bucket_ref_cnt`：bucket 释放时机

DRAM bucket 的释放不是在请求发出时，而是在数据真正被端口路径消费时。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `PACKED_CELL_NUM` | `16` | 单 bucket 聚合 cell 数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `ref_cnt_update_en` | `input` | `1` | update ref cnt的使能信号 |
| `ref_cnt_update_addr` | `input` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | update ref cnt的地址信号 |
| `free_dram_bucket` | `output` | `1` | need reset |
| `dram_bucket_addr_returned` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0] = 0` | free en的 bucket 地址 |
| `running` | `output` | `1` | do not need reset |
| `d_ref_cnt_read` | `output` | `[CELL_NUM_WIDTH-1:0]` | 调试观测信号 |

### 参数传递

- `dram_packet_buffer` 向它传递 `read_dram_bucket_addr` 和回收触发。

### 核心代码

```systemverilog
if (ref_cnt_next == PACKED_CELL_NUM - 1) begin
    ref_cnt_update_r1 <= #TCQ 0;
    free_dram_bucket <= #TCQ 1;
    dram_bucket_addr_returned <= #TCQ ref_cnt_update_addr_r1;
end
```

### 5.1 更新触发

在 `dram_packet_buffer` 中，更新条件是：

```text
ref_cnt_update_en = dram_read_to_tx & dram_read_to_tx_rd
ref_cnt_update_addr = read_dram_bucket_addr
```

即：

- 该 cell 已经从 DRAM 路径输出
- 下游真的接收了它

### 5.2 释放规则

如果某个 bucket 的引用计数达到 `PACKED_CELL_NUM - 1`，下一次更新后：

- `free_dram_bucket = 1`
- `dram_bucket_addr_returned = ref_cnt_update_addr`

然后 bucket 回到 `dram_bucket_list_i`。

## 6. `dram_dequeue`：把 DRAM PD 展开成逐 cell 读请求

对输入的一个 DRAM PD：

- `dram_dequeue_bucket`
- `dram_dequeue_wbuffer`
- `dram_dequeue_prefetch_buffer`

它逐 cell 产生：

```text
rd_dram_addr = {bucket, cnt, 1'b0}
rd_wbuffer_addr = wbuffer_start + cnt
rd_prefetch_addr = prefetch_start
```

也就是说，对于 bucket 内第 `cnt` 个 cell：

- HBM 地址来自 `bucket + cnt`
- wbuffer 命中检查地址来自 `wbuffer_start + cnt`
- 所有这些 cell 最终都写回同一段 prefetch 空间

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23` | 单 AXI 端口 HBM 地址位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `PACKED_CELL_NUM` | `16` | 单 bucket 聚合 cell 数 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `dram_read_en` | `input` | `1` | DRAM 出队的使能信号 |
| `dram_dequeue_port` | `input` | `[PORT_WIDTH-1:0]` | DRAM 出队的端口字段 |
| `dram_dequeue_bucket` | `input` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | DRAM 出队的 bucket 地址 |
| `dram_dequeue_prefetch_buffer` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | DRAM 出队的 prefetch 地址 |
| `dram_dequeue_wbuffer` | `input` | `[WBUFFER_ADDR_WIDTH-1:0]` | DRAM 出队的 wbuffer 地址/状态 |
| `dram_dequeue` | `output` | `1` | DRAM 出队的控制或状态信号 |
| `dram_dequeue_port_out` | `output` | `[PORT_WIDTH-1:0]` | DRAM 出队的端口字段 |
| `rd_en` | `output` | `1` | need reset |
| `rd_dram_addr` | `output` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | DRAM 读请求的地址信号 |
| `rd_prefetch_addr` | `output` | `[PREFETCH_ADDR_WIDTH-1:0] = 0` | DRAM 读请求的 prefetch 地址 |
| `rd_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | DRAM 读请求的 wbuffer 地址/状态 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `dram_packet_buffer` 传入，输出给 `dram_control_unit`。

### 核心代码

```systemverilog
assign rd_dram_addr = {dram_dequeue_bucket_reg, cnt, 1'b0};
assign rd_wbuffer_addr = dram_dequeue_wbuffer_reg + cnt;
```

## 7. `dram_control_unit`：DRAM/HBM 控制中心

这是最关键的控制模块。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23` | 单 AXI 端口 HBM 地址位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `BATCH_SIZE` | `1` | 批处理大小 |
| `DRAM_READ_REQ_FIFO_DEPTH` | `512` | DRAM 读请求 FIFO 深度 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1` | 模块配置参数 |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `DRAM_READ_META_WIDTH` | `SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_wbuffer_hit` | `output` | `1` | 调试的 wbuffer 地址/状态 |
| `d_tag_lhs` | `output` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | 调试观测信号 |
| `d_tag_lhs_valid` | `output` | `1` | 调试的有效指示 |
| `d_tag_rhs` | `output` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | 调试观测信号 |
| `d_tag_rhs_valid` | `output` | `1` | 调试的有效指示 |
| `d_sched_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_req_sched_valid` | `output` | `1` | 调试的有效指示 |
| `d_req_checked_valid` | `output` | `1` | 调试的有效指示 |
| `d_req_checked_type` | `output` | `1` | 调试观测信号 |
| `d_next_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_wbuffer_read_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_wbuffer_read_en` | `output` | `1` | 调试的 wbuffer 地址/状态 |
| `d_req_sched_type` | `output` | `1` | 调试观测信号 |
| `d_wr_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | 调试的 wbuffer 地址/状态 |
| `d_alloc_wbuffer` | `output` | `1` | 调试的 wbuffer 地址/状态 |
| `d_wbuffer_hit_cnt` | `output` | `[31:0]` | 调试的 wbuffer 地址/状态 |
| `d_wbuffer_read_queue_len` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 调试的 wbuffer 地址/状态 |
| `d_dram_write_queue_len` | `output` | `[WBUFFER_ADDR_WIDTH+1:0]` | 调试观测信号 |
| `d_dram_read_queue_len` | `output` | `[PREFETCH_ADDR_WIDTH:0]` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `next_wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | wbuffer alloc的 wbuffer 地址/状态 |
| `alloc_wbuffer` | `input` | `1` | wbuffer alloc的 wbuffer 地址/状态 |
| `wdata_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | 写请求的数据通路信号 |
| `wr_en` | `input` | `1` | 写请求的使能信号 |
| `wr_dram_addr` | `input` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | 写请求的地址信号 |
| `wr_wbuffer_addr` | `input` | `[WBUFFER_ADDR_WIDTH-1:0]` | 写请求的 wbuffer 地址/状态 |
| `rd_en` | `input` | `1` | 读请求的握手确认信号 |
| `rd_prefetch_addr` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | 读请求的 prefetch 地址 |
| `rd_dram_addr` | `input` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | 读请求的地址信号 |
| `rd_wbuffer_addr` | `input` | `[WBUFFER_ADDR_WIDTH-1:0]` | 读请求的 wbuffer 地址/状态 |
| `rdata_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | 发端口读返回的数据通路信号 |
| `read_meta_out` | `output` | `[DRAM_READ_META_WIDTH-1:0]` | 发端口读返回的控制或状态信号 |
| `rdata_out_valid` | `output` | `1` | 发端口读返回的有效指示 |
| `rdata_out_rd` | `input` | `1` | 发端口读返回的握手确认信号 |
| `rdata_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | 来自 HBM 的读数据的数据通路信号 |
| `rdata_in_valid` | `input` | `1` | 来自 HBM 的读数据的有效指示 |
| `rdata_in_rd` | `output` | `1` | 来自 HBM 的读数据的握手确认信号 |
| `wdata_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | 发往 HBM 的写数据的数据通路信号 |
| `wdata_valid` | `output` | `1` | 发往 HBM 的写数据的有效指示 |
| `wdata_rd` | `input` | `1` | 发往 HBM 的写数据的握手确认信号 |
| `req_out` | `output` | `[REQ_WIDTH-1:0]` | request to dram的控制或状态信号 |
| `req_valid` | `output` | `1` | request to dram的有效指示 |
| `req_rd` | `input` | `1` | request to dram的握手确认信号 |
| `increase_wbuffer_credit` | `output` | `1` | sram to dram credit send的 wbuffer 地址/状态 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- `wbuffer_i` 只接收 cell 宽度和 wbuffer 地址宽度。
- `read_first_scheduler_i` 接收读写请求宽度、batch 策略和 prefetch 元数据宽度。
- `wbuffer_tag_i`、`check_cache_i`、`dram_cell_arbitrator_i` 接收各自的标签/元数据宽度。

### 核心代码

```systemverilog
assign req_valid = req_checked_valid_reg & (~(req_checked_type_reg ^ wbuffer_hit));

if (req_checked_type_reg == 1'b0 && wbuffer_hit) begin
    wbuffer_read_req_valid <= 1;
end
else if (req_checked_type_reg == 1'b0 && ~wbuffer_hit) begin
    dram_req_valid <= 1;
end
```

### 7.1 内部结构

```mermaid
graph TD
    A[dram_control_unit] --> B[wbuffer_i]
    A --> C[fwft_fifo_dram_write_req_i]
    A --> D[fwft_fifo_dram_read_req_i]
    A --> E[read_first_scheduler_i]
    A --> F[wbuffer_tag_i]
    A --> G[check_cache_i]
    A --> H[fwft_fifo_wbuffer_read_req_i]
    A --> I[dram_read_data_fifo_i]
    A --> J[dram_read_meta_fifo_i]
    A --> K[wbuffer_read_data_fifo_i]
    A --> L[wbuffer_read_meta_fifo_i]
    A --> M[dram_cell_arbitrator_i]
```

### 7.2 它同时维护两条物理路径

#### 写路径

1. `dram_enqueue_i` 把 cell 写入 `wbuffer_i`
2. 同时把 `{wr_dram_addr, wr_wbuffer_addr}` 放入 `fwft_fifo_dram_write_req_i`
3. `read_first_scheduler_i` 在合适时机调度这个写请求
4. 如果 `check_cache` 确认该 `wbuffer_addr` 仍对应这个 `dram_addr`，则允许发出真实 HBM 写请求
5. `wbuffer_i` 读出写数据，经 `hbm_manager` 发往 HBM

#### 读路径

1. `dram_dequeue_i` 把 `{rd_prefetch_addr, rd_dram_addr, rd_wbuffer_addr}` 放入 `fwft_fifo_dram_read_req_i`
2. `read_first_scheduler_i` 优先调度读请求
3. `wbuffer_tag_i + check_cache_i` 判断该 cell 是否还能在 `wbuffer` 命中
4. 命中：
   - 把 `{wbuffer_addr, req_type}` 放入 `fwft_fifo_wbuffer_read_req_i`
   - 从 `wbuffer_i` 直接读出数据
5. 不命中：
   - 向 `hbm_manager` 发真实 HBM 读请求
6. 两种返回都进入 `dram_cell_arbitrator_i`

### 7.3 `wbuffer` 命中的真正含义

这里的 `wbuffer` 不是长期缓存，而是“尚未完全写入 HBM 的暂存区”。

所以一次读请求如果命中，说明：

- 逻辑上数据已经属于 DRAM bucket
- 但物理上它还来得及从 `wbuffer` 直接取出，不必访问 HBM

### 7.4 `req_valid` 的关键逻辑

代码中：

```text
req_valid = req_checked_valid_reg & (~(req_checked_type_reg ^ wbuffer_hit))
```

可分两种情况理解：

- 写请求 `req_type=1`
  - 只有在 `wbuffer_hit=1` 时才允许发出去
  - 表示该 wbuffer 槽位中确实还保存着这条写请求的数据
- 读请求 `req_type=0`
  - 只有在 `wbuffer_hit=0` 时才真正访问 HBM
  - 否则直接从 wbuffer 返回

### 7.5 `read_first_scheduler`

这个调度器的策略非常直接：

- 若当前一个 batch 已经结束，优先选读请求
- 没有读请求时再选写请求
- 一旦开始一个 batch，就保持相同 `req_type` 直到 `cnt == BATCH_SIZE - 1`

因此它实现的是：

- 读优先
- 但支持 batch 粒度的连续事务

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23` | 单 AXI 端口 HBM 地址位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `BATCH_SIZE` | `1` | 批处理大小 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `DRAM_READ_META_WIDTH` | `SRAM_READ_META_WIDTH + DRAM_BUCKET_ADDR_WIDTH` | 模块配置参数 |
| `READ_REQ_WIDTH` | `SRAM_READ_META_WIDTH + HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH` | 模块配置参数 |
| `WRITE_REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + WBUFFER_ADDR_WIDTH` | 模块配置参数 |
| `WBUFFER_SIZE` | `1 << WBUFFER_ADDR_WIDTH` | 模块配置参数 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `read_req_in` | `input` | `[READ_REQ_WIDTH-1:0]` | read req的控制或状态信号 |
| `read_req_valid` | `input` | `1` | read req的有效指示 |
| `read_req_rd` | `output` | `1` | read req的握手确认信号 |
| `write_req_in` | `input` | `[WRITE_REQ_WIDTH-1:0]` | write req的控制或状态信号 |
| `write_req_valid` | `input` | `1` | write req的有效指示 |
| `write_req_rd` | `output` | `1` | write req的握手确认信号 |
| `wbuffer_addr` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | req out的 wbuffer 地址/状态 |
| `dram_addr` | `output` | `[HBM_ADDR_WIDTH_PER_AXI_PORT-1:0]` | req out的地址信号 |
| `read_meta_out` | `output` | `[DRAM_READ_META_WIDTH-1:0]` | req out的控制或状态信号 |
| `req_valid` | `output` | `1` | req out的有效指示 |
| `req_type` | `output` | `1` | req out的控制或状态信号 |
| `req_out_rd` | `input` | `1` | req out的握手确认信号 |
| `running` | `output` | `1` | need reset |

#### 参数传递

- 由 `dram_control_unit` 传入，输出统一的 `wbuffer_addr / dram_addr / req_type / read_meta_out`。

#### 核心代码

```systemverilog
if (last_tx_done) begin
    if (rreq_reg_valid) begin
        sched_req_type = READ;
        req_valid = 1;
    end
    else if (wreq_reg_valid) begin
        sched_req_type = WRITE;
        req_valid = 1;
    end
end
```

## 8. `wbuffer`：HBM 前的暂存池

`wbuffer` 有两部分资源：

- `wbuffer_data_mem_i`
  - 真正的数据存储
- `wbuffer_addr_mem_free_list_i`
  - 空闲地址池

它的角色和 `on_chip_buffer` 很像，但语义不同：

- `on_chip_buffer` 存的是 SRAM cell 地址生命周期
- `wbuffer` 存的是“即将写 HBM 或可被读旁路”的暂存数据

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `DATA_WIDTH` | `4096` | 数据位宽 |
| `ADDR_WIDTH` | `7` | 地址位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_free_slots` | `output` | `[ADDR_WIDTH:0]` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `rd_en` | `input` | `1` | 读端口的握手确认信号 |
| `r_addr` | `input` | `[ADDR_WIDTH-1:0]` | 读端口的地址信号 |
| `r_data` | `output` | `[DATA_WIDTH-1:0]` | 读端口的数据通路信号 |
| `wr_en` | `input` | `1` | 写端口的使能信号 |
| `w_addr` | `input` | `[ADDR_WIDTH-1:0]` | 写端口的地址信号 |
| `w_data` | `input` | `[DATA_WIDTH-1:0]` | 写端口的数据通路信号 |
| `next_free_addr` | `output` | `[ADDR_WIDTH-1:0]` | 分配端口的地址信号 |
| `alloc_en` | `input` | `1` | 分配端口的使能信号 |
| `return_addr` | `input` | `[ADDR_WIDTH-1:0]` | 释放端口的地址信号 |
| `free_en` | `input` | `1` | 释放端口的使能信号 |
| `allocated_wbuffer_cells` | `output` | `[ADDR_WIDTH:0]` | cnt的 wbuffer 地址/状态 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `dram_control_unit` 传入，不再继续分层。

### 核心代码

```systemverilog
assign free_w_en = (state == RST) ? 1'b1 : free_en;
assign free_w_data = (state == RST) ? rst_addr : return_addr;

wbuffer_data_mem wbuffer_data_mem_i (...);
fwft_fifo wbuffer_addr_mem_free_list_i (...);
```

## 9. `wbuffer_tag` 和 `check_cache`

### `wbuffer_tag`

保存：

- 每个 `wbuffer_addr` 当前对应的 `dram_addr`

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `TAG_WIDTH` | `23` | tag 位宽 |
| `ADDR_WIDTH` | `7` | 地址位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `tag_in` | `input` | `[TAG_WIDTH-1:0]` | write tag的控制或状态信号 |
| `wr_tag_addr` | `input` | `[ADDR_WIDTH-1:0]` | write tag的地址信号 |
| `wr_tag_en` | `input` | `1` | write tag的使能信号 |
| `rd_tag_addr` | `input` | `[ADDR_WIDTH-1:0]` | read tag的地址信号 |
| `tag_out` | `output` | `[TAG_WIDTH-1:0]` | read tag的控制或状态信号 |
| `rd_tag_en` | `input` | `1` | read tag的握手确认信号 |

#### 参数传递

- `dram_control_unit` 用它实现 `wbuffer_addr -> dram_addr` 的标签查询。

#### 核心代码

```systemverilog
wbuffer_tag_mem wbuffer_tag_mem_i (
    .addra(rd_tag_addr),
    .addrb(wr_tag_addr),
    .dinb(tag_in),
    .web(wr_tag_en)
);
```

### `check_cache`

比较：

- 左值：`wbuffer_tag` 读出的 tag
- 右值：当前调度出来的目标 `dram_addr`

如果：

- tag 有效
- 请求有效
- 两者相等

则 `cache_hit = 1`。

因此这两者组合起来就是一个非常小的“写缓冲命中检查器”。

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `TAG_WIDTH` | `23` | tag 位宽 |
| `CACHE_ADDR_WIDTH` | `7` | cache 地址位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `tag_lhs_in` | `input` | `[TAG_WIDTH-1:0]` | left hand tag的控制或状态信号 |
| `tag_lhs_valid_in` | `input` | `1` | left hand tag的有效指示 |
| `tag_rhs_in` | `input` | `[TAG_WIDTH-1:0]` | right hand tag的控制或状态信号 |
| `tag_rhs_valid_in` | `input` | `1` | right hand tag的有效指示 |
| `cache_addr_in` | `input` | `[CACHE_ADDR_WIDTH-1:0]` | right hand tag的地址信号 |
| `cache_addr_out` | `output` | `[CACHE_ADDR_WIDTH-1:0]` | check cache status的地址信号 |
| `cache_hit` | `output` | `1` | check cache status的控制或状态信号 |
| `check_rd` | `input` | `1` | check cache status的握手确认信号 |

#### 参数传递

- `dram_control_unit` 把调度器给出的 `dram_addr` 与 `wbuffer_tag` 输出送入本模块。

#### 核心代码

```systemverilog
assign cache_hit = tag_lhs_valid_reg & tag_rhs_valid_reg & (tag_lhs_reg == tag_rhs_reg);
assign cache_addr_out = cache_addr_reg;
```

## 10. `dram_cell_arbitrator`：统一返回路径

它仲裁两路返回：

- port 0：wbuffer 命中返回
- port 1：真实 HBM 返回

实现上使用两个 2 深 skid buffer。  
当两路同时有效时，固定优先选择端口 0，也就是优先消耗 wbuffer 返回数据。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `DATA_WIDTH` | `4096` | 数据位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `DRAM_READ_META_WIDTH` | `DRAM_BUCKET_ADDR_WIDTH + PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `rdata_in_0` | `input` | `[DATA_WIDTH-1:0]` | port 1的数据通路信号 |
| `read_meta_in_0` | `input` | `[DRAM_READ_META_WIDTH-1:0]` | port 1的控制或状态信号 |
| `rdata_valid_in_0` | `input` | `1` | port 1的有效指示 |
| `rdata_rd_in_0` | `output` | `1` | port 1的握手确认信号 |
| `rdata_in_1` | `input` | `[DATA_WIDTH-1:0]` | port 2的数据通路信号 |
| `read_meta_in_1` | `input` | `[DRAM_READ_META_WIDTH-1:0]` | port 2的控制或状态信号 |
| `rdata_valid_in_1` | `input` | `1` | port 2的有效指示 |
| `rdata_rd_in_1` | `output` | `1` | port 2的握手确认信号 |
| `rdata_out` | `output` | `[DATA_WIDTH-1:0]` | port 2的数据通路信号 |
| `read_meta_out` | `output` | `[DRAM_READ_META_WIDTH-1:0]` | port 2的控制或状态信号 |
| `rdata_valid_out` | `output` | `1` | port 2的有效指示 |
| `rdata_rd_out` | `input` | `1` | port 2的握手确认信号 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `dram_control_unit` 传入，不再继续传递。

### 核心代码

```systemverilog
if (rdata_valid_0 && rdata_valid_1) begin
    rdata_rd_0 = rdata_rd_out;
    rdata_rd_1 = 0;
    rdata_out = rdata_0;
end
```

## 11. `hbm_manager`：多通道 HBM 后端

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `TXN_DATA_WIDTH` | `512,` | 单事务数据位宽 |
| `HBM_DATA_WIDTH` | `256` | HBM AXI 数据位宽 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23,` | 单 AXI 端口 HBM 地址位宽 |
| `BURST_SIZE` | `5` | AXI burst size |
| `BURST_LENGTH` | `4` | AXI burst length |
| `AXI_PORT_NUM` | `8,` | 有效 AXI 端口数 |
| `MAX_AXI_PORT_NUM` | `16,` | HBM IP 最大 AXI 端口数 |
| `AXI_PORT_WIDTH` | `4` | AXI 端口编号位宽 |
| `STACK_WIDTH` | `1` | HBM stack 位宽 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_apb_complete` | `output` | `1` | 调试观测信号 |
| `d_dlb_running` | `output` | `1` | 调试观测信号 |
| `HBM_REF_CLK_0` | `input` | `1` | 时钟输入 |
| `APB_0_PCLK` | `input` | `1` | 时钟输入 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `APB_0_PRESET_N` | `input` | `1` | 低有效复位输入 |
| `req_in` | `input` | `[REQ_WIDTH-1:0]` | 逻辑侧 HBM 请求的控制或状态信号 |
| `req_valid_in` | `input` | `1` | 逻辑侧 HBM 请求的有效指示 |
| `req_rdy_in` | `output` | `1` | 逻辑侧 HBM 请求的握手确认信号 |
| `wdata_in` | `input` | `[TXN_DATA_WIDTH-1:0]` | 逻辑侧 HBM 请求的数据通路信号 |
| `wdata_valid_in` | `input` | `1` | 逻辑侧 HBM 请求的有效指示 |
| `wdata_rdy_in` | `output` | `1` | 逻辑侧 HBM 请求的握手确认信号 |
| `rdata_out` | `output` | `[TXN_DATA_WIDTH-1:0]` | 逻辑侧 HBM 请求的数据通路信号 |
| `rdata_valid_out` | `output` | `1` | 逻辑侧 HBM 请求的有效指示 |
| `rdata_rdy_out` | `input` | `1` | 逻辑侧 HBM 请求的握手确认信号 |
| `DRAM_0_STAT_CATTRIP` | `output` | `1` | HBM 温度状态的控制或状态信号 |
| `DRAM_0_STAT_TEMP` | `output` | `[6:0]` | HBM 温度状态的控制或状态信号 |
| `running` | `output` | `1` | need reset |
| `d_axi_araddr` | `output` | `[32:0] [0:MAX_AXI_PORT_NUM-1]` | 调试的地址信号 |
| `d_axi_arready` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | 调试观测信号 |
| `wdata_valid` | `output` | `[0:AXI_PORT_NUM-1]` | 调试的有效指示 |
| `wdata_rdy` | `output` | `[0:AXI_PORT_NUM-1]` | 调试的握手确认信号 |
| `req_valid` | `output` | `[0:AXI_PORT_NUM-1]` | 调试的有效指示 |
| `req_rdy` | `output` | `[0:AXI_PORT_NUM-1]` | 调试的握手确认信号 |
| `axi_awvalid` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | 调试的有效指示 |
| `axi_awready` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | 调试的控制或状态信号 |
| `axi_wvalid` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | 调试的有效指示 |
| `axi_wready` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | 调试的控制或状态信号 |
| `axi_arvalid` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | 调试的有效指示 |
| `axi_arready` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | 调试的控制或状态信号 |

### 参数传递

- `dram_load_balance_i` 继承 cell/txn/hbm 宽度和 AXI 端口数。
- 每个 `wr_engine_i` 继承单端口地址宽度、burst 参数、引擎编号 `ENGINE_ID` 和 `STACK_ID`。

### 核心代码

```systemverilog
dram_load_balance dram_load_balance_i(...);

for (i = 0; i < AXI_PORT_NUM; i++) begin: wr_eng_set
    wr_engine #(
        .ENGINE_ID(i),
        .STACK_ID(0)
    ) wr_engine_i (...);
end
```

### 11.1 结构

```mermaid
graph TD
    A[hbm_manager] --> B[dram_load_balance_i]
    B --> C[wr_eng_set[0].wr_engine_i]
    B --> D[wr_eng_set[1].wr_engine_i]
    B --> E[...]
    C --> F[hbm_i]
    D --> F
    E --> F
```

### 11.2 它做什么

对上层来说，`hbm_manager` 接收的是：

- 一个 4096-bit 的 cell 写数据
- 一个 `{addr, type}` 请求

对下层 HBM IP 来说，它需要的是：

- 多个 AXI 伪通道的独立读写事务
- 每个通道更窄的数据宽度

所以 `hbm_manager` 的作用就是“宽数据到多通道事务”的转换。

## 12. `dram_load_balance`：把一个 cell 拆成多通道事务

在主交换路径参数下：

- `CELL_DATA_WIDTH = 4096`
- `TXN_DATA_WIDTH = 512`
- `AXI_PORT_NUM = 8`

因此一个 4096-bit cell 会被平均拆成 8 份，每份 512 bit，分别送到 8 个 AXI 通道。

同理，读路径会等待 8 个通道都返回，再拼成一个完整 4096-bit cell。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `TXN_DATA_WIDTH` | `512` | 单事务数据位宽 |
| `HBM_DATA_WIDTH` | `256` | HBM AXI 数据位宽 |
| `AXI_PORT_WIDTH` | `4` | AXI 端口编号位宽 |
| `AXI_PORT_NUM` | `8` | 有效 AXI 端口数 |
| `BURST_LENGTH` | `4` | AXI burst length |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23` | 单 AXI 端口 HBM 地址位宽 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `wdata_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | data read from wbuffer的数据通路信号 |
| `wdata_valid_in` | `input` | `1` | data read from wbuffer的有效指示 |
| `wdata_rd_in` | `output` | `1` | data read from wbuffer的握手确认信号 |
| `wdata_out` | `output` | `[TXN_DATA_WIDTH-1:0] [0:AXI_PORT_NUM-1]` | 发往 HBM 的写数据的数据通路信号 |
| `wdata_valid_out` | `output` | `[0:AXI_PORT_NUM-1]` | 发往 HBM 的写数据的有效指示 |
| `wdata_rd_out` | `input` | `[0:AXI_PORT_NUM-1]` | 发往 HBM 的写数据的握手确认信号 |
| `req_in` | `input` | `[REQ_WIDTH-1:0]` | req from scheduler的控制或状态信号 |
| `req_valid_in` | `input` | `1` | req from scheduler的有效指示 |
| `req_rd_in` | `output` | `1` | req from scheduler的握手确认信号 |
| `req_out` | `output` | `[REQ_WIDTH-1:0] [0:AXI_PORT_NUM-1]` | req to dram的控制或状态信号 |
| `burst_length` | `output` | `[BURST_LENGTH-1:0] [0:AXI_PORT_NUM-1]` | req to dram的控制或状态信号 |
| `req_valid_out` | `output` | `[0:AXI_PORT_NUM-1]` | req to dram的有效指示 |
| `req_rd_out` | `input` | `[0:AXI_PORT_NUM-1]` | req to dram的握手确认信号 |
| `rdata_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | 发端口读返回的数据通路信号 |
| `rdata_valid_out` | `output` | `1` | 发端口读返回的有效指示 |
| `rdata_rd_out` | `input` | `1` | 发端口读返回的握手确认信号 |
| `rdata_in` | `input` | `[TXN_DATA_WIDTH-1:0] [0:AXI_PORT_NUM-1]` | 来自 HBM 的读数据的数据通路信号 |
| `rdata_valid_in` | `input` | `[0:AXI_PORT_NUM-1]` | 来自 HBM 的读数据的有效指示 |
| `rdata_rd_in` | `output` | `[0:AXI_PORT_NUM-1]` | 来自 HBM 的读数据的握手确认信号 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- 由 `hbm_manager` 传入，内部与 `wr_engine` 的端口数一一对应。

### 核心代码

```systemverilog
for (i = 0, j = 0; i < AXI_PORT_NUM && j < CELL_DATA_WIDTH; i++, j+=TXN_DATA_WIDTH) begin
    wdata_out[i] = wdata_in_reg[j +: TXN_DATA_WIDTH];
    rdata_out[j +: TXN_DATA_WIDTH] = rdata_in_reg[i];
    req_out[i] = req_in_reg;
    burst_length[i] = burst_len;
end
```

### 输入输出对应

| 输入 | 输出 |
| --- | --- |
| `wdata_in` | `wdata_out[i]` |
| `req_in` | `req_out[i]` |
| `rdata_in[i]` | `rdata_out` |

也就是说，地址级请求是广播到各 AXI 通道的，而数据被按位切片。

## 13. `wr_engine`：单 AXI 通道事务引擎

每个 `wr_engine_i` 内部再分成 3 个叶子：

- `req2axi_i`
- `segmentation_i`
- `integration_i`

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `N` | `2,` | 分段倍率 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23,` | 单 AXI 端口 HBM 地址位宽 |
| `HBM_DATA_WIDTH` | `256,` | HBM AXI 数据位宽 |
| `TXN_DATA_WIDTH` | `512,` | 单事务数据位宽 |
| `BURST_LENGTH` | `4,` | AXI burst length |
| `BURST_SIZE` | `5,` | AXI burst size |
| `STACK_WIDTH` | `1,` | HBM stack 位宽 |
| `AXI_PORT_WIDTH` | `4,` | AXI 端口编号位宽 |
| `AXI_ADDR_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE,` | 模块配置参数 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1,` | 模块配置参数 |
| `ENGINE_ID` | `0,` | AXI 引擎编号 |
| `STACK_ID` | `0,` | HBM stack 编号 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | should be synchonized to ACLK |
| `rst_n` | `input` | `1` | low level effective |
| `req` | `input` | `[REQ_WIDTH-1:0]` | request, bits [27:5] for address, bit 4 for req type (read/write), bit [3:0] for burst length |
| `burst_length` | `input` | `[BURST_LENGTH-1:0]` | signal for upper level的控制或状态信号 |
| `req_valid` | `input` | `1` | whether current request is valid |
| `req_rdy` | `output` | `1` | whether upper level can send next request |
| `wdata` | `input` | `[TXN_DATA_WIDTH-1:0]` | write data, which is packed in a txn |
| `wdata_valid` | `input` | `1` | whether current write data is valid |
| `wdata_rdy` | `output` | `1` | signal for upper level的握手确认信号 |
| `rdata` | `output` | `[TXN_DATA_WIDTH-1:0]` | read data returned from HBM |
| `rdata_valid` | `output` | `1` | whether current read data is valid |
| `rdata_rdy` | `input` | `1` | whether upper level can receive next read data |
| `wresp_valid` | `output` | `1` | write response |
| `wresp_id` | `output` | `[5:0]` | write txn response id |
| `axi_awaddr` | `output` | `[AXI_ADDR_WIDTH-1:0]` | write address channel的地址信号 |
| `axi_awvalid` | `output` | `1` | write address channel的有效指示 |
| `axi_awid` | `output` | `[5:0]` | write address channel的控制或状态信号 |
| `axi_awready` | `input` | `1` | write address channel的控制或状态信号 |
| `axi_awburst` | `output` | `[1:0]` | should be 2b'01 only |
| `axi_awsize` | `output` | `[2:0]` | should be 3b'101 only |
| `axi_awlen` | `output` | `[BURST_LENGTH-1:0]` | write address channel的控制或状态信号 |
| `axi_wdata` | `output` | `[HBM_DATA_WIDTH-1:0]` | write data channel的数据通路信号 |
| `axi_wstrb` | `output` | `[HBM_DATA_WIDTH/8-1:0]` | write data channel的控制或状态信号 |
| `axi_wlast` | `output` | `1` | write data channel的控制或状态信号 |
| `axi_wvalid` | `output` | `1` | write data channel的有效指示 |
| `axi_wready` | `input` | `1` | write data channel的控制或状态信号 |
| `axi_bready` | `output` | `1` | write response channel的控制或状态信号 |
| `axi_bid` | `input` | `[5:0]` | write response channel的控制或状态信号 |
| `axi_bresp` | `input` | `[1:0]` | write response channel的控制或状态信号 |
| `axi_bvalid` | `input` | `1` | write response channel的有效指示 |
| `axi_araddr` | `output` | `[AXI_ADDR_WIDTH-1:0]` | read address channel的地址信号 |
| `axi_arvalid` | `output` | `1` | read address channel的有效指示 |
| `axi_arid` | `output` | `[5:0]` | read address channel的控制或状态信号 |
| `axi_arready` | `input` | `1` | read address channel的控制或状态信号 |
| `axi_arburst` | `output` | `[1:0]` | should be 2b'01 only |
| `axi_arsize` | `output` | `[2:0]` | should be 3'b101 only |
| `axi_arlen` | `output` | `[BURST_LENGTH-1:0]` | read address channel的控制或状态信号 |
| `axi_rready` | `output` | `1` | read data channel的控制或状态信号 |
| `axi_rid` | `input` | `[5:0]` | read data channel的控制或状态信号 |
| `axi_rdata` | `input` | `[HBM_DATA_WIDTH-1:0]` | read data channel的数据通路信号 |
| `axi_rresp` | `input` | `[1:0]` | read data channel的控制或状态信号 |
| `axi_rlast` | `input` | `1` | read data channel的控制或状态信号 |
| `axi_rvalid` | `input` | `1` | read data channel的有效指示 |
| `running` | `output` | `1` | 模块运行完成标志 |

### 参数传递

- 由 `hbm_manager` 传入，并继续分给 `req2axi_i`、`segmentation_i`、`integration_i`。

### 核心代码

```systemverilog
req2axi req2axi_i (...);
segmentation segmentation_i (...);
integration integration_i (...);
```

### 13.1 `req2axi`

把抽象请求：

```text
{addr, req_type}
```

转换为：

- `axi_aw*` 或 `axi_ar*`
- 拼上 `STACK_ID`, `ENGINE_ID`, `BURST_SIZE`

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23,` | 单 AXI 端口 HBM 地址位宽 |
| `BURST_LENGTH` | `4,` | AXI burst length |
| `BURST_SIZE` | `5,` | AXI burst size |
| `STACK_WIDTH` | `1,` | HBM stack 位宽 |
| `AXI_PORT_WIDTH` | `4,` | AXI 端口编号位宽 |
| `ENGINE_ID` | `0,` | AXI 引擎编号 |
| `STACK_ID` | `0,` | HBM stack 编号 |
| `AXI_ADDR_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE,` | 模块配置参数 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1,` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `req_in` | `input` | `[REQ_WIDTH-1:0]` | req in的控制或状态信号 |
| `burst_length` | `input` | `[BURST_LENGTH-1:0]` | req in的控制或状态信号 |
| `valid_in` | `input` | `1` | req in的有效指示 |
| `req_rdy` | `output` | `1` | req in的握手确认信号 |
| `axi_awaddr` | `output` | `[AXI_ADDR_WIDTH-1:0]` | write address channel的地址信号 |
| `axi_awvalid` | `output` | `1` | write address channel的有效指示 |
| `axi_awid` | `output` | `[5:0]` | write address channel的控制或状态信号 |
| `axi_awready` | `input` | `1` | write address channel的控制或状态信号 |
| `axi_awburst` | `output` | `[1:0]` | write address channel的控制或状态信号 |
| `axi_awsize` | `output` | `[2:0]` | write address channel的控制或状态信号 |
| `axi_awlen` | `output` | `[BURST_LENGTH-1:0]` | write address channel的控制或状态信号 |
| `axi_araddr` | `output` | `[AXI_ADDR_WIDTH-1:0]` | read address channel的地址信号 |
| `axi_arvalid` | `output` | `1` | read address channel的有效指示 |
| `axi_arid` | `output` | `[5:0]` | read address channel的控制或状态信号 |
| `axi_arready` | `input` | `1` | read address channel的控制或状态信号 |
| `axi_arburst` | `output` | `[1:0]` | read address channel的控制或状态信号 |
| `axi_arsize` | `output` | `[2:0]` | read address channel的控制或状态信号 |
| `axi_arlen` | `output` | `[BURST_LENGTH-1:0]` | read address channel的控制或状态信号 |
| `running` | `output` | `1` | need reset |

#### 参数传递

- 由 `wr_engine` 传入，直接使用 `ENGINE_ID` 和 `STACK_ID` 形成 AXI 地址高位。

#### 核心代码

```systemverilog
assign axi_awaddr = {stack, engine, addr, {BURST_SIZE{1'b0}}};
assign axi_araddr = {stack, engine, addr, {BURST_SIZE{1'b0}}};
assign axi_awvalid = is_write_req && req_valid;
assign axi_arvalid = is_read_req && req_valid;
```

### 13.2 `segmentation`

把一个上层 `TXN_DATA_WIDTH` 数据拆成 `N` 个 `HBM_DATA_WIDTH` beat。  
例如 512 bit 拆成 2 个 256 bit beat。

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `N` | `4` | 分段倍率 |
| `INPUT_DATA_WIDTH` | `32` | 输入位宽 |
| `OUTPUT_DATA_WIDTH` | `INPUT_DATA_WIDTH / N` | 输出位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |
| `CNT_WIDTH` | `(N == 1) ? 1: $clog2(N)` | 模块配置参数 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_cnt` | `output` | `[CNT_WIDTH-1:0]` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `data_in` | `input` | `[INPUT_DATA_WIDTH-1:0]` | data input的数据通路信号 |
| `valid_in` | `input` | `1` | whether input data is valid |
| `rdy_in` | `output` | `1` | whether upper level can send next data |
| `data_out` | `output` | `[OUTPUT_DATA_WIDTH-1:0]` | data output的数据通路信号 |
| `last_out` | `output` | `1` | whether it is the last ouput data |
| `valid_out` | `output` | `1` | whether ouput data is valid |
| `rdy_out` | `input` | `1` | whether to output next segmentated data |
| `running` | `output` | `1` | need reset |

#### 参数传递

- 由 `wr_engine` 设置 `N = TXN_DATA_WIDTH / HBM_DATA_WIDTH`。

#### 核心代码

```systemverilog
assign data_out = input_data[(start)*OUTPUT_DATA_WIDTH +: OUTPUT_DATA_WIDTH];
assign rdy_in = running && (~data_valid || (data_last && rdy_out));
```

### 13.3 `integration`

把 HBM 返回的多个 beat 重新拼回一个上层事务数据。

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `N` | `4` | 分段倍率 |
| `INPUT_DATA_WIDTH` | `8` | 输入位宽 |
| `OUTPUT_DATA_WIDTH` | `INPUT_DATA_WIDTH * N` | 输出位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |
| `CNT_WIDTH` | `(N == 1) ? 1 : $clog2(N)` | 模块配置参数 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_cnt` | `output` | `[CNT_WIDTH-1:0]` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `data_in` | `input` | `[INPUT_DATA_WIDTH-1:0]` | data input的数据通路信号 |
| `valid_in` | `input` | `1` | data input的有效指示 |
| `last_in` | `input` | `1` | data input的控制或状态信号 |
| `rdy_in` | `output` | `1` | data input的握手确认信号 |
| `data_out` | `output` | `[OUTPUT_DATA_WIDTH-1:0]` | data output的数据通路信号 |
| `valid_out` | `output` | `1` | data output的有效指示 |
| `rdy_out` | `input` | `1` | data output的握手确认信号 |
| `running` | `output` | `1` | need reset |

#### 参数传递

- 由 `wr_engine` 设置 `N = TXN_DATA_WIDTH / HBM_DATA_WIDTH`。

#### 核心代码

```systemverilog
output_data[cnt*INPUT_DATA_WIDTH +: INPUT_DATA_WIDTH] <= #TCQ data_in;
if (last_in == 1) begin
    cnt <= #TCQ 0;
    state <= #TCQ DATA_VALID;
end
```

## 14. 后端路径总表

| 上游 | 下游 | 传递内容 | 含义 |
| --- | --- | --- | --- |
| `sram_data_distribution_i` | `dram_enqueue_i` | cell + port | SRAM -> DRAM 搬移写入源 |
| `dram_enqueue_i` | `dram_bucket_list_i` | `alloc_dram_bucket` | 申请 bucket |
| `dram_enqueue_i` | `dram_control_unit_i` | `wr_en`, `wr_dram_addr`, `wr_wbuffer_addr`, `wdata_in` | HBM 写请求和写数据 |
| `dram_dequeue_i` | `dram_control_unit_i` | `rd_en`, `rd_dram_addr`, `rd_wbuffer_addr`, `rd_prefetch_addr` | HBM 读请求 |
| `dram_control_unit_i` | `hbm_manager_i` | `req_out`, `wdata_out` | 抽象 HBM 请求 |
| `hbm_manager_i` | `dram_control_unit_i` | `rdata_in`, `rdata_in_valid` | HBM 读回 |
| `dram_control_unit_i` | `dram_cell_arbitrator_i` | wbuffer 返回 / HBM 返回 | 统一返回路径 |
| `dram_cell_arbitrator_i` | `prefetch_buffer_enqueue_i` | DRAM 回读 cell + meta | 送往发包链路 |
| `dram_control_unit_i` | `dram_bucket_ref_cnt_i` | `ref_cnt_update*` | 跟踪 bucket 生命周期 |

## 15. 读这部分代码时最关键的结论

- DRAM 路径不是“直接写 HBM、直接读 HBM”，中间一定经过 `wbuffer`。
- `dram_control_unit` 才是 DRAM/HBM 真正的核心；`dram_packet_buffer` 更像是它的系统封装。
- `wbuffer_tag + check_cache` 让读请求可以在 HBM 之外命中暂存数据。
- `hbm_manager` 的负载均衡不是调度策略，而是数据宽度和多通道后端适配。
