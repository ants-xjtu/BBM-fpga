# 模块层级总图

这一篇只做一件事：把真实实例树和父子关系讲清楚。

阅读原则：

- 先看父模块实例化了谁。
- 再看这些实例之间是如何通过请求、PD、cell 和 credit 互联的。
- 叶子模块的详细实现放在后续子系统文档，这里先建立地图。

本篇额外补一张“公共参数词典”和“参数传递总图”，方便从顶层往下追宽度和深度配置；模块级参数和接口则分别散布到对应子系统文档中。

## 0. 全局参数词典与参数传递

### 0.1 公共参数词典

| 参数 | 含义 | 主要出现层级 |
| --- | --- | --- |
| `PD_WIDTH` | 包描述符总宽度，承载 SRAM PD / DRAM PD / Port TX PD | `switch_top_hybrid`、`traffic_manager`、`queue_manager`、`prefetch_buffer_manager` |
| `CELL_DATA_WIDTH` | 一个 cell 的数据宽度，本项目固定为 4096bit | 几乎所有数据面模块 |
| `SRAM_ADDR_WIDTH` | 片上 SRAM cell 地址宽度 | `sram_packet_buffer`、`sram_manager`、`queue_manager`、`traffic_manager` |
| `CELL_NUM_WIDTH` | 一个包或一个 batch 中 cell 数计数字段宽度 | 所有 PD 解析/生成模块 |
| `PORT_NUM` | 端口数，当前设计为 8 | 所有 VOQ、调度、发包模块 |
| `PORT_WIDTH` | 端口编号位宽，当前为 3bit | 所有带端口字段的模块 |
| `PD_NUM_WIDTH` | 包级统计计数位宽 | `congestion_manager`、`buffer_manager`、`traffic_manager` |
| `DRAM_BUCKET_ADDR_WIDTH` | HBM bucket 地址宽度 | `dram_packet_buffer`、`queue_manager`、`traffic_manager` |
| `WBUFFER_ADDR_WIDTH` | `wbuffer` 槽位地址宽度 | `dram_control_unit`、`dram_packet_buffer`、`hbm_manager` |
| `HBM_ADDR_WIDTH_PER_AXI_PORT` | 单个 AXI pseudo-channel 的 HBM 地址宽度 | `dram_control_unit`、`hbm_manager`、`wr_engine`、`req2axi` |
| `PREFETCH_ADDR_WIDTH` | prefetch buffer 地址宽度 | `prefetch_buffer_manager`、`sram_packet_buffer`、`traffic_manager` |
| `SRAM_READ_REQ_FIFO_DEPTH` | SRAM 读请求 FIFO 深度 | `sram_dequeue`、`sram_packet_buffer` |
| `DRAM_READ_REQ_FIFO_DEPTH` | DRAM 读请求 FIFO 深度 | `dram_control_unit`、`dram_packet_buffer` |
| `DRAM_VOQ_FIFO_DEPTH` | 每端口 DRAM VOQ 深度 | `dram_queue_manager`、`queue_manager` |
| `SRAM_VOQ_FIFO_DEPTH` | 每端口 SRAM VOQ 深度 | `sram_queue_manager`、`queue_manager` |
| `PORT_TX_FIFO_DEPTH` | 每端口 prefetch PD 队列深度 | `port_tx_queue_manager`、`prefetch_buffer_manager` |
| `READ_DATA_FIFO_DEPTH` | SRAM/DRAM 读回对齐 FIFO 深度 | `sram_dequeue_scheduler`、`prefetch_buffer_enqueue` |
| `PACKED_PD_NUM` | 一次 SRAM->DRAM 搬移 batch 中包含多少个 PD | `traffic_manager`、`queue_manager`、`buffer_manager` |
| `PD_CELL_NUM` | 一个普通包默认按多少个 cell 处理 | 入口流量、端口发包、egress credit |
| `PACKED_CELL_NUM` | 一个 DRAM bucket 中聚合多少个 cell | `traffic_manager` 派生，给 `dram_enqueue` / `sram_dequeue_scheduler` / `port_tx_credit_scheduler` |
| `VOQ_DEPTH_WIDTH` | VOQ 深度统计位宽 | `congestion_manager`、`traffic_manager` |
| `MAX_DRAM_VOQ_DEPTH` | DRAM VOQ 深度上界 | `queue_manager`、`sram_to_dram_credit_scheduler` |
| `STOP_EVICT_TH` | 停止搬移阈值，单位是包 | `congestion_manager`、`buffer_manager` |
| `AQM_DROP_TH` | AQM 丢弃阈值，单位是包 | `congestion_manager`、`buffer_manager` |
| `AXI_PORT_NUM` | 活跃的 HBM AXI 通道数量 | `switch_top_hybrid`、`hbm_manager`、`dram_load_balance` |
| `MAX_AXI_PORT_NUM` | HBM IP 暴露的最大 AXI 通道数 | `switch_top_hybrid`、`hbm_manager` |
| `AXI_PORT_WIDTH` | AXI port 编号位宽 | `hbm_manager`、`wr_engine`、`req2axi` |
| `STACK_WIDTH` | HBM stack 编号位宽 | `hbm_manager`、`wr_engine`、`req2axi` |
| `TXN_DATA_WIDTH` | 单个上层事务的宽度，当前为 512bit | `hbm_manager`、`wr_engine`、`dram_load_balance` |
| `BURST_SIZE` | AXI burst size，对应 32B | `hbm_manager`、`wr_engine`、`req2axi` |
| `BURST_LENGTH` | AXI burst len | `hbm_manager`、`wr_engine`、`req2axi`、`hbm_traffic_generator` |
| `HBM_DATA_WIDTH` | HBM AXI 数据位宽，当前为 256bit | `hbm_manager`、`wr_engine`、`dram_load_balance` |
| `PORT_RATE` | 端口速率，决定 `input_port` 和 `port_tx_scheduler` 的 TDM gap | `switch_top_hybrid`、`traffic_manager`、`prefetch_buffer_manager` |
| `TCQ` | 寄存器赋值延迟常量 | 大多数模块 |

