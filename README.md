# Hybrid Buffer Router Simulator Readme

## Introduction

基于Xilinx U50加速卡实现的异构缓存路由器仿真器

## Documentation

### Block Diagram

#### Overview

![Hybrid Buffer Overview](./pic/hb_switch.svg)

#### SPB

![Sram Packet Buffer](./pic/spb.svg)

#### DPB

![Dram Packet Buffer](./pic/dpb.svg)

模块解释：

* `STG` = Switch Traffic Generator
* `TM` = Traffic Manager
* `BM` = Buffer Manager
* `SPB` = Sram Packet Buffer
* `DPB` = Dram Packet Buffer
* `CGM` = Congesion Manager
* `QM` = Queue Manager
* `QIM` = Queue Info Manager
* `SQM` = Sram Queue Manager
* `DQM` = Dram Queue Manager
* `Credit Sched` = Credit Scheduler
* `S2D DEQ` = Sram to Dram Dequeue
* `PBM` = Prefetch Buffer Manager
* `Port TX DEQ` = Port Transmit Dequeue
* `SRD FIFO` = Sram Read Data FIFO
* `DRD FIFO` = Dram Read Data FIFO
* `SCA` = Sram Cell Arbitrator
* `PB` = Prefetch Buffer
* `Port Tx QM` = Port transmit Queue Manager
* `Port Tx Sched` = Port Transmit Scheduler
* `S ENQ` = Sram Enqueue
* `S DEQ` = Sram Dequeue
* `OCB` = On Chip Buffer
* `SDD` = Sram Data Distribution
* `S2Tx R REQ FIFO` = Sram to Transmit Read Request FIFO
* `S2D R REQ FIFO` = Sram to Dram Read Request FIFO
* `S DEQ Sched` = Sram Dequeue Scheduler
* `DBL` = Dram Bucket List
* `DBRC` = Dram Bucket Reference Cnt
* `D ENQ` = Dram Enqueue
* `D DEQ` = Dram Dequeue
* `DCU` = Dram Control Unit
* `DLB` = Dram Load Balance
* `RF Sched` = Read First Scheduler
* `DCA` = Dram Cell Arbitrator
* `D W Req FIFO` = Dram Write Request FIFO
* `D R Req FIFO` = Dram Read Request FIFO
* `W R Req FIFO` = WBuffer Read Request FIFO
* `WRD FIFO` = WBuffer Read Data FIFO
* `DRD FIFO` = Dram Read Data FIFO

数据通路：

* Ingress to SRAM: 数据包进入SPB模块，SPB根据CGM的统计数据以及缓存管理算法决定数据包进行入队/丢包操作，如果数据包入队，其数据分成固定大小的cell写入SRAM内存，一个数据包可能会有多个cell，多个cell组织成一个链表，待最后一个cell写入完成之后，向SQM发送入队请求，并附加上数据包的cell个数，cell起始地址，目的端口等信息。SPB为其分配一个PD并放入对应的队列
* SRAM to Port: Credit调度器根据Credit的值选择一个队列进行出队，出队的PD进入Port Tx DEQ模块，从中解析数据包的信息，向SPB发送读取请求，并同时分配Prefetch Buffer内存，修改PD数据后放入解对应的Port Tx Queue。SPB解析读取请求，读取SRAM，并指示将读出的数据发往SR FIFO，经调度后写入Prefetch Buffer
* SRAM to DRAM: CGM根据队列长度判断当前队列是否拥塞，若拥塞则需要将数据放入DRAM, Credit调度器调度到一个拥塞队列时，连续出队多个PD，PD出队后送往S2D DEQ模块，该模块解析PD信息，向SPB发送读取请求，该请求优先级小于正常片上请求，SPB根据优先级调度该请求，读取SRAM，并指示将数据发往DPB，DPB将多个PD的数据按照Dram Bucket的大小（16KB）组合到一起，写入HBM，随后向DQM发送入队请求，多个PD将聚合成一个PD放入对应的队列。数据将写入多个HBM Channel，每个Channel按照64B为最小单位进行读写。
* DRAM to Port: Credit调度器从Dram队列调度出一个PD时，PD出队后送往Port Tx DEQ，该模块根据PD信息生成读取请求发送给DPB，DPB将读取请求发送给HBM进行读取。HBM数据返回之后，送往DR FIFO，经调度后写入Prefect Buffer。一个Dram Bucket的数据将一次性读出，DPB为每个Dram Bucket维护一个引用计数，待某个Dram Bucket的数据全部读出之后，释放这个Dram Bucket

