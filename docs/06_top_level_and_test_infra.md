# 顶层装配、测试链路和基础设施

本篇覆盖：

- `hb_switch`
- `switch_top_hybrid`
- `hybrid_buffer_interface`
- `hbm_top`
- `switch_traffic_generator`
- `input_port`
- `hbm_traffic_generator`
- `prbs`
- `multiplexer`
- `fwft_fifo`

重点不是算法，而是：

- 板级时钟和复位如何组织
- 主交换路径如何和 SRAM/HBM 管理器装配
- 独立 HBM 压测链路如何构成
- 流量发生器和通用 FIFO 在层级中的位置

## 1. `hb_switch`：面向板卡的主顶层

```mermaid
graph TD
    A[hb_switch] --> B[时钟与复位网络]
    A --> C[switch_traffic_generator_i]
    A --> D[switch_top_hybrid_i]
    A --> E[mux]
    A --> F[VIO / ILA / 原语]
    C --> D
    D --> E
```

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| （无） | - | 模块无显式参数 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk_100mhz_p` | `input` | `1` | 时钟输入 |
| `clk_100mhz_n` | `input` | `1` | 时钟输入 |
| `hbm_cattrip_output` | `output` | `1` | 未分组的控制或状态信号 |

### 参数传递

- `hb_switch` 不向外暴露参数接口，内部直接实例化 `switch_top_hybrid_i` 和 `switch_traffic_generator_i` 的默认参数版本。

### 核心代码

```systemverilog
switch_traffic_generator switch_traffic_generator_i (...);
switch_top_hybrid switch_top_hybrid_i (...);
multiplexer mux (...);
```

### 1.1 `hb_switch` 里真正与主逻辑相关的实例

| 实例名 | 模块 | 作用 |
| --- | --- | --- |
| `switch_traffic_generator_i` | `switch_traffic_generator` | 生成输入包流量 |
| `switch_top_hybrid_i` | `switch_top_hybrid` | 主路由器核心 |
| `mux` | `multiplexer` | 选择调试探针输出 |

其他实例如：

- `IBUFDS`
- `BUFG`
- `MMCME4_ADV`
- `vio_0`
- `ila_congest`

都属于板级时钟/复位/调试基础设施。

### 1.2 时钟与复位

`hb_switch` 里最重要的时钟/复位结论：

- 输入参考时钟：`clk_100mhz_p/n`
- HBM 参考和 APB 时钟：100 MHz
- 系统主时钟：`clk_400mhz_bufg`
- 各子系统最终使用同步释放后的 `sys_rst_top_r2_n`

也就是说：

- `traffic_manager` 运行在 400 MHz 系统时钟
- HBM IP 同时还需要 100 MHz APB/参考时钟

## 2. `switch_top_hybrid`：主交换逻辑与物理内存的桥

```mermaid
graph TD
    A[switch_top_hybrid] --> B[traffic_manager_i]
    A --> C[hybrid_buffer_interfac_i]
    A --> D[sram_manager_i]
    A --> E[hbm_manager_i]
    B --> C
    C --> D
    C --> E