### 0.2 常用派生参数

| 派生参数 | 定义 | 主要用途 |
| --- | --- | --- |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1` | 逻辑侧 HBM 请求 `{addr, req_type}` |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | SRAM 读回只需要带 prefetch 地址 |
| `DRAM_READ_META_WIDTH` | `DRAM_BUCKET_ADDR_WIDTH + PREFETCH_ADDR_WIDTH` | DRAM 读回需要同时带 bucket 和 prefetch 地址 |
| `PACKED_CELL_NUM` | `PACKED_PD_NUM * PD_CELL_NUM` | 一个 DRAM batch 的总 cell 数 |
| `N` | `TXN_DATA_WIDTH / HBM_DATA_WIDTH` | `wr_engine` 中 segmentation/integration 的分段数 |

### 0.3 参数传递总图

```mermaid
graph TD
    A[switch_top_hybrid 参数集合] --> B[traffic_manager_i]
    A --> C[hybrid_buffer_interfac_i]
    A --> D[sram_manager_i]
    A --> E[hbm_manager_i]
    B --> F[buffer_manager_i]
    B --> G[queue_manager_i]
    B --> H[sram_to_dram_dequeue_i]
    B --> I[prefetch_buffer_manager_i]
    F --> J[sram_packet_buffer_i]
    F --> K[dram_packet_buffer_i]
    F --> L[congestion_manager_i]
    G --> M[sram_queue_manager_i]
    G --> N[dram_queue_manager_i]
    G --> O[sram_to_dram_credit_scheduler_i]
    G --> P[port_tx_credit_scheduler_i]
    I --> Q[port_tx_dequeue_i]
    I --> R[prefetch_buffer_enqueue_i]
    I --> S[port_tx_queue_manager_i]
    I --> T[port_tx_scheduler_i]
    I --> U[prefetch_buffer_i]
    K --> V[dram_control_unit_i]
    E --> W[dram_load_balance_i]
    E --> X[wr_engine_i]
    X --> Y[req2axi_i]
    X --> Z[segmentation_i]
    X --> AA[integration_i]
