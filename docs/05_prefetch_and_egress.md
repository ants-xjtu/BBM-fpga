# Prefetch 与发包子系统

本篇覆盖：

- `prefetch_buffer_manager`
- `port_tx_dequeue`
- `port_tx_queue_manager`
- `prefetch_buffer_enqueue`
- `prefetch_buffer`
- `sram_cell_arbitrator`
- `port_tx_scheduler`

这一层的核心问题是：

- 如何把一个“待发包的 PD”展开为一系列读请求
- 如何提前分配 prefetch 空间
- 如何把 SRAM/HBM 返回数据回填进 prefetch
- 如何按端口速率和 TDM 把 cell 发出去

## 1. 层级关系

```mermaid
graph TD
    A[prefetch_buffer_manager_i] --> B[port_tx_dequeue_i]
    A --> C[prefetch_buffer_enqueue_i]
    A --> D[port_tx_queue_manager_i]
    A --> E[port_tx_scheduler_i]
    A --> F[prefetch_buffer_i]
    B --> D
    C --> F
    D --> E
    E --> F
```

## 2. 子模块角色表

| 模块 | 输入 | 输出 | 作用 |
| --- | --- | --- | --- |
| `port_tx_dequeue_i` | `pd_to_tx` | SRAM/HBM 读请求、`Port TX PD` | 把待发 PD 展开 |
| `prefetch_buffer_enqueue_i` | SRAM/HBM 读回数据 | `read_data_out/read_meta_out` | 把两路返回统一回填 prefetch |
| `port_tx_queue_manager_i` | `Port TX PD` | 每端口待发 PD 队列 | 发包 PD 排队 |
| `port_tx_scheduler_i` | 每端口 PD、prefetch 空间 | `pd_tx/cell_tx/port_tx` | 按端口 TDM 发包 |
| `prefetch_buffer_i` | 分配/回收/读写请求 | cell 数据 | 发包前的暂存池 |

### `prefetch_buffer_manager`：发包侧子系统的外层封装