```

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PD_WIDTH` | `32` | 包描述符总宽度 |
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
| `DRAM_VOQ_FIFO_DEPTH` | `1 << 11` | DRAM VOQ 深度 |
| `SRAM_VOQ_FIFO_DEPTH` | `1 << 10` | SRAM VOQ 深度 |
| `PORT_TX_FIFO_DEPTH` | `32` | 端口发送 FIFO 深度 |
| `READ_DATA_FIFO_DEPTH` | `64` | 读返回 FIFO 深度 |
| `PACKED_PD_NUM` | `4` | 批量搬移 PD 数 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `VOQ_DEPTH_WIDTH` | `15` | VOQ 统计位宽 |
| `MAX_DRAM_VOQ_DEPTH` | `1 << 11` | DRAM VOQ 上限 |
| `STOP_EVICT_TH` | `20,` | 停止搬移阈值 |
| `AQM_DROP_TH` | `1 << 13,` | AQM 丢包阈值 |
| `AXI_PORT_NUM` | `8` | 有效 AXI 端口数 |
| `AXI_PORT_WIDTH` | `4` | AXI 端口编号位宽 |
| `MAX_AXI_PORT_NUM` | `16` | HBM IP 最大 AXI 端口数 |
| `STACK_WIDTH` | `1` | HBM stack 位宽 |
| `TXN_DATA_WIDTH` | `512` | 单事务数据位宽 |
| `BURST_SIZE` | `5` | AXI burst size |
| `BURST_LENGTH` | `4` | AXI burst length |
| `HBM_DATA_WIDTH` | `256` | HBM AXI 数据位宽 |
| `PORT_RATE` | `"100G"` | 端口速率配置 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_apb_complete` | `output` | `1` | 调试观测信号 |
| `d_dlb_running` | `output` | `1` | 调试观测信号 |
| `d_tm_running` | `output` | `1` | 调试观测信号 |
| `d_bm_running` | `output` | `1` | 调试观测信号 |
| `d_qm_running` | `output` | `1` | 调试观测信号 |
| `d_s2d_running` | `output` | `1` | 调试观测信号 |
| `d_pb_running` | `output` | `1` | 调试观测信号 |
| `d_cell_prefetch_write_en` | `output` | `1` | 调试的 prefetch 地址 |
| `d_cell_prefetch_write_addr` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | 调试的 prefetch 地址 |
| `d_cell_prefetch_read_en` | `output` | `1` | 调试的 prefetch 地址 |
| `d_cell_prefetch_read_addr` | `output` | `[PREFETCH_ADDR_WIDTH-1:0]` | 调试的 prefetch 地址 |
| `d_cell_rdy_map` | `output` | `1` | 调试的握手确认信号 |
| `d_update_map` | `output` | `1` | 调试观测信号 |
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
| `HBM_REF_CLK_0` | `input` | `1` | 时钟输入 |
| `APB_0_PCLK` | `input` | `1` | 时钟输入 |
| `APB_0_PRESET_N` | `input` | `1` | 低有效复位输入 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `cell_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | 入口包的数据通路信号 |
| `cell_valid_in` | `input` | `1` | 入口包的有效指示 |
| `cell_rd` | `output` | `1` | 入口包的握手确认信号 |
| `port_in` | `input` | `[PORT_WIDTH-1:0]` | 入口包的端口字段 |
| `cell_num_in` | `input` | `[CELL_NUM_WIDTH-1:0]` | 入口包的 cell 数字段 |
| `pkt_valid` | `input` | `1` | 入口包的有效指示 |
| `next_pkt` | `output` | `1` | 入口包的控制或状态信号 |
| `pd_tx` | `output` | `1` | 出口包的控制或状态信号 |
| `port_tx` | `output` | `[PORT_WIDTH-1:0]` | 出口包的端口字段 |
| `cell_tx` | `output` | `1` | 出口包的数据通路信号 |
| `total_pkt` | `output` | `[PD_NUM_WIDTH-1:0]` | 拥塞控制的控制或状态信号 |
| `accepted_pkt` | `output` | `[PD_NUM_WIDTH-1:0]` | 拥塞控制的控制或状态信号 |
| `dropped_pkt` | `output` | `[PD_NUM_WIDTH-1:0] [0:PORT_NUM-1]` | 拥塞控制的丢弃控制/统计 |
| `total_dropped_pkt` | `output` | `[PD_NUM_WIDTH-1:0]` | 拥塞控制的丢弃控制/统计 |
| `free_sram_cells` | `output` | `[SRAM_ADDR_WIDTH:0]` | 拥塞控制的控制或状态信号 |
| `sram_voq_len` | `output` | `[SRAM_ADDR_WIDTH-1:0] [0:PORT_NUM-1]` | 拥塞控制的 VOQ 状态信号 |
| `voq_len` | `output` | `[VOQ_DEPTH_WIDTH-1:0] [0:PORT_NUM-1]` | 拥塞控制的 VOQ 状态信号 |
| `dram_voq_len` | `output` | `[VOQ_DEPTH_WIDTH-1:0] [0:PORT_NUM-1]` | 拥塞控制的 VOQ 状态信号 |
| `voq_state` | `output` | `[0:PORT_NUM-1]` | 拥塞控制的 VOQ 状态信号 |
| `wbuffer_usage` | `output` | `[WBUFFER_ADDR_WIDTH:0]` | 统计的 wbuffer 地址/状态 |
| `DRAM_0_STAT_CATTRIP` | `output` | `1` | dram temp的控制或状态信号 |
| `DRAM_0_STAT_TEMP` | `output` | `[6:0]` | dram temp的控制或状态信号 |
| `running` | `output` | `1` | need reset |
| `start_traffic` | `input` | `1` | for debugging的控制或状态信号 |
| `turn` | `output` | `[31:0]` | for debugging的控制或状态信号 |
| `dram_req_valid_out` | `output` | `1` | req valid in |
| `dram_req_rd_out` | `output` | `1` | req rdy in |
| `dram_write_data_valid_out` | `output` | `1` | wdata valid in |
| `dram_write_data_rd_out` | `output` | `1` | wdata rdy in |
| `wdata_valid` | `output` | `[0:AXI_PORT_NUM-1]` | for debugging的有效指示 |
| `wdata_rdy` | `output` | `[0:AXI_PORT_NUM-1]` | for debugging的握手确认信号 |
| `req_valid` | `output` | `[0:AXI_PORT_NUM-1]` | for debugging的有效指示 |
| `req_rdy` | `output` | `[0:AXI_PORT_NUM-1]` | for debugging的握手确认信号 |
| `axi_awvalid` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | for debugging的有效指示 |
| `axi_awready` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | for debugging的控制或状态信号 |
| `axi_wvalid` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | for debugging的有效指示 |
| `axi_wready` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | for debugging的控制或状态信号 |
| `axi_arvalid` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | for debugging的有效指示 |
| `axi_arready` | `output` | `[0:MAX_AXI_PORT_NUM-1]` | for debugging的控制或状态信号 |