```

### 0.4 读参数传递时要抓住的三件事

- `switch_top_hybrid` 是系统参数源头，大部分宽度和深度都在这里第一次集中出现。
- `traffic_manager` 会先把 `PACKED_CELL_NUM = PACKED_PD_NUM * PD_CELL_NUM` 这类跨子系统都要用的派生参数算出来，再下传给 `buffer_manager` 和 `queue_manager`。
- HBM 后端参数从 `switch_top_hybrid -> hbm_manager -> wr_engine -> req2axi/segmentation/integration` 逐层收窄；SRAM/prefetch 参数则从 `traffic_manager` 往 `sram_packet_buffer` 与 `prefetch_buffer_manager` 两支扩散。

## 1. 顶层实例树

```text
hb_switch
├── switch_traffic_generator_i : switch_traffic_generator
│   ├── input_port_i_0..7 : input_port
│   ├── pkt_fifo_i[0..7] : fwft_fifo
│   └── pkt_skid_buffer_i : fwft_fifo
├── switch_top_hybrid_i : switch_top_hybrid
│   ├── traffic_manager_i : traffic_manager
│   │   ├── buffer_manager_i : buffer_manager
│   │   │   ├── sram_packet_buffer_i : sram_packet_buffer
│   │   │   │   ├── sram_enqueue_i : sram_enqueue
│   │   │   │   ├── sram_dequeue_i : sram_dequeue
│   │   │   │   │   ├── sram_read_to_tx_fifo_i : fwft_fifo
│   │   │   │   │   ├── sram_read_to_dram_fifo_i : fwft_fifo
│   │   │   │   │   └── sram_dequeue_scheduler_i : sram_dequeue_scheduler
│   │   │   │   ├── sram_data_distribution_i : sram_data_distribution
│   │   │   │   └── on_chip_buffer_i : on_chip_buffer
│   │   │   ├── dram_packet_buffer_i : dram_packet_buffer
│   │   │   │   ├── dram_enqueue_i : dram_enqueue
│   │   │   │   ├── dram_dequeue_i : dram_dequeue
│   │   │   │   ├── dram_bucket_list_i : dram_bucket_list
│   │   │   │   ├── dram_bucket_ref_cnt_i : dram_bucket_ref_cnt
│   │   │   │   └── dram_control_unit_i : dram_control_unit
│   │   │   │       ├── wbuffer_i : wbuffer
│   │   │   │       ├── read_first_scheduler_i : read_first_scheduler
│   │   │   │       ├── wbuffer_tag_i : wbuffer_tag
│   │   │   │       ├── check_cache_i : check_cache
│   │   │   │       ├── dram_cell_arbitrator_i : dram_cell_arbitrator
│   │   │   │       └── 多个 fwft_fifo
│   │   │   └── congestion_manager_i : congestion_manager
│   │   ├── queue_manager_i : queue_manager
│   │   │   ├── sram_queue_manager_i : sram_queue_manager
│   │   │   ├── dram_queue_manager_i : dram_queue_manager
│   │   │   ├── sram_to_dram_credit_scheduler_i : sram_to_dram_credit_scheduler
│   │   │   └── port_tx_credit_scheduler_i : port_tx_credit_scheduler
│   │   ├── sram_to_dram_dequeue_i : sram_to_dram_dequeue
│   │   └── prefetch_buffer_manager_i : prefetch_buffer_manager
│   │       ├── port_tx_dequeue_i : port_tx_dequeue
│   │       ├── prefetch_buffer_enqueue_i : prefetch_buffer_enqueue
│   │       │   ├── 4 个 read fifo
│   │       │   └── sram_cell_arbitrator_i : sram_cell_arbitrator
│   │       ├── port_tx_queue_manager_i : port_tx_queue_manager
│   │       ├── port_tx_scheduler_i : port_tx_scheduler
│   │       └── prefetch_buffer_i : prefetch_buffer
│   ├── hybrid_buffer_interfac_i : hybrid_buffer_interface
│   ├── sram_manager_i : sram_manager
│   └── hbm_manager_i : hbm_manager
│       ├── dram_load_balance_i : dram_load_balance
│       ├── wr_eng_set[i].wr_engine_i : wr_engine, i=0..AXI_PORT_NUM-1
│       │   ├── req2axi_i : req2axi
│       │   ├── segmentation_i : segmentation
│       │   └── integration_i : integration
│       └── hbm_i : hbm_0
├── mux : multiplexer
└── 调试/时钟/复位相关原语和 IP
```

## 2. `hb_switch` 板级总装

```mermaid
graph TD
    A[hb_switch] --> B[switch_traffic_generator_i<br/>switch_traffic_generator]
    A --> C[switch_top_hybrid_i<br/>switch_top_hybrid]
    A --> D[mux<br/>multiplexer]
    A --> E[时钟/复位/调试 IP]
    B --> C
    C --> D