职责：把 `pd_to_tx` 展开为 SRAM/HBM 读请求，把回读 cell 汇入 prefetch，再按端口 TDM 发出。

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `PORT_TX_FIFO_DEPTH` | `32` | 端口发送 FIFO 深度 |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `READ_DATA_FIFO_DEPTH` | `64` | 读返回 FIFO 深度 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `PORT_RATE` | `"100G"` | 端口速率配置 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_cell_write_en` | `output` | `1` | 调试的使能信号 |
| `d_cell_write_addr` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | 调试的地址信号 |
| `d_cell_read_en` | `output` | `1` | 调试的使能信号 |
| `d_cell_read_addr` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | 调试的地址信号 |
| `d_cell_next_read_addr` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | 调试的地址信号 |
| `d_cell_rdy_map` | `output` | `1` | 调试的握手确认信号 |
| `d_update_map` | `output` | `1` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `pd_in` | `input` | `[PD_WIDTH-1:0]` | PD 输入的控制或状态信号 |
| `pd_valid_in` | `input` | `1` | PD 输入的有效指示 |
| `pd_rd` | `output` | `1` | PD 输入的握手确认信号 |
| `pd_tx` | `output` | `1` | PD 输出的控制或状态信号 |
| `port_tx` | `output` | `[PORT_WIDTH-1:0]` | PD 输出的端口字段 |
| `cell_tx` | `output` | `1` | PD 输出的数据通路信号 |
| `sram_read_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | cell 输入的数据通路信号 |
| `sram_read_meta_in` | `input` | `[SRAM_READ_META_WIDTH-1:0]` | cell 输入的控制或状态信号 |
| `sram_read_to_tx_in` | `input` | `1` | cell 输入的控制或状态信号 |
| `sram_read_to_tx_rd_in` | `output` | `1` | cell 输入的握手确认信号 |
| `dram_read_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | cell 输入的数据通路信号 |
| `dram_read_meta_in` | `input` | `[SRAM_READ_META_WIDTH-1:0]` | cell 输入的控制或状态信号 |
| `dram_read_to_tx_in` | `input` | `1` | cell 输入的控制或状态信号 |
| `dram_read_to_tx_rd_in` | `output` | `1` | cell 输入的握手确认信号 |
| `sram_read_to_tx` | `output` | `1` | sram read的控制或状态信号 |
| `sram_dequeue_tx_port` | `output` | `[PORT_WIDTH-1:0]` | sram read的端口字段 |
| `sram_dequeue_tx_start_buffer` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | sram read的控制或状态信号 |
| `sram_dequeue_tx_prefetch_buffer` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | sram read的 prefetch 地址 |
| `sram_read_to_tx_first` | `output` | `1` | sram read的首拍标志 |
| `sram_dequeue_tx` | `output` | `1` | sram read的控制或状态信号 |
| `dram_read_en` | `output` | `1` | dram read的使能信号 |
| `dram_dequeue_bucket` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | dram read的 bucket 地址 |
| `dram_dequeue_port` | `output` | `[PORT_WIDTH-1:0]` | dram read的端口字段 |
| `dram_dequeue_prefetch_buffer` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | dram read的 prefetch 地址 |
| `dram_dequeue_wbuffer` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | dram read的 wbuffer 地址/状态 |
| `increase_cell_tx_fifo_credit` | `output` | `1` | credit的 credit/容量信号 |
| `increase_egress_buffer_credit` | `output` | `[0:PORT_NUM-1]` | credit的 credit/容量信号 |
| `prefetch_pd_num` | `output` | `[$clog2(PORT_TX_FIFO_DEPTH):0] [0:PORT_NUM-1]` | 统计的 prefetch 地址 |
| `running` | `output` | `1` | need reset |

#### 参数传递

- `port_tx_dequeue_i` 继承 PD 解析所需的地址宽度与 `PD_CELL_NUM`。
- `prefetch_buffer_enqueue_i` 继承数据宽度、prefetch 宽度和读返回 FIFO 深度。
- `prefetch_buffer_i` 只关心 `CELL_DATA_WIDTH` 与 `PREFETCH_ADDR_WIDTH`。
- `port_tx_scheduler_i` 继承 `PORT_RATE`、端口数和 prefetch 地址宽度。

#### 核心代码

```systemverilog
always @(*) begin
    for (i = 0; i < PORT_NUM; i++) begin
        if (i == port_tx) begin
            increase_egress_buffer_credit[i] <= cell_tx;
        end
        else begin
            increase_egress_buffer_credit[i] <= 0;
        end
    end
end