### 参数传递

- 向 `traffic_manager_i` 透传所有业务参数。
- 向 `hybrid_buffer_interface` 只传 `CELL_DATA_WIDTH`、`SRAM_ADDR_WIDTH`、`HBM_ADDR_WIDTH_PER_AXI_PORT`。
- 向 `sram_manager_i` 只传 `SRAM_ADDR_WIDTH`、`CELL_DATA_WIDTH`。
- 向 `hbm_manager_i` 只传 HBM 事务相关参数。
- 本模块局部派生 `REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1`。

### 核心代码

```systemverilog
traffic_manager #(
    .PD_WIDTH(PD_WIDTH),
    .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
    .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
    ...
) traffic_manager_i (...);

hybrid_buffer_interface hybrid_buffer_interfac_i (...);
sram_manager sram_manager_i (...);
hbm_manager hbm_manager_i (...);
```

### 2.1 关键定位

`switch_top_hybrid` 自己基本不写算法。  
它做的是四件事：

1. 实例化 `traffic_manager_i`
2. 把逻辑层请求通过 `hybrid_buffer_interfac_i` 适配到物理存储侧
3. 实例化 `sram_manager_i`
4. 实例化 `hbm_manager_i`

### 2.2 `hybrid_buffer_interfac_i` 的作用

这个实例名在代码里写成：

```text
hybrid_buffer_interfac_i
```

它本质上是一个轻量的寄存器切片和 backpressure 适配器：

- SRAM 写请求打一拍
- SRAM 读请求打一拍
- HBM 请求打一拍
- HBM 写数据打一拍
- HBM 读回数据打一拍

因此它的价值不是功能算法，而是：

- 隔离逻辑层和物理层时序
- 统一处理 `*_valid / *_rd` 握手

### `hybrid_buffer_interface`：逻辑请求到物理存储接口的适配层

职责：对 SRAM 请求、HBM 请求和 HBM 读写数据做一级寄存器切片和握手整形。

#### 参数和接口列表

##### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `SRAM_ADDR_WIDTH` | `12` | SRAM 地址位宽 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23` | 单 AXI 端口 HBM 地址位宽 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

##### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `sram_write_en_in` | `input` | `1` | SRAM 写请求的使能信号 |
| `sram_write_addr_in` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 写请求的地址信号 |
| `sram_write_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | SRAM 写请求的数据通路信号 |
| `sram_write_en_out` | `output` | `1` | SRAM 写请求的使能信号 |
| `sram_write_addr_out` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 写请求的地址信号 |
| `sram_write_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | SRAM 写请求的数据通路信号 |
| `sram_read_en_in` | `input` | `1` | SRAM 读请求的使能信号 |
| `sram_read_addr_in` | `input` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 读请求的地址信号 |
| `sram_read_en_out` | `output` | `1` | SRAM 读请求的使能信号 |
| `sram_read_addr_out` | `output` | `[SRAM_ADDR_WIDTH-1:0]` | SRAM 读请求的地址信号 |
| `sram_read_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | SRAM 读返回的数据通路信号 |
| `sram_read_data_valid_in` | `input` | `1` | SRAM 读返回的有效指示 |
| `sram_read_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | SRAM 读返回的数据通路信号 |
| `sram_read_data_valid_out` | `output` | `1` | SRAM 读返回的有效指示 |
| `dram_req_valid_in` | `input` | `1` | dram req的有效指示 |
| `dram_req_in` | `input` | `[REQ_WIDTH-1:0]` | dram req的控制或状态信号 |
| `dram_req_rd_in` | `output` | `1` | dram req的握手确认信号 |
| `dram_req_valid_out` | `output` | `1` | dram req的有效指示 |
| `dram_req_out` | `output` | `[REQ_WIDTH-1:0]` | dram req的控制或状态信号 |
| `dram_req_rd_out` | `input` | `1` | dram req的握手确认信号 |
| `dram_write_data_valid_in` | `input` | `1` | dram write data的有效指示 |
| `dram_write_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | dram write data的数据通路信号 |
| `dram_write_data_rd_in` | `output` | `1` | dram write data的握手确认信号 |
| `dram_write_data_valid_out` | `output` | `1` | dram write data的有效指示 |
| `dram_write_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | dram write data的数据通路信号 |
| `dram_write_data_rd_out` | `input` | `1` | dram write data的握手确认信号 |
| `dram_read_data_in` | `input` | `[CELL_DATA_WIDTH-1:0]` | DRAM 读返回的数据通路信号 |
| `dram_read_data_valid_in` | `input` | `1` | DRAM 读返回的有效指示 |
| `dram_read_data_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | DRAM 读返回的数据通路信号 |
| `dram_read_data_valid_out` | `output` | `1` | DRAM 读返回的有效指示 |
| `running` | `output` | `1` | 模块运行完成标志 |

#### 参数传递

- 来自 `switch_top_hybrid`，不再向子模块下传；它本身就是逻辑层与物理层之间的边界。

#### 核心代码

```systemverilog
assign dram_req_rd_in = (dram_req_valid_reg) ?  dram_req_rd_out : 1'b1;
assign dram_write_data_rd_in = (dram_write_data_valid_reg) ? dram_write_data_rd_out : 1'b1;

always @(posedge clk) begin
    if (dram_req_rd_in) begin
        if (dram_req_valid_in) begin
            dram_req_valid_reg <= #TCQ 1;
            dram_req_reg <= #TCQ dram_req_in;
        end
        else begin
            dram_req_valid_reg <= #TCQ 0;
        end
    end
end
```

## 3. `switch_traffic_generator`：交换机输入流量源

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `CELL_DATA_WIDTH` | `4096` | cell 数据位宽 |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `PORT_NUM` | `8` | 端口数量 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `PD_CELL_NUM` | `3` | 单包 cell 数 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_pkt_valid` | `output` | `[0:PORT_NUM-1]` | 调试的有效指示 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `start_traffic` | `input` | `1` | start and stop的控制或状态信号 |
| `port_out` | `output` | `[PORT_WIDTH-1:0]` | pkt to switch的端口字段 |
| `cell_num_out` | `output` | `[CELL_NUM_WIDTH-1:0]` | pkt to switch的 cell 数字段 |
| `pkt_valid_out` | `output` | `1` | pkt to switch的有效指示 |
| `next_pkt_out` | `input` | `1` | pkt to switch的控制或状态信号 |
| `cell_out` | `output` | `[CELL_DATA_WIDTH-1:0]` | pkt to switch的数据通路信号 |
| `cell_valid_out` | `output` | `1` | pkt to switch的有效指示 |
| `cell_rd` | `input` | `1` | pkt to switch的握手确认信号 |

### 参数传递

- `hb_switch` 默认实例化；内部再把 `PD_CELL_NUM`、端口号和速率模式传给 8 个 `input_port_i_*`。

### 核心代码

```systemverilog
for (i = 0; i < PORT_NUM; i++) begin: input_port_set
    input_port input_port_i (...);
end

pkt_skid_buffer_i (...);
```

### 3.1 层级

```mermaid
graph TD
    A[switch_traffic_generator] --> B[input_port_i_0]
    A --> C[input_port_i_1]
    A --> D[input_port_i_2]
    A --> E[input_port_i_3]
    A --> F[input_port_i_4]
    A --> G[input_port_i_5]
    A --> H[input_port_i_6]
    A --> I[input_port_i_7]
    A --> J[pkt_fifo_i 0..7]
    A --> K[pkt_skid_buffer_i]
```

### 3.2 角色分工

- `input_port_i_0..7`
  - 每个端口独立生成 `pkt_valid/port_out/cell_num_out`
- `pkt_fifo_i`
  - 每端口一个小 FIFO，缓存生成的包描述