```

### `hb_switch` 的职责边界

| 实例名 | 模块 | 作用 | 主要互联 |
| --- | --- | --- | --- |
| `switch_traffic_generator_i` | `switch_traffic_generator` | 生成交换机输入流量 | 输出 `cell_in/port_in/cell_num_in/pkt_valid` 给 `switch_top_hybrid_i` |
| `switch_top_hybrid_i` | `switch_top_hybrid` | 真正的 hybrid buffer router 顶层 | 连接 traffic manager、SRAM、HBM |
| `mux` | `multiplexer` | 选择调试探针输出 | 汇总统计与内部调试信号 |
| `vio_0` / `ila_*` / `MMCME4_ADV` 等 | 外部 IP | 时钟、复位、在线调试 | 不参与主数据通路 |

`hb_switch` 不实现缓存算法。它做的是：

- 生成或接入包流量。
- 搭建系统时钟、HBM 参考时钟和同步复位。
- 把流量源、核心路由器和调试链路拼接起来。

## 3. `switch_top_hybrid`：逻辑核心与物理内存之间的装配层

```mermaid
graph TD
    A[switch_top_hybrid] --> B[traffic_manager_i<br/>traffic_manager]
    A --> C[hybrid_buffer_interfac_i<br/>hybrid_buffer_interface]
    A --> D[sram_manager_i<br/>sram_manager]
    A --> E[hbm_manager_i<br/>hbm_manager]
    B --> C
    C --> D
    C --> E
    E --> F[hbm_0]