port_tx_dequeue port_tx_dequeue_i (...);
prefetch_buffer_enqueue prefetch_buffer_enqueue_i (...);
port_tx_queue_manager port_tx_queue_manager_i (...);
port_tx_scheduler port_tx_scheduler_i (...);
prefetch_buffer prefetch_buffer_i (...);
```

## 3. `port_tx_dequeue`：把待发 PD 展开成读请求

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `DRAM_BUCKET_ADDR_WIDTH` | `14` | bucket 地址位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `WBUFFER_ADDR_WIDTH` | `7` | wbuffer 地址位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `pd_in` | `input` | `[PD_WIDTH-1:0]` | PD 输入的控制或状态信号 |
| `pd_valid_in` | `input` | `1` | PD 输入的有效指示 |
| `pd_rd` | `output` | `1` | whether to read next PD |
| `pd_out` | `output` | `[PD_WIDTH-1:0]` | PD 输出的控制或状态信号 |
| `pd_valid_out` | `output` | `1` | PD 输出的有效指示 |
| `pd_port` | `output` | `[PORT_WIDTH-1:0]` | PD 输出的端口字段 |
| `sram_read_to_tx` | `output` | `1` | sram read的控制或状态信号 |
| `sram_dequeue_tx_port` | `output` | `[PORT_WIDTH-1:0]` | sram read的端口字段 |
| `sram_dequeue_tx_start_buffer` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | sram read的控制或状态信号 |
| `sram_dequeue_tx_prefetch_buffer` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | sram read的 prefetch 地址 |
| `sram_read_to_tx_first` | `output` | `1` | sram read的首拍标志 |
| `sram_dequeue_tx` | `output` | `1` | sram read的控制或状态信号 |
| `dram_read_en` | `output` | `1` | dram read的使能信号 |
| `dram_dequeue_bucket` | `output` | `[DRAM_BUCKET_ADDR_WIDTH-1:0]` | dram read的 bucket 地址 |
| `dram_dequeue_port` | `output` | `[PORT_WIDTH-1:0]` | dram read的端口字段 |
| `dram_dequeue_prefetch_buffer` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | dram read的 prefetch 地址 |
| `dram_dequeue_wbuffer` | `output` | `[WBUFFER_ADDR_WIDTH-1:0]` | dram read的 wbuffer 地址/状态 |
| `next_prefetch_addr` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | next cell write addr of prefetch buffer |
| `alloc_prefetch` | `output` | `1` | whether allocate one cell room |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `prefetch_buffer_manager` 传入；解析出 `location` 字段后分别驱动 SRAM 或 DRAM 读路径。

### 核心代码

```systemverilog
assign {location, port, cell_num} = pd_reg[CELL_NUM_WIDTH + PORT_WIDTH:0];
assign pd_out = {start_prefetch_buffer_reg, port, cell_num_out};
assign cell_num_out = (location == SRAM)? cell_num : PD_CELL_NUM;
```

### 3.1 输入 PD 的两种来源

来自 `port_tx_credit_scheduler` 的 `pd_in` 可能是：

- SRAM PD
- DRAM PD

它通过 `location` 字段区分：

- `SRAM = 0`
- `DRAM = 1`

### 3.2 SRAM PD 的展开方式

当 `location == SRAM` 时：

- 对每个 cell 发一次 `sram_read_to_tx`
- 第一拍拉高 `sram_read_to_tx_first`
- 最后一拍拉高 `sram_dequeue_tx`
- 同时每拍都向 `prefetch_buffer_i` 申请一个 cell 空间

最后输出一个 `Port TX PD = {start_prefetch_addr, port, cell_num}`。

### 3.3 DRAM PD 的展开方式

当 `location == DRAM` 时：

- 对 bucket 内的每个 cell 发一次 `dram_read_en`
- 每拍向 `prefetch_buffer_i` 申请一个 cell 空间
- 但输出给端口调度器的不是一个“大 bucket PD”，而是每 `PD_CELL_NUM` 个 cell 切成一个小 `Port TX PD`

这点非常关键：

- DRAM VOQ 中的一个 PD 代表一个 `PACKED_CELL_NUM` 的 bucket batch
- 端口发包侧真正调度的单位是 `PD_CELL_NUM`

所以 `port_tx_dequeue` 同时维护：

- `cell_cnt`
- `packed_cell_cnt`

用来把一个大 DRAM PD 切成多个待发的端口 PD。

## 4. `prefetch_buffer`：发包前的暂存池

`prefetch_buffer` 的资源结构和 `on_chip_buffer` 非常相似：

- `prefetch_cell_mem_i`
  - 存实际 cell 数据
- `prefetch_addr_mem_free_list_i`
  - 空闲地址池
- `prefetch_addr_mem_allocate_list_i`
  - 已分配地址链表

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `DATA_WIDTH` | `4096` | 数据位宽 |
| `ADDR_WIDTH` | `9` | 地址位宽 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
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
| `next_allocated_addr` | `output` | `[ADDR_WIDTH-1:0]` | 释放端口的地址信号 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `prefetch_buffer_manager` 用 `CELL_DATA_WIDTH` 和 `PREFETCH_ADDR_WIDTH` 映射为 `DATA_WIDTH`、`ADDR_WIDTH`。

### 核心代码

```systemverilog
prefetch_cell_mem prefetch_cell_mem_i (...);
fwft_fifo prefetch_addr_mem_free_list_i (...);
prefetch_addr_mem prefetch_addr_mem_allocate_list_i (...);
```

### 为什么需要 allocate list

因为端口发包不是简单地按地址递增读取，而是要知道：

- 当前 PD 的第一个 prefetch cell 在哪
- 读完一个 cell 后，下一个 prefetch cell 是哪个地址

因此 `prefetch_buffer` 既要能分配空闲地址，也要能沿已分配的链向前推进。

## 5. `prefetch_buffer_enqueue`：回填 prefetch 的汇合点

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `READ_DATA_FIFO_DEPTH` | `64` | 读返回 FIFO 深度 |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `sram_read_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | cell from sram的数据通路信号 |
| `sram_read_meta_in` | `input` | `[SRAM_READ_META_WIDTH-1:0]` | cell from sram的控制或状态信号 |
| `sram_read_to_tx_in` | `input` | `1` | cell from sram的控制或状态信号 |
| `sram_read_to_tx_rd_in` | `output` | `1` | cell from sram的握手确认信号 |
| `dram_read_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | cell from dram的数据通路信号 |
| `dram_read_meta_in` | `input` | `[SRAM_READ_META_WIDTH-1:0]` | cell from dram的控制或状态信号 |
| `dram_read_to_tx_in` | `input` | `1` | cell from dram的控制或状态信号 |
| `dram_read_to_tx_rd_in` | `output` | `1` | cell from dram的握手确认信号 |
| `read_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | cell 输出的数据通路信号 |
| `read_meta_out` | `output` | `[SRAM_READ_META_WIDTH-1:0]` | cell 输出的控制或状态信号 |
| `read_to_tx_out` | `output` | `1` | cell 输出的控制或状态信号 |
| `read_to_tx_rd_out` | `input` | `1` | cell 输出的握手确认信号 |
| `increase_cell_tx_fifo_credit` | `output` | `1` | credit的 credit/容量信号 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `prefetch_buffer_manager` 传入；内部将参数传给 4 个 `fwft_fifo` 和 `sram_cell_arbitrator`。