- `pkt_skid_buffer_i`
  - 总出口前的 2 深缓冲

### 3.3 调度方式

`switch_traffic_generator` 自己也做一层 round-robin：

- 找到当前有包的端口 `next_gnt`
- 通过 `next_pkt[j]` 只对被选中的端口取走一个包
- 将该包通过 `pkt_skid_buffer_i` 输出给 `hb_switch`

### 3.4 cell 数据

它生成的数据负载本身并不复杂：

- `cell_out[31:0]` 持续自增

因此这里更像是“结构化流量源”，而不是精确重放真实以太网帧。

## 4. `input_port`：单端口流量模型

单个 `input_port` 负责按端口速率和模式产生活跃包。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PORT_WIDTH` | `3` | 端口编号位宽 |
| `CELL_NUM_WIDTH` | `5` | cell 数位宽 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `PORT_RATE` | `"100G"` | 端口速率配置 |
| `TYPE` | `"STABLE",` | 工作类型 |
| `DEST_PORT` | `0` | 目的端口 |
| `ON` | `1 << 10,` | ON 阶段包数 |
| `OFF` | `1 << 20` | OFF 阶段包数 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_turn` | `output` | `[15:0]` | 调试观测信号 |
| `d_pkt_on` | `output` | `[15:0]` | 调试观测信号 |
| `d_pkt_off` | `output` | `[15:0]` | 调试观测信号 |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `start_traffic` | `input` | `1` | start的控制或状态信号 |
| `pkt_valid` | `output` | `1` | 出口包的有效指示 |
| `port_out` | `output` | `[PORT_WIDTH-1:0]` | 出口包的端口字段 |
| `cell_num_out` | `output` | `[CELL_NUM_WIDTH-1:0]` | 出口包的 cell 数字段 |

### 参数传递

- 由 `switch_traffic_generator` 传入；`PORT_RATE` 决定 `TURN_GAP`，`DEST_PORT` 决定固定目的端口。

### 核心代码

```systemverilog
localparam TDM_GAP = (PORT_RATE == "100G") ? 16 :
                     (PORT_RATE == "200G") ? 8 :
                     (PORT_RATE == "400G") ? 4 :
                     (PORT_RATE == "800G") ? 2 : 0;
localparam TURN_GAP = TDM_GAP * PD_CELL_NUM;
```

### 支持的模式

- `STABLE`
- `ON-OFF`
- `CONGEST`

### 速率实现方式

通过 `PORT_RATE` 决定 `TDM_GAP`：

- `100G`
- `200G`
- `400G`
- `800G`

并用：

```text
TURN_GAP = TDM_GAP * PD_CELL_NUM
```

控制发包间隔。

这意味着流量源生成的“包速率”已经和每包 cell 数绑定。

## 5. `hbm_top`：独立 HBM 验证顶层

`hbm_top` 是完全独立于 `switch_top_hybrid` 的第二条顶层。