```

### 关键边界

| 上游实例 | 下游实例 | 传递内容 | 含义 |
| --- | --- | --- | --- |
| `traffic_manager_i` | `hybrid_buffer_interfac_i` | `sram_write_*`, `sram_read_*`, `dram_req_*`, `dram_write_data_*` | 逻辑层生成的 SRAM/HBM 访问请求 |
| `hybrid_buffer_interfac_i` | `sram_manager_i` | SRAM 读写请求 | 适配为实际片上存储访问 |
| `hybrid_buffer_interfac_i` | `hbm_manager_i` | `req_in`, `wdata_in`, `rdata_out` | 适配为 HBM 请求/写数据/读数据 |
| `sram_manager_i` | `traffic_manager_i` | `sram_read_data_*` | SRAM 读回 cell |
| `hbm_manager_i` | `traffic_manager_i` | `rdata_out`, `rdata_valid_out` | HBM 读回 cell |

`switch_top_hybrid` 是逻辑层和物理存储层之间的分界线。

## 4. `traffic_manager`：路由器逻辑中心

```mermaid
graph TD
    A[traffic_manager] --> B[buffer_manager_i<br/>buffer_manager]
    A --> C[queue_manager_i<br/>queue_manager]
    A --> D[sram_to_dram_dequeue_i<br/>sram_to_dram_dequeue]
    A --> E[prefetch_buffer_manager_i<br/>prefetch_buffer_manager]
    C --> D
    C --> E
    D --> B
    E --> B
    B --> E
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
| `PACKED_PD_NUM` | `2` | 批量搬移 PD 数 |
| `PD_CELL_NUM` | `4` | 单包 cell 数 |
| `VOQ_DEPTH_WIDTH` | `15` | VOQ 统计位宽 |
| `MAX_DRAM_VOQ_DEPTH` | `1 << 11` | DRAM VOQ 上限 |
| `STOP_EVICT_TH` | `20,` | 停止搬移阈值 |
| `AQM_DROP_TH` | `1 << 13,` | AQM 丢包阈值 |
| `PORT_RATE` | `"100G"` | 端口速率配置 |
| `REQ_WIDTH` | `HBM_ADDR_WIDTH_PER_AXI_PORT + 1` | 模块配置参数 |
| `SRAM_READ_META_WIDTH` | `PREFETCH_ADDR_WIDTH` | 模块配置参数 |
| `TCQ` | `1` | 寄存器延迟常量 |

#### 接口信号表

| 接口名称 | 方向 | 宽度 | 描述 |
| --- | --- | --- | --- |
| `d_decrease_egress_buffer_credit` | `output` | `[0:PORT_NUM-1]` | 调试的 credit/容量信号 |
| `d_egress_buffer_balance` | `output` | `[PREFETCH_ADDR_WIDTH:0] [0:PORT_NUM-1]` | 调试的 credit/容量信号 |
| `d_drop_th` | `output` | `[SRAM_ADDR_WIDTH:0]` | 调试观测信号 |
| `d_evict_th` | `output` | `[SRAM_ADDR_WIDTH:0]` | 调试观测信号 |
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
| `d_dram_enqueue` | `output` | `1` | 调试观测信号 |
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
| `pd_tx` | `output` | `1` | 出口包的控制或状态信号 |
| `port_tx` | `output` | `[PORT_WIDTH-1:0]` | 出口包的端口字段 |
| `cell_tx` | `output` | `1` | 出口包的数据通路信号 |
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
| `running` | `output` | `1` | need reset |
| `start_traffic` | `input` | `1` | 运行状态的控制或状态信号 |
| `turn` | `output` | `[31:0]` | 运行状态的控制或状态信号 |

### 参数传递

- `buffer_manager_i` 消费绝大多数数据面参数。
- `queue_manager_i` 主要消费 PD 宽度、VOQ 深度、调度阈值。
- `sram_to_dram_dequeue_i` 只消费 SRAM PD 的字段宽度。
- `prefetch_buffer_manager_i` 主要消费 prefetch、端口调度和 DRAM 回读相关参数。

### 核心代码

```systemverilog
always @(posedge clk) begin
    running <= #TCQ buffer_manager_running &
        queue_manager_running &
        sram_to_dram_dequeue_running &
        prefetch_buffer_manager_running;
end

buffer_manager buffer_manager_i (...);
queue_manager queue_manager_i (...);
sram_to_dram_dequeue sram_to_dram_dequeue_i (...);
prefetch_buffer_manager prefetch_buffer_manager_i (...);
```

### 四个子块的分工