### 核心代码

```systemverilog
assign sram_read_to_tx_rd_in = sram_read_data_rd_in & sram_read_meta_rd_in;
assign dram_read_to_tx_rd_in = dram_read_data_rd_in & dram_read_meta_rd_in;
increase_cell_tx_fifo_credit <= #TCQ sram_read_data_rd;
```

### 5.1 输入来源

两路输入：

- SRAM 回读
  - `sram_read_data_in`
  - `sram_read_meta_in`
  - `sram_read_to_tx_in`
- DRAM 回读
  - `dram_read_data_in`
  - `dram_read_meta_in`
  - `dram_read_to_tx_in`

### 5.2 内部结构

它先用 4 个 FIFO 把两路数据和 meta 对齐：

- `sram_read_data_fifo_i`
- `sram_read_meta_fifo_i`
- `dram_read_data_fifo_i`
- `dram_read_meta_fifo_i`

然后交给 `sram_cell_arbitrator_i` 做最终仲裁。

### 5.3 `increase_cell_tx_fifo_credit`

这个 credit 回加信号只在：

- SRAM 路径的读回数据真正被 `prefetch_buffer_enqueue` 接收时

拉高。  
它回给的是 `sram_dequeue_scheduler`，表示“面向端口的读回 FIFO 又腾出了空间”。

## 6. `sram_cell_arbitrator`：SRAM 回读和 DRAM 回读谁先写 prefetch

名字虽然叫 `sram_cell_arbitrator`，但它实际仲裁的是：

- port 0：SRAM 回读
- port 1：DRAM 回读

实现方式：

- 两路各自先入一个 2 深 skid buffer
- 如果两路同时有效，固定优先选择端口 0

也就是：

- SRAM 回读优先于 DRAM 回读写入 prefetch

这和整体系统“片上优先”的倾向一致。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `DATA_WIDTH` | `4096` | 数据位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `rdata_in_0` | `input` | `[DATA_WIDTH-1:0]` | port 1的数据通路信号 |
| `read_meta_in_0` | `input` | `[SRAM_READ_META_WIDTH-1:0]` | port 1的控制或状态信号 |
| `rdata_valid_in_0` | `input` | `1` | port 1的有效指示 |
| `rdata_rd_in_0` | `output` | `1` | port 1的握手确认信号 |
| `rdata_in_1` | `input` | `[DATA_WIDTH-1:0]` | port 2的数据通路信号 |
| `read_meta_in_1` | `input` | `[SRAM_READ_META_WIDTH-1:0]` | port 2的控制或状态信号 |
| `rdata_valid_in_1` | `input` | `1` | port 2的有效指示 |
| `rdata_rd_in_1` | `output` | `1` | port 2的握手确认信号 |
| `rdata_out` | `output` | `[DATA_WIDTH-1:0]` | port 2的数据通路信号 |
| `read_meta_out` | `output` | `[SRAM_READ_META_WIDTH-1:0]` | port 2的控制或状态信号 |
| `rdata_valid_out` | `output` | `1` | port 2的有效指示 |
| `rdata_rd_out` | `input` | `1` | port 2的握手确认信号 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `prefetch_buffer_enqueue` 传入，只实例化两个 2 深 skid buffer。