```mermaid
graph TD
    A[hbm_top] --> B[时钟/复位网络]
    A --> C[hbm_traffic_generator_0_i..15_i]
    A --> D[hbm_i]
    A --> E[VIO / ILA]
    C --> D
```

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `BUFFER_TYPE` | `"SRAM"` | 测试缓冲模式 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk_100mhz_p` | `input` | `1` | 时钟输入 |
| `clk_100mhz_n` | `input` | `1` | 时钟输入 |
| `hbm_cattrip_output` | `output` | `1` | 未分组的控制或状态信号 |

### 参数传递

- 该参数决定测试顶层使用的流量/缓冲模式；内部多个 `hbm_traffic_generator_i` 使用固定参数组合。

### 核心代码

```systemverilog
hbm_traffic_generator hbm_traffic_generator_0_i (...);
...
hbm_traffic_generator hbm_traffic_generator_15_i (...);
hbm_0 hbm_i (...);
```

### 5.1 它和 `hb_switch` 的区别

| 顶层 | 用途 |
| --- | --- |
| `hb_switch` | 完整 hybrid buffer router |
| `hbm_top` | 单独测试 HBM 通道和事务行为 |

### 5.2 `hbm_top` 的主要结构

- 自己生成 450 MHz 系统时钟
- 为 16 个 AXI 通道分别产生复位
- 实例化 `hbm_traffic_generator_0_i` 到 `hbm_traffic_generator_15_i`
- 直接把这些生成器接到 `hbm_0`

换句话说，`hbm_top` 没有 `traffic_manager`、没有队列、没有 SRAM，只验证 HBM 路径。

## 6. `hbm_traffic_generator`：单通道 HBM 测试源

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `ACCESS_TYPE` | `"LINEAR"` | 访问模式 |
| `MODE` | `"READ"` | 读写模式 |
| `BATCH_SIZE` | `16,` | 批处理大小 |
| `STRIDE` | `0,` | 访问步长 |
| `TXN_DATA_WIDTH` | `512` | 单事务数据位宽 |
| `HBM_DATA_WIDTH` | `256` | HBM AXI 数据位宽 |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | `23` | 单 AXI 端口 HBM 地址位宽 |
| `BURST_LENGTH` | `4` | AXI burst length |
| `AXI_PORT_WIDTH` | `4` | AXI 端口编号位宽 |
| `BURST_SIZE` | `5` | AXI burst size |
| `STACK_WIDTH` | `1` | HBM stack 位宽 |
| `PRBS_WIDTH` | `23` | PRBS 位宽 |
| `POLY_TAP0` | `18` | PRBS tap0 |
| `POLY_TAP1` | `23` | PRBS tap1 |
| `ID` | `0` | 测试源编号 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1` | 模块配置参数 |
| `AXI_ADDR_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE` | 模块配置参数 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `start_traffic` | `input` | `1` | start traffic的控制或状态信号 |
| `stop_traffic` | `input` | `1` | start traffic的控制或状态信号 |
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
| `prbs_seed` | `input` | `[PRBS_WIDTH-1:0]` | PRBS的控制或状态信号 |
| `running` | `output` | `1` | 模块运行完成标志 |
| `d_w_cnt` | `output` | `[63:0]` | 调试观测信号 |
| `d_aw_cnt` | `output` | `[63:0]` | 调试观测信号 |

### 参数传递

- 内部 `wr_engine_i` 继承事务宽度、burst 参数和引擎编号。
- 当 `ACCESS_TYPE == "RANDOM"` 时实例化 `prbs_i` 并传递多项式参数。

### 核心代码

```systemverilog
assign req = {addr, req_type};
assign wdata = {TXN_DATA_WIDTH{1'b1}};

if (ACCESS_TYPE == "RANDOM") begin
    prbs prbs_i (...);
end
```

### 层级

```mermaid
graph TD
    A[hbm_traffic_generator] --> B[prbs_i]
    A --> C[wr_engine_i]
```

### 它做什么

根据参数决定：

- `ACCESS_TYPE = LINEAR / RANDOM`
- `MODE = READ / WRITE / WR`
- `BATCH_SIZE`
- `STRIDE`

然后：

1. 产生抽象请求 `{addr, req_type}`
2. 如有写请求，则提供固定模式 `wdata`
3. 把请求和数据送给 `wr_engine_i`

如果 `ACCESS_TYPE == RANDOM`，则实例化 `prbs_i` 生成伪随机地址。

## 7. `prbs`：随机地址源

`prbs` 很小，但它定义了 `hbm_traffic_generator` 的随机访问模式。

它的作用只有两个：

- 用给定 `prbs_seed` 初始化
- 每次 `prbs_en` 时推进一次伪随机序列

生成的结果通常被截断和对齐后用作随机事务地址。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `PRBS_WIDTH` | `23` | PRBS 位宽 |
| `POLY_TAP0` | `18` | PRBS tap0 |
| `POLY_TAP1` | `23` | PRBS tap1 |
| `SEED` | `23'h7FFFFF` | 默认种子 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `prbs_seed` | `input` | `[PRBS_WIDTH-1:0]` | seed and output的控制或状态信号 |
| `prbs_load_seed` | `input` | `1` | seed and output的控制或状态信号 |
| `prbs_en` | `input` | `1` | seed and output的使能信号 |
| `prbs_out` | `output` | `[PRBS_WIDTH-1:0]` | seed and output的控制或状态信号 |

### 参数传递

- 由 `hbm_traffic_generator` 传入 tap 和宽度。

### 核心代码

```systemverilog
assign fb = prbs_reg[POLY_TAP0-1] ^ prbs_reg[POLY_TAP1-1];
prbs_reg <= {prbs_reg[PRBS_WIDTH-2:0], fb};
```

## 8. `multiplexer`：调试探针选择器

`multiplexer` 不是数据通路的一部分。  
它把 64 组 32-bit probe 打包成一个大向量，再根据 `index` 输出其中一项。

在 `hb_switch` 里，它主要用来观察：

