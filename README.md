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
* `SQM` = Sram Queue Manager
* `DQM` = Dram Queue Manager
* `Credit Scheduler` = Credit Scheduler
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
* `RF Sched` = Read First Scheduler
* `DCA` = Dram Cell Arbitrator
* `D W Req FIFO` = Dram Write Request FIFO
* `D R Req FIFO` = Dram Read Request FIFO
* `W R Req FIFO` = WBuffer Read Request FIFO
* `DRD FIFO` = Dram Read Data FIFO

数据通路：

* Ingress to SRAM: 数据包进入SPB模块，SPB根据CGM的统计数据以及缓存管理算法决定数据包进行入队/丢包操作，如果数据包入队，其数据分成固定大小的cell写入SRAM内存，一个数据包可能会有多个cell，多个cell组织成一个链表，待最后一个cell写入完成之后，向SQM发送入队请求，并附加上数据包的cell个数，cell起始地址，目的端口等信息。SPB为其分配一个PD并放入对应的队列

* SRAM to Port: Credit调度器根据Credit的值选择一个队列进行出队，出队的PD进入Port Tx DEQ模块，从中解析数据包的信息，向SPB发送读取请求，并同时分配Prefetch Buffer内存，修改PD数据后放入解对应的Port Tx Queue。SPB解析读取请求，读取SRAM，并指示将读出的数据发往SR FIFO，经调度后写入Prefetch Buffer

* SRAM to DRAM: CGM根据队列长度判断当前队列是否拥塞，若拥塞则需要将数据放入DRAM, Credit调度器调度到一个拥塞队列时，连续出队多个PD，PD出队后送往S2D DEQ模块，该模块解析PD信息，向SPB发送读取请求，该请求优先级小于正常片上请求，SPB根据优先级调度该请求，读取SRAM，并指示将数据发往DPB，DPB将多个PD的数据按照Dram Bucket的大小（16KB）组合到一起，写入HBM，随后向DQM发送入队请求，多个PD将聚合成一个PD放入对应的队列。数据将写入多个HBM Channel，每个Channel按照64B为最小单位进行读写

* DRAM to Port: Credit调度器从Dram队列调度出一个PD时，PD出队后送往Port Tx DEQ，该模块根据PD信息生成读取请求发送给DPB，DPB将读取请求发送给HBM进行读取。HBM数据返回之后，送往DR FIFO，经调度后写入Prefetch Buffer。一个Dram Bucket的数据将一次性读出，DPB为每个Dram Bucket维护一个引用计数，待某个Dram Bucket的数据全部读出之后，释放这个Dram Bucket

### Modules

#### `hb_switch` module

异构缓存路由器顶层模块，这是整个FPGA烧录的顶层模块，包括路由器逻辑，流量生成，时钟分频，接口复位等逻辑

#### `hbm_top` module

HBM顶层模块，用于单独测试HBM，包括HBM接口，流量生成和时钟复位处理等

#### `switch_top_hybrid` module

片上SRAM + 片外HBM异构内存的路由器顶层模块，包括流量管理和HBM接口两大模块

#### `switch_traffic_generator` module
  
数据包流量生成器，作为路由器顶层模块的输入

#### `input_port` module

每个端口的流量发生器，可以配置`100G`, `200G`, `400G`和`800G`四个速率，支持`STABLE`，`ON-OFF`和`CONGEST`三种模式

#### `hbm_traffic_generator` module

HBM流量生成器，用于单独测试HBM

#### `prbs` module

伪随机数生成器

#### `fwft_fifo` module

FWFT模式工作的队列模板，底层存储支持block ram或者寄存器数组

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

片上缓存索引模块，包括空闲链表和cell链表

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

#### `congestion_manager` module

拥塞管理和全局的统计量模块，维护有关缓存的使用量，队列长度，状态等信息

#### `queue_manager` module

队列管理模块，包括片上队列管理，片外队列管理，队列信息管理和调度模块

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

#### `hybrid_buffer_interface` module

异构缓存的全局接口，传递请求和数据

#### `sram_manager` module

SRAM管理模块，负责SRAM的实际写入和读取操作

#### `hbm_manager` module

HBM管理模块，包括负载均衡，读写引擎和HBM IP模块

#### `dram_load_balance` module