### 核心代码

```systemverilog
if (rdata_valid_0 && rdata_valid_1) begin
    rdata_rd_0 = rdata_rd_out;
    rdata_rd_1 = 0;
    rdata_out = rdata_0;
end
```

## 7. `port_tx_queue_manager`：按端口拆分待发 PD

`port_tx_queue_manager` 把 `port_tx_dequeue` 产生的 `Port TX PD` 按 `pd_port_in` 分发到 8 个端口队列。

每个端口有两级：

- `port_tx_queue_set[i].port_tx_queue_i`
- `port_tx_pd_skid_buffer_set[i].port_tx_pd_skid_buffer_i`

输出给 `port_tx_scheduler_i` 的是每端口队列头部的 PD。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `PORT_NUM` | `8` | 端口数量 |
| `PORT_TX_FIFO_DEPTH` | `32` | 端口发送 FIFO 深度 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `pd_in` | `input` | `[PD_WIDTH-1:0]` | PD 输入的控制或状态信号 |
| `pd_valid_in` | `input` | `1` | PD 输入的有效指示 |
| `pd_port_in` | `input` | `[PORT_WIDTH-1:0]` | PD 输入的端口字段 |
| `pd_out` | `output` | `[PD_WIDTH-1:0] [0:PORT_NUM-1]` | PD 输出的控制或状态信号 |
| `pd_valid_out` | `output` | `[0:PORT_NUM-1]` | PD 输出的有效指示 |
| `pd_rd_out` | `input` | `[0:PORT_NUM-1]` | PD 输出的握手确认信号 |
| `prefetch_pd_num` | `output` | `[$clog2(PORT_TX_FIFO_DEPTH):0] [0:PORT_NUM-1]` | 统计的 prefetch 地址 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 来自 `prefetch_buffer_manager`；内部再传给深 FIFO 与 2 深 skid buffer。

### 核心代码

```systemverilog
if (pd_valid_in) begin
    if (j == pd_port_in) begin
        pd_in_reg[j] <= #TCQ pd_in;
        pd_valid_in_reg[j] <= #TCQ 1;
    end
end
```

## 8. `port_tx_scheduler`：按端口 TDM 逐 cell 发包

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `PORT_NUM` | `8` | 端口数量 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `PREFETCH_ADDR_WIDTH` | `9` | prefetch 地址位宽 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `PORT_RATE` | `"100G"` | 端口速率配置 |
| `PREFETCH_BUFFER_SIZE` | `1 << PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_port_tx_r1` | `output` | `[PORT_WIDTH-1:0]` | 调试的端口字段 |
| `d_port_tx_r2` | `output` | `[PORT_WIDTH-1:0]` | 调试的端口字段 |
| `d_port_tx_r3` | `output` | `[PORT_WIDTH-1:0]` | 调试的端口字段 |
| `d_port_tx_r4` | `output` | `[PORT_WIDTH-1:0]` | 调试的端口字段 |
| `d_tdm_turn` | `output` | `[PORT_WIDTH-1:0]` | 调试观测信号 |
| `d_cell_cnt` | `output` | `[CELL_NUM_WIDTH-1:0] [0:PORT_NUM-1]` | 调试观测信号 |
| `d_cell_num` | `output` | `[CELL_NUM_WIDTH-1:0] [0:PORT_NUM-1]` | 调试的 cell 数字段 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `pd_in` | `input` | `[PD_WIDTH-1:0] [0:PORT_NUM-1]` | PD 输入的控制或状态信号 |
| `pd_valid_in` | `input` | `[0:PORT_NUM-1]` | PD 输入的有效指示 |
| `pd_rd_in` | `output` | `[0:PORT_NUM-1]` | PD 输入的握手确认信号 |
| `port_tx_in` | `input` | `1` | cell 输入的端口字段 |
| `next_prefetch_addr` | `input` | `[PREFETCH_ADDR_WIDTH-1:0]` | cell 输入的 prefetch 地址 |
| `cell_tx_en` | `output` | `1` | cell read的使能信号 |
| `cell_read_prefetch_addr` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | cell read的 prefetch 地址 |
| `pd_tx` | `output` | `1` | PD 输出的控制或状态信号 |
| `cell_tx` | `output` | `1` | PD 输出的数据通路信号 |
| `port_tx` | `output` | `[PORT_WIDTH-1:0]` | PD 输出的端口字段 |
| `running` | `output` | `1` | need reset |

