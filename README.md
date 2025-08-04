# Hybrid Buffer Router Simulator Readme

## Introduction

基于Xilinx U50加速卡实现的异构并行缓存路由器仿真器

## Documentation

### Block Diagram

![Hybrid Buffer Overview](./pic/hbuffer_leveled.png)

### Modules

#### `switch_top_sram` module

只有片上SRAM缓存的路由器顶层模块，仅包括交换核心模块

#### `switch_top_hybrid` module

片上SRAM + 片外HBM异构内存的路由器顶层模块，包括交换核心模块，HBM内存管理模块以及HBM接口模块

#### `switch_traffic_generator` module
 
数据包流量生成器，作为路由器顶层模块的输入

#### `hbm_traffic_generator` module

HBM流量生成器

#### `switch_core` module

交换核心模块，包括数据包的准入控制，队列调度系统，片上缓存和管理，端口预取缓存和管理以及统计量等模块

#### `admission` module

实现缓存管理算法，对到来的数据包进行准入控制

#### `queuing_system` module

维护路由器全局数据包队列以及队列调度

#### `global_pd_fifo` module

实现路由器全局数据包队列

#### `pd_arbitrator` module

实现不同端口数据包的调度机制

#### `global_shared_mem` module

实现全局片上SRAM内存的分配和释放

#### `statistics` module

管理相关统计量，如队列长度，空闲空间大小等

#### `pd_id_list` module

数据包ID生成器，确保每个在路由器内部的数据包有唯一的ID

#### `prefetch_buffer` module

端口预取缓存模块，实现端口预取机制和预取缓存管理

#### `prefetch request` module

接受来自全局队列调度的数据包，发送预取请求

#### `prefetch_pd_fifo` module

实现端口数据包预取队列

#### `egress_pipeline` module

模拟出端口流水线的处理，从端口预取队列取出数据包并发送

#### `prefetch_shared_mem` module

端口预取缓存分配和释放

#### `hbm_bucket_list` module

HBM空闲空间管理

#### `cell_arbitrator` module

根据id选择准入的cell

#### `sram_read_data_fifo` module

片上缓存的读取数据队列

#### `hbm_mmu` module

HBM内存管理顶层模块，负责管理多个HBM伪通道的访问

#### `hbm_control_unit` module

HBM内存管理核心模块，负责管理单个HBM伪通道的访问，包括读写缓冲的管理，读写队列调度等

#### `read_first_scheduler` module

读优先读写请求调度模块

#### `wbuffer` module

实现HBM写数据缓冲的分配和释放

#### `hbm_write_req_fifo` module

实现HBM写请求队列

#### `hbm_read_req_fifo` module

实现HBM读请求队列

#### `wbuffer_read_req_fifo` module

写入缓冲的读取请求队列

#### `hbm_read_meta_fifo` module

缓冲读请求的元数据，包括id和预取缓存的写入地址

#### `hbm_read_data_fifo` module

缓冲读请求的实际读出数据，数据可能来自写缓冲或者HBM

#### `hbm_interface` module

HBM接口顶层模块，包括多个读写引擎和HBM IP

#### `wr_engine` module

以事务为单位接受/发送读/写请求和读/写数据

#### `req2axi` module

将上层的请求格式转换成AXI格式和HBM IP进行交互

#### `segmentation` module

负责单个写事务的数据发送

#### `integration` module

负责单个读事物的数据接收

### Source Files

```
hybrid buffer router
├── switch_top_sram.sv                          : switch_top_sram module
├── switch_top_hybrid.sv                        : switch_top_hybrid module
│   ├── switch_core.sv                          : switch_core module
│   │   ├── admission.sv                        : admission module             	
│   │   ├── statistics.sv                       : statistics module
│   │   ├── queuing_system.sv                   : queuing_system module
│   │   │   ├── global_pd_fifo.sv               : global_pd_fifo module
│   │   │   └── pd_arbitrator.sv                : pd_arbitrator module
│   │   ├── global_shared_mem.sv                : global_shared_mem module
│   │   ├── pd_id_list.sv                       : pd_id_list module
│   │   ├── hbm_bucket_list.sv                  : hbm_bucket_list module
│   │   ├── prefetch_buffer.sv                  : prefetch_buffer module
│   │   │   ├── prefetch_request.sv             : prefetch_request module
│   │   │   ├── prefetch_shared_mem.sv          : prefetch_shared_mem module
│   │   │   ├── egress_pipeline.sv              : egress_pipeline module
│   │   │   ├── prefetch_pd_fifo.sv             : prefetch_pd_fifo module
│   │   │   └── cell_arbitrator.sv              : cell_arbitrator module
│   ├── hbm_mmu.sv                              : hbm_mmu module
│   │   ├── hbm_control_unit.sv                 : hbm_control_unit module
│   │   │   ├── wbuffer.sv                      : wbuffer module
│   │   │   ├── read_first_scheduler.sv         : read_first_scheduler module
│   │   │   ├── hbm_write_req_fifo.sv           : hbm_write_req_fifo module
│   │   │   ├── hbm_read_req_fifo.sv            : hbm_read_req_fifo module
│   │   │   ├── wbuffer_read_req_fifo.sv        : wbuffer_read_req_fifo module
│   │   │   ├── hbm_read_meta_fifo.sv           : hbm_read_meta_fifo module
│   │   │   └── hbm_read_data_fifo.sv           : hbm_read_data_fifo module
│   └── hbm_interface.sv                        : hbm_interface module
│       └── wr_eng.sv                           : wr_engine module
│           ├── segmentation.sv                 : segmentation module
│           ├── integration.sv                  : integration module
│           └── req2axi.sv                      : req2axi module
├── switch_traffic_generator.sv                 : switch_traffic_generator module
└── hbm_traffic_generator.sv                    : hbm_traffic_generator module
```