| 实例名 | 模块 | 作用 | 典型输入 | 典型输出 |
| --- | --- | --- | --- | --- |
| `buffer_manager_i` | `buffer_manager` | 管理 SRAM/HBM 缓存实体、内存申请释放、入队/读写 | 新包、SRAM/DRAM 读请求 | `sram_enqueue`, `dram_enqueue`, SRAM/HBM 请求、读回数据 |
| `queue_manager_i` | `queue_manager` | 管理 SRAM/DRAM 两级 VOQ 和调度 | `sram_enqueue`, `dram_enqueue`, `voq_state` | `pd_to_dram`, `pd_to_tx` |
| `sram_to_dram_dequeue_i` | `sram_to_dram_dequeue` | 把待搬移 PD 展开成逐 cell 的 SRAM 读请求 | `pd_to_dram` | `sram_read_to_dram*` |
| `prefetch_buffer_manager_i` | `prefetch_buffer_manager` | 把待发送 PD 展开为读请求、回填 prefetch、调度发包 | `pd_to_tx`, SRAM/HBM 读回数据 | `pd_tx`, `port_tx`, `cell_tx` |

## 5. `buffer_manager`：缓存实体树

```mermaid
graph TD
    A[buffer_manager] --> B[sram_packet_buffer_i<br/>sram_packet_buffer]
    A --> C[dram_packet_buffer_i<br/>dram_packet_buffer]
    A --> D[congestion_manager_i<br/>congestion_manager]
    D --> B
    B --> C
    B --> D
    C --> D
```

### 互联重点

- `congestion_manager_i` 不直接存数据，但决定：
  - 新包是否准入 SRAM
  - 哪个 VOQ 进入 `CONGEST`
  - SRAM / DRAM / 总 VOQ 的统计量
- `sram_packet_buffer_i` 管理片上 cell 的写入、读取、地址链和读出分流。
- `dram_packet_buffer_i` 负责 bucket 聚合、wbuffer 缓冲和 HBM 后端请求。

## 6. `queue_manager`：队列与调度树

```mermaid
graph TD
    A[queue_manager] --> B[sram_queue_manager_i<br/>sram_queue_manager]
    A --> C[dram_queue_manager_i<br/>dram_queue_manager]
    A --> D[sram_to_dram_credit_scheduler_i<br/>sram_to_dram_credit_scheduler]
    A --> E[port_tx_credit_scheduler_i<br/>port_tx_credit_scheduler]
    B --> D
    B --> E
    C --> E
```

这里的关键不是“有没有队列”，而是“同一个端口上 SRAM PD 和 DRAM PD 如何被不同调度器消费”：

- `sram_queue_manager_i` 只产出 SRAM PD。
- `dram_queue_manager_i` 只产出 DRAM PD。
- `sram_to_dram_credit_scheduler_i` 只从 SRAM VOQ 取数据，且只在端口处于拥塞态时批量搬移。
- `port_tx_credit_scheduler_i` 按 egress credit 选择从 SRAM VOQ 或 DRAM VOQ 取 PD 发往端口。

## 7. `prefetch_buffer_manager`：出端口前的最后一级树

```mermaid
graph TD
    A[prefetch_buffer_manager] --> B[port_tx_dequeue_i<br/>port_tx_dequeue]
    A --> C[prefetch_buffer_enqueue_i<br/>prefetch_buffer_enqueue]
    A --> D[port_tx_queue_manager_i<br/>port_tx_queue_manager]
    A --> E[port_tx_scheduler_i<br/>port_tx_scheduler]
    A --> F[prefetch_buffer_i<br/>prefetch_buffer]
    B --> D
    C --> F
    D --> E
    E --> F
```

此层把“包描述符”变成“真正的按 cell 发包节奏”：

- `port_tx_dequeue_i` 根据 PD 产生 SRAM/HBM 读请求，并预分配 prefetch 空间。
- `prefetch_buffer_enqueue_i` 对 SRAM/HBM 读回数据做汇合与仲裁，写入 `prefetch_buffer_i`。
- `port_tx_queue_manager_i` 把待发 PD 按端口拆成 8 个发送队列。
- `port_tx_scheduler_i` 按端口 TDM 和端口速率从 prefetch buffer 逐 cell 取数据并输出。

