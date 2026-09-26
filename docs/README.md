# Hybrid Buffer Router 文档总览

本文档集面向本仓库的 RTL 实现，重点回答三类问题：

1. 模块是如何按层级被实例化起来的。
2. 模块之间通过哪些信号和数据结构互联。
3. 一条包路径在 SRAM、HBM、prefetch 和发包链路中如何流动。

建议阅读顺序：

1. `00_module_hierarchy.md`
2. `01_system_paths.md`
3. `02_sram_subsystem.md`
4. `03_queue_and_congestion.md`
5. `04_dram_hbm_subsystem.md`
6. `05_prefetch_and_egress.md`
7. `06_top_level_and_test_infra.md`
8. `07_bbm_v2_vs_dt_hardware.md`
9. `08_dt_bbm_rtl_loc_statistics.md`
10. `09_handshake_backpressure_and_axi.md`

## 文档索引

| 文档 | 重点 |
| --- | --- |
| `00_module_hierarchy.md` | 顶层到叶子模块的实例树、父子关系、主要实例名 |
| `01_system_paths.md` | 四条主路径和跨层数据流 |
| `02_sram_subsystem.md` | SRAM 包缓存、cell 分配/释放、SRAM 读写链路 |
| `03_queue_and_congestion.md` | VOQ、拥塞状态、SRAM/DRAM/发包调度 |
| `04_dram_hbm_subsystem.md` | DRAM bucket、wbuffer、HBM 事务和多通道后端 |
| `05_prefetch_and_egress.md` | prefetch buffer、回填、端口发包 |
| `06_top_level_and_test_infra.md` | `hb_switch`、`switch_top_hybrid`、`hbm_top`、流量与调试基础设施 |
| `07_bbm_v2_vs_dt_hardware.md` | BBM v2 与传统 evict-DT 的并行架构、队列权重/DRAM 带宽和 proactive DRAM 对比 |
| `08_dt_bbm_rtl_loc_statistics.md` | 传统 evict-DT Router 的逐文件 RTL 行数，以及 BBM 的逐文件增删与净增统计 |
| [`09_handshake_backpressure_and_axi.md`](09_handshake_backpressure_and_axi.md) | 握手契约、组合反压与 credit 闭环、两项浅缓冲、反压寄存原则，以及 AXI 请求/数据适配 |

## 模块覆盖矩阵