- 流量状态
- 队列深度
- drop 统计
- `voq_state`
- `wbuffer_usage`
- HBM/DRAM 相关调试信号

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| （无） | - | 模块无显式参数 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `probe0` | `input` | `[31:0]` | start_traffic |
| `probe1` | `input` | `[31:0]` | port_in |
| `probe2` | `input` | `[31:0]` | pkt_valid |
| `probe3` | `input` | `[31:0]` | pd_tx |
| `probe4` | `input` | `[31:0]` | port_tx |
| `probe5` | `input` | `[31:0]` | cell_tx |
| `probe6` | `input` | `[31:0]` | total_pkt |
| `probe7` | `input` | `[31:0]` | accepted_pkt |
| `probe8` | `input` | `[31:0]` | total_dropped_pkt |
| `probe9` | `input` | `[31:0]` | free_sram_cells |
| `probe10` | `input` | `[31:0]` | sram_voq_len_0 |
| `probe11` | `input` | `[31:0]` | sram_voq_len_1 |
| `probe12` | `input` | `[31:0]` | sram_voq_len_2 |
| `probe13` | `input` | `[31:0]` | sram_voq_len_3 |
| `probe14` | `input` | `[31:0]` | sram_voq_len_4 |
| `probe15` | `input` | `[31:0]` | sram_voq_len_5 |
| `probe16` | `input` | `[31:0]` | sram_voq_len_6 |
| `probe17` | `input` | `[31:0]` | sram_voq_len_7 |
| `probe18` | `input` | `[31:0]` | dram_voq_len_0 |
| `probe19` | `input` | `[31:0]` | dram_voq_len_1 |
| `probe20` | `input` | `[31:0]` | dram_voq_len_2 |
| `probe21` | `input` | `[31:0]` | dram_voq_len_3 |
| `probe22` | `input` | `[31:0]` | dram_voq_len_4 |
| `probe23` | `input` | `[31:0]` | dram_voq_len_5 |
| `probe24` | `input` | `[31:0]` | dram_voq_len_6 |
| `probe25` | `input` | `[31:0]` | dram_voq_len_7 |
| `probe26` | `input` | `[31:0]` | voq_len_0 |
| `probe27` | `input` | `[31:0]` | voq_len_1 |
| `probe28` | `input` | `[31:0]` | voq_len_2 |
| `probe29` | `input` | `[31:0]` | voq_len_3 |
| `probe30` | `input` | `[31:0]` | voq_len_4 |
| `probe31` | `input` | `[31:0]` | voq_len_5 |
| `probe32` | `input` | `[31:0]` | voq_len_6 |
| `probe33` | `input` | `[31:0]` | voq_len_7 |
| `probe34` | `input` | `[31:0]` | dropped_pkt_0 |
| `probe35` | `input` | `[31:0]` | dropped_pkt_1 |
| `probe36` | `input` | `[31:0]` | dropped_pkt_2 |
| `probe37` | `input` | `[31:0]` | dropped_pkt_3 |
| `probe38` | `input` | `[31:0]` | dropped_pkt_4 |
| `probe39` | `input` | `[31:0]` | dropped_pkt_5 |
| `probe40` | `input` | `[31:0]` | dropped_pkt_6 |
| `probe41` | `input` | `[31:0]` | dropped_pkt_7 |
| `probe42` | `input` | `[31:0]` | voq_state_0 |
| `probe43` | `input` | `[31:0]` | voq_state_1 |
| `probe44` | `input` | `[31:0]` | voq_state_2 |
| `probe45` | `input` | `[31:0]` | voq_state_3 |
| `probe46` | `input` | `[31:0]` | voq_state_4 |
| `probe47` | `input` | `[31:0]` | voq_state_5 |
| `probe48` | `input` | `[31:0]` | voq_state_6 |
| `probe49` | `input` | `[31:0]` | voq_state_7 |
| `probe50` | `input` | `[31:0]` | wbuffer_usage |
| `probe51` | `input` | `[31:0]` | d_dram_write_en |
| `probe52` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe53` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe54` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe55` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe56` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe57` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe58` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe59` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe60` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe61` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe62` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `probe63` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `index` | `input` | `[31:0]` | 未分组的控制或状态信号 |
| `out` | `output` | `[31:0]` | 未分组的控制或状态信号 |

### 参数传递

- `hb_switch` 直接把统计寄存器和调试信号接入 64 路探针。

### 核心代码