## 8. `dram_packet_buffer`：片外缓存树

```mermaid
graph TD
    A[dram_packet_buffer] --> B[dram_enqueue_i<br/>dram_enqueue]
    A --> C[dram_dequeue_i<br/>dram_dequeue]
    A --> D[dram_bucket_list_i<br/>dram_bucket_list]
    A --> E[dram_bucket_ref_cnt_i<br/>dram_bucket_ref_cnt]
    A --> F[dram_control_unit_i<br/>dram_control_unit]
    B --> D
    B --> F
    C --> F
    F --> E
```

这棵树的主线是：

- `dram_enqueue_i` 把 SRAM 搬移来的 cell 拼成一个 bucket。
- `dram_bucket_list_i` 管理 bucket 空闲链表。
- `dram_control_unit_i` 负责请求调度、wbuffer 命中检查和真正的 HBM 请求。
- `dram_bucket_ref_cnt_i` 在 bucket 的所有 cell 被发出后释放 bucket。

## 9. `dram_control_unit`：HBM 请求前的核心控制树

```mermaid
graph TD
    A[dram_control_unit] --> B[wbuffer_i<br/>wbuffer]
    A --> C[read_first_scheduler_i<br/>read_first_scheduler]
    A --> D[wbuffer_tag_i<br/>wbuffer_tag]
    A --> E[check_cache_i<br/>check_cache]
    A --> F[dram_cell_arbitrator_i<br/>dram_cell_arbitrator]
    A --> G[多个 fwft_fifo]
```

`dram_control_unit` 是整个 DRAM 侧最像“控制平面”的地方：

- 写路径：先写入 `wbuffer_i`，再由调度器决定何时真正发 HBM 写请求。
- 读路径：先尝试从 `wbuffer_i` 命中旁路，否则发 HBM 读请求。
- 返回路径：把 `wbuffer` 返回数据和 HBM 返回数据统一送入 `dram_cell_arbitrator_i`。

## 10. `hbm_manager`：HBM 多通道后端树

```mermaid
graph TD
    A[hbm_manager] --> B[dram_load_balance_i<br/>dram_load_balance]
    A --> C[wr_eng_set[i].wr_engine_i<br/>wr_engine]
    A --> D[hbm_i<br/>hbm_0]
    C --> D
    B --> C
```

`hbm_manager` 只负责物理后端，不参与队列策略：

- `dram_load_balance_i` 把一个 4096-bit cell 拆成多个并行 AXI 通道的事务数据。
- `wr_eng_set[i].wr_engine_i` 把每个通道的抽象请求变成 AXI 读写。
- `hbm_i` 是 Xilinx HBM IP。

完整实例路径示例：

- `hb_switch.switch_top_hybrid_i.hbm_manager_i.dram_load_balance_i`
- `hb_switch.switch_top_hybrid_i.hbm_manager_i.wr_eng_set[3].wr_engine_i.req2axi_i`

## 11. `hbm_top`：独立 HBM 验证顶层

`hbm_top` 不经过 `switch_top_hybrid`，而是自己直接实例化：

- 16 个 `hbm_traffic_generator_{0..15}_i`
- 1 个 `hbm_i : hbm_0`
- 板级时钟/复位/VIO

也就是说，`hbm_top` 是一条与交换机主路径平行的“独立 HBM 压测/验证链路”。

## 12. 需要牢记的层级边界

- `hb_switch` 是板级封装，不实现缓存算法。
- `switch_top_hybrid` 是逻辑层与物理内存层的系统装配点。
- `traffic_manager` 是主控制中心。
- `buffer_manager` 管缓存实体，`queue_manager` 管 PD 队列和调度。
- `prefetch_buffer_manager` 负责端口发包前的最后一段链路。
- `hbm_manager` 负责把抽象请求翻译成多通道 AXI/HBM 事务。