### Modules

#### `hb_switch` module

异构缓存路由器顶层模块，这是整个FPGA烧录的顶层模块，包括路由器逻辑，流量生成，时钟分频，接口复位等逻辑

#### `hbm_top` module

HBM顶层模块，用于单独测试HBM，包括HBM接口，流量生成和时钟复位处理等

#### `switch_top_hybrid` module

片上SRAM + 片外HBM异构内存的路由器顶层模块，包括流量管理和HBM接口两大模块

#### `switch_traffic_generator` module
  
数据包流量生成器，作为路由器顶层模块的输入

#### `hbm_traffic_generator` module

HBM流量生成器，用于单独测试HBM

#### `prbs` module

伪随机数生成器

#### `fwft_fifo` module

FWFT模式工作的队列模板

#### `traffic_manager` module

流量管理模块，包括缓存管理，队列管理，调度系统，端口预取管理以及拥塞管理等模块

#### `buffer_manager` module

缓存管理模块，包括片上SRAM和片外HBM的缓存管理部分，实现缓存管理算法，数据包的准入和丢包，以及拥塞管理

#### `sram_packet_buffer` module

片上SRAM缓存管理模块，包括数据包准入控制，出队调度，片上内存的读写管理，空闲地址管理和数据分发等

#### `sram_enqueue` module

根据缓存管理算法进行数据包的准入控制，决策数据包是丢包还是写入片上缓存

#### `sram_dequeue` module

对于片上内存的读取进行管理和调度

#### `sram_dequeue_scheduler` module

实现SP调度算法，对片上出包和片上搬移到片外的出队请求进行调度，片上出包优先

#### `on_chip_buffer` module

片上缓存模块，包括片上内存，空闲链表和cell链表三块内存

#### `sram_data_distribution` module

数据分发模块，将从片上缓存读出的数据进行决策，决定发往端口还是片外内存

#### `dram_packet_buffer` module

片外HBM缓存管理模块，包括片外内存的分配和释放，将多个数据包进行batch写入和读取

#### `dram_enqueue` module

将多个来自片上内存的数据包batch到一起写入HBM，分配HBM内存，发送写请求

#### `dram_dequeue` module

接受来自调度模块的出队请求，并向HBM发送读请求

#### `dram_bucket_list` module

管理空闲bucket块

#### `dram_bucket_ref_cnt` module

管理bucket的引用计数，当引用计数为0时，释放一个bucket

#### `dram_control_unit` module

片外内存的管理核心模块，包括wbuffer内存管理，读写请求调度，读数据仲裁等

#### `wbuffer` module

管理wbuffer的分配和释放，包括数据缓存和空闲地址管理

#### `read_first_scheduler` module

实现HBM读写请求调度算法，读请求优先，并且支持按照batch进行调度

#### `dram_cell_arbitrator` module

将从片外内存读取的数据进行仲裁，按照上层分配的cell id进行仲裁，cell id小的优先

#### `dram_load_balance` module

将要写入片外的数据平均分配到所有通道，进行负载均衡

#### `congestion_manager` module

拥塞管理模块，维护有关缓存的使用量，队列长度等信息

#### `queue_manager` module

队列管理模块，包括片上队列管理，片外队列管理，队列信息管理和调度模块