```systemverilog
assign probe_all = {
    probe63, probe62, ..., probe1, probe0
};
out <= probe_all_reg[index * 32 +: 32];
```

## 9. `fwft_fifo`：项目里最常见的基础组件

几乎每个子系统都依赖 `fwft_fifo`。  
它的重要性在于：本项目大量 handshake 都建立在它的“首字前递”行为上。

### 参数和接口列表

#### 参数表

| 参数 | 默认值 | 描述 |
| --- | --- | --- |
| `DATA_WIDTH` | `8` | 数据位宽 |
| `DEPTH` | `8` | 模块配置参数 |
| `TYPE` | `"block"` | 工作类型 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `clk` | `input` | `1` | 时钟输入 |
| `rst_n` | `input` | `1` | 低有效复位输入 |
| `rdata` | `output` | `[DATA_WIDTH-1:0]` | 读端口的数据通路信号 |
| `rdata_valid` | `output` | `1` | 读端口的有效指示 |
| `rdata_rd` | `input` | `1` | 读端口的握手确认信号 |
| `wdata` | `input` | `[DATA_WIDTH-1:0]` | 写端口的数据通路信号 |
| `wdata_valid` | `input` | `1` | 写端口的有效指示 |
| `wdata_rd` | `output` | `1` | 写端口的握手确认信号 |
| `current_depth` | `output` | `[$clog2(DEPTH):0]` | 统计的控制或状态信号 |

### 参数传递

- 所有需要缓冲或 skid buffer 的模块都会实例化它，`TYPE="distributed"` 常用于 2 深 skid buffer，默认 `TYPE="block"` 常用于深 FIFO。

### 核心代码

```systemverilog
assign wdata_rd = (cnt != DEPTH);
assign rdata = rdata_reg;
assign rdata_valid = rdata_valid_reg;

if ((cnt == 1) && (~rdata_valid)) begin
    rdata_valid_reg <= #TCQ 1;
    rdata_reg <= #TCQ ram[rd_ptr];
end
```

### 9.1 两种实现

| `TYPE` | 特点 |
| --- | --- |
| `block` | 使用 BRAM 风格数组，适合深 FIFO |
| `distributed` | 使用寄存器数组，适合浅 FIFO / skid buffer |

### 9.2 它在项目中的典型用法

| 用法 | 例子 |
| --- | --- |
| 深队列 | `sram_voq_i`, `dram_voq_i`, `port_tx_queue_i` |
| 2 深 skid buffer | `sram_voq_skid_buffer_i`, `port_tx_pd_skid_buffer_i`, `req_skid_buffer_i` |
| 读写请求排队 | `fwft_fifo_dram_write_req_i`, `fwft_fifo_dram_read_req_i` |
| 返回数据对齐 | `sram_read_data_fifo_i`, `dram_read_meta_fifo_i` |
| 地址池 | `on_chip_buffer_free_list_i`, `prefetch_addr_mem_free_list_i`, `wbuffer_addr_mem_free_list_i` |

因为它是 FWFT，所以下游很多地方直接用：

- `rdata_valid`
- `rdata_rd`

而不是额外插入一级 ready/valid 转换。

## 10. 顶层与测试基础设施的总表

| 实例/模块 | 所在父层 | 作用 |
| --- | --- | --- |
| `switch_traffic_generator_i` | `hb_switch` | 主交换机输入流量源 |
| `switch_top_hybrid_i` | `hb_switch` | 主逻辑核心 |
| `hybrid_buffer_interfac_i` | `switch_top_hybrid` | 逻辑层与 SRAM/HBM 物理层适配 |
| `sram_manager_i` | `switch_top_hybrid` | 实际 SRAM 存储接口 |
| `hbm_manager_i` | `switch_top_hybrid` | 实际 HBM 后端接口 |
| `hbm_traffic_generator_0_i..15_i` | `hbm_top` | 独立 HBM 压测源 |
| `mux` | `hb_switch` | 调试探针选择 |
| `fwft_fifo` | 各子系统 | 通用队列和 skid buffer 原语 |

## 11. 读这部分代码时最关键的结论

- `hb_switch` 和 `hbm_top` 是两条不同目的的顶层：一个跑完整路由器，一个只测 HBM。
- `switch_top_hybrid` 是“逻辑控制”和“物理存储后端”的分界点。
- `hybrid_buffer_interface` 的价值在于时序和握手隔离。
- `fwft_fifo` 是整个工程的基本拼装单元，很多模块的行为都依赖其 FWFT 语义。