### Parameters

| name | default | illustration |
|:----:|:----:|:-------------------:|
| CELL_DATA_WIDTH | 2048 | 单个cell的数据宽度 |
| PD_WIDTH | 128 | 数据包描述符的宽度 |
| PORT_WIDTH | 4 | 路由器端口数量宽度 |
| PORT_NUM | 4 | 路由器端口数量 |
| PD_NUM_WIDTH | 32 | PD个数的表示宽度 |
| CELL_GLOBAL_NUM_WIDTH | 20 | 路由器支持的最大cell个数的表示宽度 |
| GLOBAL_PD_ADDR_WIDTH | 18 | 路由器支持的最大PD数量的表示宽度 |
| AXI_PORT_NUM | 4 | HBM伪通道数量 |
| AXI_PORT_WIDTH | 4 | HBM伪通道数量表示宽度 |
| CELL_HBM_ADDR_WIDTH | 23 | HBM地址宽度 |
| CELL_SRAM_ADDR_WIDTH | 12 | SRAM地址宽度 |
| CELL_WBUFFER_ADDR_WIDTH | 6 | 写入缓存地址宽度 |
| CELL_RBUFFER_ADDR_WIDTH | 5 | 读取缓存地址宽度 |
| CELL_PREFETCH_ADDR_WIDTH | 8 | 预取缓存地址宽度 |
| CELL_ID_WIDTH | 64 | cell id的表示宽度 |
| CELL_NUM_WIDTH | 6 | PD中cell个数的表示宽度 |
| PKT_LEN_WIDTH | 14 | PD中数据包长度的表示宽度（字节） |
| PD_ID_WIDTH | 18 | PD ID的宽度 |
| TXN_DATA_WIDTH | 2048 | 单个AXI读写事务的数据宽度 |
| BURST_SIZE | 5 | HBM数据突发大小（字节） |
| STACK_WIDTH | 1 | HBM stack数量的表示宽度 |
| REQ_TYPE_WIDTH | 1 | 请求类型的表示宽度 |
| BURST_LENGTH | 4 | AXI事务突发长度的表示宽度 |
| MAX_AXI_PORT_NUM | 16 | AXI接口的最大个数 |

## Process

| name | code | behavior simulation |
|:----:|:----:|:-------------------:|
| switch_top_sram.sv | ✅ | 🚫 |
| switch_top_hybrid.sv | ✅ | 🚫 |
| switch_core.sv | ✅ | ✅ |
| admission.sv | ✅ | ✅ |
| statistics.sv | ✅ | ✅ |
| queuing_system.sv | ✅ | ✅ |
| global_pd_fifo.sv | ✅ | ✅ |
| pd_arbitrator.sv | ✅ | ✅ |
| global_shared_mem.sv | ✅ | ✅ |
| pd_id_list.sv | ✅ | ✅ |
| hbm_bucket_list.sv | ✅ | ✅ |
| prefetch_buffer.sv | ✅ | ✅ |
| prefetch_request.sv | ✅ | ✅ |
| prefetch_shared_mem.sv | ✅ | ✅ |
| egress_pipeline.sv | ✅ | ✅ |
| prefetch_pd_fifo.sv | ✅ | ✅ |
| cell_arbitrator.sv | ✅ | ✅ |
| hbm_mmu.sv | ✅ | ✅ |
| hbm_control_unit.sv | ✅ | ✅ |
| wbuffer.sv | ✅ | ✅ |
| read_first_scheduler.sv | ✅ | ✅ |
| hbm_write_req_fifo.sv | ✅ | ✅ |
| hbm_read_req_fifo.sv | ✅ | ✅ |
| wbuffer_read_req_fifo.sv | ✅ | ✅ |
| hbm_read_meta_fifo.sv | ✅ | ✅ |
| hbm_read_data_fifo.sv | ✅ | ✅ |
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