将要写入片外的数据平均分配到所有通道，进行负载均衡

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
│   │   └── input_port.sv                               : input_port module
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
│       │    │       │   └── read_first_scheduler.sv    : read_first_scheduler module
│       │    ├── queue_manager.sv                       : queue_manager module
│       │    │   ├── sram_queue_manager.sv              : sram_queue_manager module
│       │    │   ├── dram_queue_manager.sv              : dram_queue_manager module
│       │    │   ├── port_tx_credit_scheduler.sv        : port_tx_queue_manager module
│       │    │   └── sram_to_dram_credit_scheduler.sv   : port_tx_scheduler module
│       │    ├── prefetch_buffer_manager.sv             : prefetch_buffer_manager module
│       │    │   ├── port_tx_dequeue.sv                 : port_tx_dequeue module
│       │    │   ├── prefetch_buffer.sv                 : prefetch_buffer module
│       │    │   ├── port_tx_queue_manager.sv           : port_tx_queue_manager module
│       │    │   ├── port_tx_scheduler.sv               : port_tx_scheduler module
│       │    │   └── prefetch_buffer_enqueue.sv         : prefetch_buffer_enqueue module
│       │    │       └── sram_cell_arbitrator.sv        : sram_cell_arbitrator module
│       │    └── sram_to_dram_dequeue.sv                : sram_to_dram_dequeue module
│       ├── hybrid_buffer_interface.sv                  : hybrid_buffer_interface module
│       ├── sram_manager.sv                             : sram_manager module
│       └── hbm_manager.sv                              : hbm_manager module
│           ├── dram_load_balance.sv                    : dram_load_balance module
│           └── wr_eng.sv                               : wr_engine module
│               ├── segmentation.sv                     : segmentation module
│               ├── integration.sv                      : integration module
│               └── req2axi.sv                          : req2axi module
└── hbm_top.sv                                          : switch_top_sram module
    └── hbm_traffic_generator.sv                        : hbm traffic generator