### 参数传递

- 由 `prefetch_buffer_manager` 传入；`PORT_RATE` 在此真正决定 TDM 间隔。

### 核心代码

```systemverilog
localparam TDM_GAP = (PORT_RATE == "100G") ? 15 :
                     (PORT_RATE == "200G") ? 7 :
                     (PORT_RATE == "400G") ? 3 : 0;

assign cell_read_prefetch_addr = next_prefetch_addr_reg[port_tx_r1];
assign cell_tx_en = (port_tx_r1 >= PORT_NUM) ? 1'b0 : pd_valid_in_reg[port_tx_r1];
```

### 8.1 调度粒度

这个模块的输入不是一条总队列，而是 8 个端口各自的队列头部 PD。  
它做的是端口级 TDM。

### 8.2 `PORT_RATE` 如何体现

`TDM_GAP` 由 `PORT_RATE` 决定：

- `100G -> 15`
- `200G -> 7`
- `400G -> 3`
- `800G -> 0`

这意味着端口速率越高，轮到同一端口再次发 cell 的间隔越小。

### 8.3 调度流程

1. `tdm_turn` 周期性转动
2. `port_tx_r1..r4` 把端口选择延迟多拍，对齐 prefetch 读时序
3. 当某端口当前有 PD 在队首时：
   - 通过 `cell_read_prefetch_addr` 从 `prefetch_buffer_i` 取出一个 cell
   - 拉高 `cell_tx`
4. 如果该 cell 是这个端口当前 PD 的最后一个 cell，则：
   - 拉高 `pd_tx`
   - 对该端口的 `pd_rd_in` 置位，取下一个 PD

### 8.4 它维护的两个关键状态

- `cell_cnt[port]`
  - 当前这个端口 PD 已经发了多少个 cell
- `next_prefetch_addr_reg[port]`
  - 下一次应从 prefetch buffer 的哪个地址继续读

## 9. Prefetch / 发包路径总表

| 上游 | 下游 | 传递内容 | 含义 |
| --- | --- | --- | --- |
| `port_tx_credit_scheduler_i` | `port_tx_dequeue_i` | `pd_to_tx` | 待发 PD |
| `port_tx_dequeue_i` | `sram_packet_buffer_i` | `sram_read_to_tx*` | 从 SRAM 读取待发 cell |
| `port_tx_dequeue_i` | `dram_packet_buffer_i` | `dram_read_en*` | 从 DRAM/HBM 读取待发 cell |
| `port_tx_dequeue_i` | `prefetch_buffer_i` | `alloc_prefetch` | 为回填数据提前申请空间 |
| `prefetch_buffer_enqueue_i` | `prefetch_buffer_i` | `cell_write_en`, `cell_write_addr` | 将回读数据写入 prefetch |
| `port_tx_dequeue_i` | `port_tx_queue_manager_i` | `Port TX PD` | 表示某段 prefetch 空间已可被发包逻辑消费 |
| `port_tx_queue_manager_i` | `port_tx_scheduler_i` | 每端口队列头部 PD | 端口级调度输入 |
| `port_tx_scheduler_i` | `prefetch_buffer_i` | `cell_tx_en`, `cell_read_prefetch_addr` | 逐 cell 读取 prefetch |

## 10. 读这部分代码时最关键的结论

- `port_tx_dequeue` 是 PD 语义转换器：它把 SRAM/DRAM PD 变成真正的读请求和端口发包 PD。
- `prefetch_buffer_enqueue` 是所有回读路径在发包前的唯一汇合点。
- `port_tx_scheduler` 真正控制发包节奏，`port_tx_queue_manager` 只是端口级排队。
- DRAM 大 PD 会在 `port_tx_dequeue` 中被切成多个小的发包 PD，这一步决定了端口侧看到的调度粒度。