#### `queue_info_manager` module

队列信息管理模块，管理队列状态，credits等

#### `sram_queue_manager` module

片上队列管理模块，管理所有存放在片上的数据包的入队和出队等

#### `dram_queue_manager` module

片外队列管理模块，管理所有存放在片外的数据包的入队和出队

#### `sram_to_dram_credit_scheduler` module

基于credit的调度模块，负责调度需要将SRAM的数据包搬移到DRAM的队列出队，根据credit决定是否进行调度

#### `port_tx_credit_scheduler` module

基于credit的调度模块，负责调度所有进行端口发包的队列，根据credit决定是否进行调度

#### `sram_to_dram_dequeue` module

SRAM to DRAM出队模块，向缓存管理模块发送出队信号，并指示将数据包发往片外

#### `prefetch_buffer_manager` module

端口预取缓存管理模块，包括端口出队，预取缓存管理，端口调度等

#### `port_tx_dequeue` module

端口出队模块，向缓存管理模块发送出队信号，并指示将数据包发往端口

#### `port_tx_queue_manager` module

端口发送队列管理，负责每个端口的发送队列的入队和出队

#### `prefetch_buffer_enqueue` module

接受来自SRAM和HBM读取的数据包，进行仲裁之后写入预取缓存

#### `prefetch_buffer` module

预取缓存模块，包括预取缓存，空闲链表和cell链表三块内存

#### `sram_cell_arbitrator` module

将从片上和片外读取的数据进行仲裁，按照上层分配的cell id进行仲裁，cell id小的优先

#### `port_tx_scheduler` module

端口发包调度模块，所有端口通过TDM的方式进行轮询

#### `hbm_interface` module

HBM接口顶层模块，包括多个读写引擎和HBM IP

#### `wr_engine` module

以AXI事务为单位接受(发送)读(写)请求和读(写)数据

#### `req2axi` module

将上层的请求格式转换成AXI格式和HBM IP进行交互

#### `segmentation` module

负责单个写事务的数据分段发送

#### `integration` module

负责单个读事物的数据分段接收并整合

### Source Files

```
hybrid buffer router
├── hb_switch.sv                                        : hb_switch module
│   ├── switch_traffic_generator.sv                     : switch_traffic_generator module
│   └── switch_top_hybrid.sv                            : switch_top_hybrid module
│       ├── traffic_manager.sv                          : traffic_manager module
│       │    ├── buffer_manager.sv                      : buffer_manager module 
│       │    │   ├── congestion_manager.sv              : congestion_manager module
│       │    │   ├── sram_packet_buffer.sv              : sram_packet_buffer module
│       │    │   │   ├── sram_enqueue.sv                : sram_enqueue module
│       │    │   │   ├── sram_dequeue.sv                : sram_dequeue module
│       │    │   │   │   └── sram_dequeue_scheduler.sv  : sram_dequeue_scheduler module
│       │    │   │   ├── on_chip_buffer.sv              : on_chip_buffer module
│       │    │   │   └── sram_data_distribution.sv      : sram_data_distribution module
│       │    │   └── dram_packet_buffer.sv              : dram_packet_buffer module
│       │    │       ├── dram_enqueue.sv                : dram_enqueue module
│       │    │       ├── dram_dequeue.sv                : dram_dequeue module
│       │    │       ├── dram_bucket_list.sv            : dram_bucket_list module
│       │    │       ├── dram_bucket_ref_cnt.sv         : dram_bucket_ref_cnt module
│       │    │       ├── dram_control_unit.sv           : dram_control_unit module
│       │    │       │   ├── wbuffer.sv                 : wbuffer module
│       │    │       │   ├── read_first_scheduler.sv    : read_first_scheduler module
│       │    │       │   └── dram_cell_arbitartor.sv    : dram_cell_arbitrator module
│       │    │       └── dram_load_balance.sv           : dram_load_balance module
│       │    ├── queue_manager.sv                       : queue_manager module
│       │    │   ├── queue_info_manager.sv              : queue_info_manager module
│       │    │   ├── sram_queue_manager.sv              : sram_queue_manager module
│       │    │   ├── dram_queue_manager.sv              : dram_queue_manager module
│       │    │   ├── port_tx_credit_scheduler.sv        : port_tx_queue_manager module
│       │    │   └── sram_to_dram_credit_scheduler.sv   : port_tx_scheduler module
│       │    ├── prefetch_buffer_manager.sv             : prefetch_buffer_manager module
│       │    │   ├── port_tx_dequeue.sv                 : port_tx_dequeue module
│       │    │   ├── prefetch_buffer.sv                 : prefetch_buffer module
│       │    │   ├── port_tx_queue_manager.sv           : port_tx_queue_manager module
│       │    │   ├── port_tx_scheduler.sv               : port_tx_scheduler module
│       │    │   └── prefetch_buffer_enqueue.sv         : port_tx_scheduler module
│       │    │       └── sram_cell_arbitrator.sv        : sram_cell_arbitrator module
│       │    └── sram_to_dram_dequeue.sv                : sram_to_dram_dequeue module
│       └── hbm_interface.sv                            : hbm_interface module
│           └── wr_eng.sv                               : wr_engine module
│               ├── segmentation.sv                     : segmentation module
│               ├── integration.sv                      : integration module
│               └── req2axi.sv                          : req2axi module
└── hbm_top.sv                                          : switch_top_sram module
    ├── hbm_traffic_generator.sv                        : hbm traffic generator
    └── hbm_interface.sv                                : hbm_interface module
```