```

### Module Hierarchy

![Hierarchy](./pic/hierarchy.svg)

### Parameters

| name | default | exploration |
|:----:|:----:|:-------------------:|
| PD_WIDTH | 32 | 数据包描述符的宽度 |
| CELL_DATA_WIDTH | 4096 | 单个cell的数据宽度（bit） |
| SRAM_ADDR_WIDTH | 12 | SRAM地址宽度|
| CELL_NUM_WIDTH | 5 | PD中cell个数的表示宽度 |
| PORT_NUM | 8 | 路由器端口数量 |
| PORT_WIDTH | 3 | 路由器端口数量宽度 |
| PD_NUM_WIDTH | 32 | PD的个数表示宽度 |
| DRAM_BUCKET_ADDR_WIDTH | 14 | dram bucket地址宽度 |
| HBM_ADDR_WIDTH_PER_PORT | 23 | HBM地址宽度 |
| PREFETCH_ADDR_WIDTH | 9 | 预取缓存地址宽度 |
| SRAM_READ_REQ_FIFO_DEPTH | 512 | SRAM读请求队列深度 |
| DRAM_READ_REQ_FIFO_DEPTH | 512 | DRAM读请求队列深度 |
| DRAM_VOQ_FIFO_DEPTH | 2048 | dram voq队列深度 |
| SRAM_VOQ_FIFO_DEPTH | 1024 | sram voq队列深度 |
| PORT_TX_FIFO_DEPTH | 32 | 端口发送队列深度 |
| READ_DATA_FIFO_DEPTH | 64 | SRAM/DRAM读数据队列深度 |
| PACKED_PD_NUM | 10 | dram bucket批量读写的PD数量 |
| PD_CELL_NUM | 3 | 一个PD表示的cell数量 |
| VOQ_DEPTH_WIDTH | 15 | voq队列深度的表示宽度 |
| MAX_DRAM_VOQ_DEPTH | 2048 | dram voq的最大深度 |
| AQM_DROP_TH | 8192 | AQM丢包阈值（包数，每个包固定1.5KB，默认8192个包，大约12MB），当一个voq的总长度大于这个值之后执行AQM丢包 |
| AXI_PORT_NUM | 8 | HBM伪通道数量 |
| AXI_PORT_WIDTH | 4 | HBM伪通道数量表示宽度 |
| MAX_AXI_PORT_NUM | 16 | HBM伪通道最大数量 |
| STACK_WIDTH | 1 | HBM堆栈数量 |
| TXN_DATA_WIDTH | 512 | 单个AXI事务的数据宽度 |
| WBUFFER_ADDR_WIDTH | 6 | 写入缓存地址宽度 |
| BURST_SIZE | 5 | HBM数据突发大小（字节数，5表示2的5次方，即32字节） |
| BURST_LENGTH | 4 | AXI事务突发宽度 |
| HBM_DATA_WIDTH | 256 | HBM一次读写的数据宽度 |
| PORT_RATE | "100G" | 字符串类型，表示路由器出端口的速率（目前出端口速率一致，不支持不同的速率），默认100Gbps |

## Process

| name | code | behavior simulation |
|:----:|:----:|:-------------------:|
| hb_switch.sv | ✅ | 🚫 |
| switch_top_hybrid.sv | ✅ | 🚫 |
| traffic_manager.sv | ✅ | ✅ |
| buffer_manager.sv | ✅ | ✅ |
| congestion_manager.sv | ✅ | ✅ |
| sram_packet_buffer.sv | ✅ | ✅ |
| sram_enqueue.sv | ✅ | ✅ |
| sram_dequeue.sv | ✅ | ✅ |
| sram_dequeue_scheduler.sv | ✅ | ✅ |
| on_chip_buffer.sv | ✅ | ✅ |
| sram_data_distribution.sv | ✅ | ✅ |
| dram_packet_buffer.sv | ✅ | ✅ |
| dram_enqueue.sv | ✅ | ✅ |
| dram_dequeue.sv | ✅ | ✅ |
| dram_bucket_list.sv | ✅ | ✅ |
| dram_bucket_ref_cnt.sv | ✅ | ✅ |
| dram_control_unit.sv | ✅ | ✅ |
| wbuffer.sv | ✅ | ✅ |
| read_first_scheduler.sv | ✅ | ✅ |
| queue_manager.sv | ✅ | ✅ |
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
| hybrid_buffer_interface.sv | ✅ | ✅ |
| sram_manager.sv | ✅ | ✅ |
| hbm_manager.sv | ✅ | 🚫 |
| dram_load_balance.sv | ✅ | ✅ |
| wr_eng.sv | ✅ | ✅ |
| segmentation.sv | ✅ | ✅ |
| integration.sv | ✅ | ✅ |
| req2axi.sv | ✅ | ✅ |
| switch_traffic_generator.sv | ✅ | ✅ |
| input_port.sv | ✅ | ✅ |
| hbm_traffic_generator.sv | ✅ | 🚫 |

符号说明：

* ✅：已完成
* 🚧：待完成
* 🚫：忽略

## Simulation

仿真文件位于`sim/`目录下，命名为`module_tb.sv`的形式，用于模块的行为级仿真。可以采用`vivado simulator`或者其他模拟器运行。

若使用vivado，在项目根目录下，运行：

```bash
make vivado
```

之后vivado将会启动（注意不要远程启动，否则没有图形化界面）

vivado启动之后按照正常的仿真流程操作即可。

## Switch Traffic Generator Configuration

`Switch Traffic Generator`模块支持配置各个端口的发包速率，以模拟不同的场景，需要满足以下要求：

* 路由器默认为8打8端口

* 出端口速度默认100Gbps（支持100G，200G和400G），注意所有出端口速率总和不得超过1.6Tbps

* 入端口速度默认100Gbps（支持100G，200G，400G和800Gbps），注意所有入端口速率总和不得超过1.6Tbps

其中，入端口流量模式可以选择`STABLE`，`ON-OFF`和`CONGEST`三种模式：

* `STABLE`模式下会 **持续发包**，注意此模式下，入端口速率和出端口速率应保持一致，用于模拟 **稳定流量**

* `CONGEST`模式下用于模拟长时间的 **拥塞流量**，此模式下数据包 **持续发送**，且注意配置入端口速率 **大于** 出端口速率，拥塞流量最终在路由器中会因为`AQM`而丢包。

* `ON-OFF`模式用于模拟 **突发流量**，此模式下将发送一定数量的数据包（ON），然后停止一段时间（OFF），注意配置入端口速率 **大于** 出端口速率，以及OFF的值需要 **大于等于** ON的值，以保证突发平均带宽不超过路由器的承受范围

具体配置可以查看`rtl/switch_traffic_generator.sv`：

```verilog
// input port 0
input_port #(
    .PORT_WIDTH(PORT_WIDTH),
    .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    .PD_CELL_NUM(PD_CELL_NUM),
    .PORT_RATE("200G"),
    .TYPE("ON-OFF"),
    .DEST_PORT(0),
    .ON(600),
    .OFF(600)
) input_port_i_0 (
    // clock and reset
    .clk(clk),
    .rst_n(rst_n),
    // start
    .start_traffic(start_traffic),
    // pkt out
    .pkt_valid(pkt_valid_in[0]),
    .port_out(port_in[0]),
    .cell_num_out(cell_num_in[0])
);
```

修改`input_port`模块的参数即可：

* `PORT_RATE`用于配置端口速率：可选范围为`100G`，`200G`，`400G`和`800G`

* `TYPE`用于配置端口流量模式：可选范围为`STABLE`，`ON-OFF`和`CONGEST`

* `ON`和`OFF`只在`ON-OFF`模式下生效，传入的参数表示 **数据包的数量**，上述代码中600表示持续发送600个包，然后停止600个包的间隔，随后再次发送600个包，以此往复。若一个数据包1.5KB，则此配置表示累计900KB的突发流，并且将会造成450KB的队列积累（200G -> 100G）

> 建议使用 **8个端口稳定流** 和 **单个端口拥塞流(400G -> 100G)** 两种实验配置来检查路由器的正确性（观察片上/片外的转发通路，端口线速等）

## Running

在仓库根目录运行 `make` 完成综合、实现并生成 `fpga/hb_switch.bit` 和 `fpga/hb_switch.ltx`。
构建完成后按顺序执行以下命令。只有第一步需要连接 FPGA。

```bash
bash run.sh
bash post-process.sh
bash plot.sh
```

| 脚本 | 输入和输出 |
|---|---|
| `run.sh` | 调用 `hbswitch_dbg.tcl` 下载镜像，将 ILA 原始 CSV 保存到 `results/run/`。 |
| `post-process.sh` | 从 `results/run/` 读取采样，默认在 `results/default/` 生成 `ila_raw.csv` 和 20 个处理后的 CSV 文件，包括端口和 Buffer 带宽。 |
| `plot.sh` | 默认从 `results/default/` 读取处理后的 CSV，在同一目录生成 52 张 PNG 图。 |

三个脚本共用 `results/` 前缀。后处理和绘图需要 Python、pandas 和 Matplotlib。
`post-process.sh -o` 和 `plot.sh -i` 指定同一个数据目录。以下命令使用 `results/8_to_8_all_stable/`。

```bash
bash post-process.sh -o 8_to_8_all_stable
bash plot.sh -i 8_to_8_all_stable
```

已带 `results/` 前缀的路径和绝对路径可直接使用。后处理会自动创建输出目录，输出目录不能与原始采集目录相同。
**`run.sh` 会替换 `results/run/` 下上一轮的原始采样。** 每次采集后请重新运行 `post-process.sh`。
流量模式由 `switch_traffic_generator` 的配置决定。等待 ILA 无响应时，检查复位、`start_traffic` 和模块 `running`。

如果需要检查时序, 该项目提供了tcl脚本, 在项目根目录下运行如下命令:

```bash
cp time_report.tcl fpga
cd fpga
vivado -mode batch -source time_report.tcl 
```

这将会在`fpga/`目录下生成一个`falling_path.rpt`文件, 里面包含了多条最坏的路径, 如果路径的 `Slack` 为负数, 则说明发生了时序违例

## Custom Module

如果需要添加自定义的模块, 统一在`rtl/`目录下创建一个新的源文件, 比如`my_module.sv`, 然后在`fpga/Makefile`中添加如下内容:

```Makefile
SYN_FILES += rtl/my_module.sv
```

如果需要仿真, 将仿真源文件放在`sim/`目录下, 命名为 **模块名_tb** 的形式, 例如`my_module_tb.sv`, 然后在`fpga/Makefile`中添加如下内容:

```Makefile
SIM_FILES += sim/my_module_tb.sv
```

然后运行:

```bash
make vivado
```

即可打开vivado图形化界面


## TBD

- 检查 dram 总读写（hbm_manager）是否与 dram_voq_len 变化一致。
- 检查端口输出量是否与 sram_voq_len 变化一致。
- 检查 rank 和 step 计算是否符合预期。