| 模块 | 主文档 | 补充文档 |
| --- | --- | --- |
| `hb_switch` | `06_top_level_and_test_infra.md` | `00_module_hierarchy.md` |
| `switch_top_hybrid` | `06_top_level_and_test_infra.md` | `00_module_hierarchy.md`, `01_system_paths.md` |
| `traffic_manager` | `00_module_hierarchy.md` | `01_system_paths.md` |
| `buffer_manager` | `02_sram_subsystem.md` | `03_queue_and_congestion.md`, `04_dram_hbm_subsystem.md` |
| `queue_manager` | `03_queue_and_congestion.md` | `00_module_hierarchy.md` |
| `prefetch_buffer_manager` | `05_prefetch_and_egress.md` | `00_module_hierarchy.md` |
| `hybrid_buffer_interface` | `06_top_level_and_test_infra.md` | `01_system_paths.md` |
| `sram_manager` | `02_sram_subsystem.md` | `06_top_level_and_test_infra.md` |
| `hbm_manager` | `04_dram_hbm_subsystem.md` | `06_top_level_and_test_infra.md` |
| `sram_packet_buffer` | `02_sram_subsystem.md` | `01_system_paths.md` |
| `sram_enqueue` | `02_sram_subsystem.md` |  |
| `sram_dequeue` | `02_sram_subsystem.md` |  |
| `sram_dequeue_scheduler` | `02_sram_subsystem.md` | `01_system_paths.md` |
| `sram_data_distribution` | `02_sram_subsystem.md` | `01_system_paths.md` |
| `on_chip_buffer` | `02_sram_subsystem.md` |  |
| `dram_packet_buffer` | `04_dram_hbm_subsystem.md` | `01_system_paths.md` |
| `dram_enqueue` | `04_dram_hbm_subsystem.md` |  |
| `dram_dequeue` | `04_dram_hbm_subsystem.md` |  |
| `dram_bucket_list` | `04_dram_hbm_subsystem.md` |  |
| `dram_bucket_ref_cnt` | `04_dram_hbm_subsystem.md` |  |
| `dram_control_unit` | `04_dram_hbm_subsystem.md` |  |
| `wbuffer` | `04_dram_hbm_subsystem.md` |  |
| `wbuffer_tag` | `04_dram_hbm_subsystem.md` |  |
| `check_cache` | `04_dram_hbm_subsystem.md` |  |
| `read_first_scheduler` | `04_dram_hbm_subsystem.md` |  |
| `dram_cell_arbitrator` | `04_dram_hbm_subsystem.md` |  |
| `dram_load_balance` | `04_dram_hbm_subsystem.md` |  |
| `wr_engine` | `04_dram_hbm_subsystem.md` | `06_top_level_and_test_infra.md` |
| `req2axi` | `04_dram_hbm_subsystem.md` |  |
| `segmentation` | `04_dram_hbm_subsystem.md` |  |
| `integration` | `04_dram_hbm_subsystem.md` |  |
| `congestion_manager` | `03_queue_and_congestion.md` | `01_system_paths.md` |
| `sram_queue_manager` | `03_queue_and_congestion.md` |  |
| `dram_queue_manager` | `03_queue_and_congestion.md` |  |
| `sram_to_dram_credit_scheduler` | `03_queue_and_congestion.md` |  |
| `port_tx_credit_scheduler` | `03_queue_and_congestion.md` |  |
| `sram_to_dram_dequeue` | `03_queue_and_congestion.md` | `01_system_paths.md` |
| `port_tx_dequeue` | `05_prefetch_and_egress.md` | `01_system_paths.md` |
| `port_tx_queue_manager` | `05_prefetch_and_egress.md` |  |
| `prefetch_buffer_enqueue` | `05_prefetch_and_egress.md` |  |
| `prefetch_buffer` | `05_prefetch_and_egress.md` |  |
| `sram_cell_arbitrator` | `05_prefetch_and_egress.md` |  |
| `port_tx_scheduler` | `05_prefetch_and_egress.md` |  |
| `switch_traffic_generator` | `06_top_level_and_test_infra.md` | `00_module_hierarchy.md` |
| `input_port` | `06_top_level_and_test_infra.md` |  |
| `hbm_top` | `06_top_level_and_test_infra.md` | `00_module_hierarchy.md` |
| `hbm_traffic_generator` | `06_top_level_and_test_infra.md` |  |
| `prbs` | `06_top_level_and_test_infra.md` |  |
| `multiplexer` | `06_top_level_and_test_infra.md` |  |
| `fwft_fifo` | `06_top_level_and_test_infra.md` | 所有子系统文档 |

前 7 篇正文的后半部分已经分别补入对应模块的“参数说明 + 接口表 + 核心代码”附录，因此不再单独维护集中式模块参数文档。

## 不在 `rtl/` 中但被实例化的外部 IP / 存储宏

这些模块不是本文档集的核心，但它们决定了层级边界：

- 板级与调试：`vio_0`, `ila_congest`, `ila_hbm`, `IBUFDS`, `BUFG`, `MMCME4_ADV`, `OBUF`
- HBM IP：`hbm_0`
- SRAM / prefetch / bucket / tag 存储宏：
  `global_cell_mem`, `global_addr_mem`, `prefetch_cell_mem`, `prefetch_addr_mem`,
  `wbuffer_data_mem`, `wbuffer_tag_mem`, `dram_bucket_mem`, `dram_bucket_ref_cnt_mem`

文档中会把它们作为“外部资源”说明其作用，但不会逐条展开其内部实现。