### Parameters

| name | default | exploration |
|:----:|:----:|:-------------------:|
| PD_WIDTH | 40 | 数据包描述符的宽度 |
| CELL_DATA_WIDTH | 4096 | 单个cell的数据宽度 |
| SRAM_ADDR_WIDTH | 12 | SRAM地址宽度 |
| CELL_NUM_WIDTH | 6 | PD中cell个数的表示宽度 |
| PORT_NUM | 16 | 路由器端口数量 |
| PORT_WIDTH | 4 | 路由器端口数量宽度 |
| PD_NUM_WIDTH | 64 | PD个数宽度 |
| AXI_PORT_NUM | 8 | HBM伪通道数量 |
| AXI_PORT_WIDTH | 4 | HBM伪通道数量表示宽度 |
| MAX_AXI_PORT_NUM | 16 | HBM伪通道最大数量 |
| STACK_WIDTH | 1 | HBM堆栈数量 |
| DRAM_BUCKET_ADDR_WIDTH | 16 | dram bucket地址宽度 |
| TXN_DATA_WIDTH | 512 | 单个AXI事务的数据宽度 |
| WBUFFER_ADDR_WIDTH | 8 | 写入缓存地址宽度 |
| HBM_ADDR_WIDTH_PER_PORT | 23 | HBM地址宽度 |
| REQ_TYPE_WIDTH | 1 | 请求类型宽度 |
| BURST_SIZE | 5 | HBM数据突发大小（字节） |
| BURST_LENGTH | 4 | AXI事务突发宽度 |
| PREFETCH_ADDR_WIDTH | 8 | 预取缓存地址宽度 |
| CELL_ID_WIDTH | 64 | cell id的表示宽度 |
| SRAM_READ_REQ_FIFO_DEPTH | 32 | SRAM读请求队列深度 |
| RBUFFER_ADDR_WIDTH | 5 | DRAM读数据队列深度 |
| DRAM_READ_REQ_FIFO_DEPTH | 256 | DRAM读请求队列深度 |
| DRAM_WRITE_REQ_FIFO_DEPTH | 256 | DRAM写请求队列深度 |
| WBUFFER_READ_REQ_FIFO_DEPTH | 256 | wbuffer读请求队列深度 |
| DRAM_VOQ_FIFO_DEPTH | 65536 | dram voq队列深度 |
| SRAM_VOQ_FIFO_DEPTH | 2048 | sram voq队列深度 |
| PORT_TX_FIFO_DEPTH | 64 | 端口发送队列深度 |
| READ_DATA_FIFO_DEPTH | 32 | SRAM/DRAM读数据队列深度 |
| PACKED_CELL_NUM | 30 | dram bucket每次读写的cell总数 |
| CONGEST_HIGH_TH | 3072 | sram voq进入拥塞状态的阈值（cell个数），当sram voq的长度高于这个阈值时，队列进入拥塞状态，需要将数据包写入dram |
| CONGEST_LOW_TH | 512 | sram voq解除拥塞的阈值，当一个拥塞的sram voq队列长度低于这个阈值时，队列解除拥塞状态，数据包无需再搬移到dram |

## Process

| name | code | behavior simulation |
|:----:|:----:|:-------------------:|
| hb_switch.sv | ✅ | 🚫 |
| switch_top_hybrid.sv | ✅ | 🚫 |
| traffic_manager.sv | ✅ | 🚧 |
| buffer_manager.sv | ✅ | 🚧 |
| congestion_manager.sv | ✅ | ✅ |
| sram_packet_buffer.sv | ✅ | ✅ |
| sram_enqueue.sv | ✅ | ✅ |
| sram_dequeue.sv | ✅ | ✅ |
| sram_dequeue_scheduler.sv | ✅ | ✅ |
| on_chip_buffer.sv | ✅ | ✅ |
| sram_data_distribution.sv | ✅ | ✅ |
| dram_packet_buffer.sv | ✅ | 🚧 |
| dram_enqueue.sv | ✅ | ✅ |
| dram_dequeue.sv | ✅ | ✅ |
| dram_bucket_list.sv | ✅ | ✅ |
| dram_bucket_ref_cnt.sv | ✅ | ✅ |
| dram_control_unit.sv | ✅ | ✅ |
| wbuffer.sv | ✅ | ✅ |
| read_first_scheduler.sv | ✅ | ✅ |
| dram_cell_arbitrator.sv | ✅ | ✅ |
| dram_load_balance.sv | ✅ | ✅ |
| queue_manager.sv | ✅ | ✅ |
| queue_info_manager.sv | ✅ | ✅ |
| sram_queue_manager.sv | ✅ | ✅ |
| dram_queue_manager.sv | ✅ | ✅ |
| port_tx_credit_scheduler.sv | ✅ | ✅ |
| sram_to_dram_credit_scheduler.sv | ✅ | ✅ |
| prefetch_buffer_manager.sv | ✅ | ✅ |
| port_tx_dequeue.sv | ✅ | ✅ |
| prefetch_buffer.sv | ✅ | ✅ |
| port_tx_queue_manager.sv | ✅ | ✅ |
| port_tx_scheduler.sv | ✅ | ✅ |
| prefetch_buffer_enqueue.sv | ✅ | ✅ |
| sram_cell_arbitrator.sv | ✅ | ✅ |
| sram_to_dram_dequeue.sv | ✅ | ✅ |
| fwft_fifo.sv | ✅ | ✅ |
| hbm_interface.sv | ✅ | 🚫 |
| wr_eng.sv | ✅ | ✅ |
| segmentation.sv | ✅ | ✅ |
| integration.sv | ✅ | ✅ |
| req2axi.sv | ✅ | ✅ |
| switch_traffic_generator.sv | ✅ | 🚫 |
| hbm_traffic_generator.sv | ✅ | 🚫 |

符号说明：

* ✅：已完成
* 🚧：待完成
* 🚫：忽略

Todo List

* 运行实现，生产bits流文件测试
* 完善文档

## Testing

Todo List:

* 学习testbench的写法，如何覆盖所有情况（《FPGA之道》）
* cocotb的使用



