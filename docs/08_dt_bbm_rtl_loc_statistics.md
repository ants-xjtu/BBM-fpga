# 传统 Evict-DT 与 BBM 的 RTL 代码规模统计

本文统计传统 evict-DT Router 框架的 RTL 代码规模，以及 BBM 在该框架上的代码改动量。传统实现以 `motivation_3_dt_v2` 分支为基线，BBM 实现取 `bbm_v2` 分支。两者不是祖先与后继关系，因此使用两个分支 tip 的直接快照比较。为消除流量场景差异，Router 主口径排除 `switch_traffic_generator.sv`；排除后 `motivation_3_bbm_v2` 与 `bbm_v2` 的相关 RTL 统计一致：

```bash
git diff motivation_3_dt_v2..bbm_v2 -- 'rtl/*.sv'
```

## 1. 统计口径

### 1.1 行数定义

- 只统计 `rtl/` 下的 SystemVerilog 源文件；两个分支中均没有需要计入的 `.v`、`.svh` 或 `.vh` 文件。
- 不统计 `sim/`、testbench、脚本、ROM 初始化文件、文档、约束、IP 生成 Tcl 和 Makefile。
- “物理行”按文件的逻辑记录数统计，包含代码、注释和空行。该口径不会因为文件最后一行缺少换行符而少计一行。
- “近似有效行”删除空行、纯 `//` 注释和纯 `/* ... */` 注释后统计，用来辅助估计真正的 RTL 代码量。它是工程量近似值，不等同于综合后的逻辑资源。
- BBM 的新增/删除行使用 Git `--numstat`，因此表示源码补丁规模，而不是新增门数。

### 1.2 推荐统计范围

| 范围 | 传统 DT | BBM | 差值 | 用途 |
| --- | ---: | ---: | ---: | --- |
| 完整 `rtl/` 快照 | 52 文件，14,136 行 | 55 文件，14,869 行 | +733 行 | 完全可复现的目录总量 |
| Router 综合实现 | 48 文件，11,573 行 | 51 文件，12,289 行 | **+716 行** | 排除未综合 HBM 测试顶层和实验流量发生器 |
| Router 内部核心 | 47 文件，10,576 行 | 50 文件，11,287 行 | +711 行 | 在上一口径上再排除板级顶层 `hb_switch.sv` |
| 归一化 BBM 功能增量 | 48 文件，11,573 行 | 51 文件，约 12,247 行 | **约 +674 行** | 在 Router 综合实现中扣除与 BBM 无关的带宽统计代码段 |

推荐的 Router 综合实现口径还可以表示为：

| 指标 | 传统 DT | BBM | 净增 | 增幅 |
| --- | ---: | ---: | ---: | ---: |
| 物理源码行 | 11,573 | 12,289 | +716 | 6.2% |
| 近似有效 RTL 行 | 9,528 | 10,121 | +593 | 6.2% |

这里建议把 **11,573 行** 作为传统 DT Router 综合实现的物理源码规模；其近似有效代码为 **9,528 行**。这个范围保留实际综合顶层 `hb_switch.sv`，但排除专门用于实验的流量生成逻辑。若只讨论缓存 Router 内部模块，可使用 10,576 行；若描述整个 RTL 目录，则使用 14,136 行。

“Router 综合实现”从完整 `rtl/` 中排除了以下四个文件：

| 排除文件 | 传统 DT 物理行 | 近似有效行 | 排除原因 |
| --- | ---: | ---: | --- |
| `rtl/hbm_top.sv` | 1,952 | 1,678 | 独立 HBM 测试顶层，且在 `fpga/Makefile` 的 `SYN_FILES` 中被注释掉 |
| `rtl/hbm_traffic_generator.sv` | 342 | 306 | HBM 流量发生器 |
| `rtl/switch_traffic_generator.sv` | 235 | 191 | 交换机实验流量发生器 |
| `rtl/prbs.sv` | 34 | 26 | 仅供流量发生器使用的 PRBS 模块 |
| **合计** | **2,563** | **2,201** | — |

如果研究对象仅限缓存 Router 内部数据路径，可再排除 997 行、约 732 个有效行的板级顶层 `rtl/hb_switch.sv`，得到 47 个文件、10,576 个物理行和约 8,796 个有效行。

## 2. 传统 Evict-DT Router 的逐文件代码行数

下表列出推荐的 Router 综合实现范围中的全部 48 个传统 DT RTL 文件。

| 源文件 | 物理行 | 近似有效行 |
| --- | ---: | ---: |
| `rtl/buffer_manager.sv` | 459 | 376 |
| `rtl/check_cache.sv` | 78 | 63 |
| `rtl/congestion_manager.sv` | 507 | 397 |
| `rtl/dram_bucket_list.sv` | 121 | 98 |
| `rtl/dram_bucket_meta.sv` | 67 | 53 |
| `rtl/dram_bucket_ref_cnt.sv` | 157 | 129 |
| `rtl/dram_cell_arbitrator.sv` | 116 | 99 |
| `rtl/dram_control_unit.sv` | 746 | 614 |
| `rtl/dram_dequeue.sv` | 85 | 69 |
| `rtl/dram_enqueue.sv` | 107 | 89 |
| `rtl/dram_load_balance.sv` | 241 | 207 |
| `rtl/dram_packet_buffer.sv` | 443 | 298 |
| `rtl/dram_queue_manager.sv` | 130 | 110 |
| `rtl/fwft_fifo.sv` | 199 | 157 |
| `rtl/hb_switch.sv` | 997 | 732 |
| `rtl/hbm_manager.sv` | 811 | 750 |
| `rtl/hybrid_buffer_interface.sv` | 200 | 168 |
| `rtl/input_port.sv` | 99 | 84 |
| `rtl/integration.sv` | 104 | 88 |
| `rtl/multiplexer.sv` | 100 | 94 |
| `rtl/on_chip_buffer.sv` | 112 | 87 |
| `rtl/port_tx_credit_scheduler.sv` | 250 | 205 |
| `rtl/port_tx_dequeue.sv` | 253 | 228 |
| `rtl/port_tx_queue_manager.sv` | 115 | 97 |
| `rtl/port_tx_scheduler.sv` | 202 | 169 |
| `rtl/prefetch_buffer.sv` | 146 | 116 |
| `rtl/prefetch_buffer_enqueue.sv` | 172 | 144 |
| `rtl/prefetch_buffer_manager.sv` | 416 | 336 |
| `rtl/queue_manager.sv` | 241 | 189 |
| `rtl/read_first_scheduler.sv` | 154 | 127 |
| `rtl/req2axi.sv` | 121 | 97 |
| `rtl/segmentation.sv` | 93 | 75 |
| `rtl/split_request.sv` | 127 | 110 |
| `rtl/sram_cell_arbitrator.sv` | 114 | 97 |
| `rtl/sram_data_distribution.sv` | 150 | 129 |
| `rtl/sram_dequeue.sv` | 197 | 168 |
| `rtl/sram_dequeue_scheduler.sv` | 310 | 263 |
| `rtl/sram_enqueue.sv` | 208 | 189 |
| `rtl/sram_manager.sv` | 116 | 91 |
| `rtl/sram_packet_buffer.sv` | 249 | 193 |
| `rtl/sram_queue_manager.sv` | 128 | 108 |
| `rtl/sram_to_dram_credit_scheduler.sv` | 205 | 171 |
| `rtl/sram_to_dram_dequeue.sv` | 136 | 118 |
| `rtl/switch_top_hybrid.sv` | 555 | 469 |
| `rtl/traffic_manager.sv` | 596 | 500 |
| `rtl/wbuffer.sv` | 134 | 103 |
| `rtl/wbuffer_tag.sv` | 49 | 38 |
| `rtl/wr_engine.sv` | 257 | 236 |
| **Router 综合实现合计（48 文件）** | **11,573** | **9,528** |

加回前述四个排除文件后，完整 `rtl/` 合计为 52 个文件、14,136 个物理行和约 11,729 个有效行。

## 3. BBM 相对传统 DT 的逐文件改动量

### 3.1 BBM 核心架构改动

下表排除了实验流量配置和与 BBM 算法无关的带宽计数器，只保留可归因于 BBM 架构的 17 个文件。`DT 行数` 和 `BBM 行数` 是完整文件的物理行数；`新增`、`删除` 和 `净增` 是分支快照的 Git 行差异。

| 源文件 | DT 行数 | BBM 行数 | 新增 | 删除 | 净增 | BBM 改动作用 |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| `rtl/buffer_manager.sv` | 459 | 510 | 74 | 23 | +51 | 接入直接 SRAM/DRAM 放置和 rank 信号链 |
| `rtl/congestion_manager.sv` | 507 | 642 | 189 | 54 | +135 | 四路准入、队列统计、step/rank 与 proactive 判决 |
| `rtl/dram_control_unit.sv` | 746 | 763 | 24 | 7 | +17 | 将 DRAM 写请求 FIFO 替换为 PIFO |
| `rtl/dram_enqueue.sv` | 107 | 111 | 7 | 3 | +4 | 传递直接 DRAM 写入及 rank 相关控制 |
| `rtl/dram_packet_buffer.sv` | 443 | 456 | 19 | 6 | +13 | 接入 proactive 数据路径与 rank 反馈 |
| `rtl/fwft_pifo.sv` | 0 | 84 | 84 | 0 | +84 | 新增 PIFO 的 FWFT 封装 |
| `rtl/pifo.sv` | 0 | 331 | 331 | 0 | +331 | 新增按 rank 排序的请求队列 |
| `rtl/port_tx_credit_scheduler.sv` | 250 | 206 | 9 | 53 | -44 | 出口改为消费 unified VOQ |
| `rtl/queue_manager.sv` | 241 | 176 | 16 | 81 | -65 | 合并 SRAM/DRAM VOQ，并关闭后台 eviction |
| `rtl/read_first_scheduler.sv` | 154 | 156 | 2 | 0 | +2 | 增加 rank 相关接口 |
| `rtl/sram_dequeue.sv` | 197 | 199 | 2 | 0 | +2 | 接入直接 DRAM 写入的 wbuffer credit |
| `rtl/sram_dequeue_scheduler.sv` | 310 | 309 | 1 | 2 | -1 | 调整 wbuffer credit 来源 |
| `rtl/sram_enqueue.sv` | 208 | 263 | 85 | 30 | +55 | 新增入口直接写 SRAM 或 DRAM 的状态机 |
| `rtl/sram_packet_buffer.sv` | 249 | 213 | 7 | 43 | -36 | 将 enqueue 逻辑上移并简化 SRAM 路径 |
| `rtl/sram_to_dram_credit_scheduler.sv` | 205 | 198 | 2 | 9 | -7 | 将遗留 eviction 调度器固定为非拥塞状态 |
| `rtl/traffic_manager.sv` | 596 | 593 | 0 | 3 | -3 | 移除旧双 VOQ 调度所需接线 |
| `rtl/unified_queue_manager.sv` | 0 | 136 | 136 | 0 | +136 | 新增统一保存 SRAM/DRAM PD 的 VOQ |
| **BBM 核心改动合计（17 文件）** | — | — | **988** | **314** | **+674** | **补丁变动总量 1,302 行** |

其中三个全新 BBM 模块合计 551 行：

| 新增模块 | 行数 |
| --- | ---: |
| `rtl/pifo.sv` | 331 |
| `rtl/unified_queue_manager.sv` | 136 |
| `rtl/fwft_pifo.sv` | 84 |
| **合计** | **551** |

其余改动是在传统 DT 的 14 个既有模块中新增 437 行、删除 314 行，净增 123 行。也就是说，BBM 的主要新增代码量来自 PIFO 和 unified VOQ，既有 DT 数据路径的修改相对集中。

### 3.2 未计入 BBM 核心增量的差异

两个分支还存在以下四个 RTL 文件差异。它们属于实验流量设置或性能计数接线，不应算作 BBM 算法本身：

| 源文件 | DT 行数 | BBM 行数 | 新增 | 删除 | 净增 | 排除原因 |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| `rtl/hb_switch.sv` | 997 | 1,002 | 5 | 0 | +5 | 顶层带宽计数信号声明 |
| `rtl/hbm_manager.sv` | 811 | 842 | 32 | 1 | +31 | HBM 读写字节计数器 |
| `rtl/switch_top_hybrid.sv` | 555 | 561 | 8 | 2 | +6 | 带宽计数信号接线 |
| `rtl/switch_traffic_generator.sv` | 235 | 252 | 252 | 235 | +17 | 场景流量与行尾格式变化，不是 Router/BBM 控制逻辑 |
| **排除差异合计** | — | — | **297** | **238** | **+59** | — |

`switch_traffic_generator.sv` 的 `+252/-235` 主要被场景整体重写和 CRLF/LF 行尾差异放大；忽略行尾空白后只剩 `+39/-22`。因此不宜用它衡量 BBM 的实现成本。

### 3.3 原始快照差异与推荐结论

| 口径 | 变动文件 | 新增 | 删除 | 净增 | 新增+删除 |
| --- | ---: | ---: | ---: | ---: | ---: |
| 完整 `rtl/*.sv` 原始差异 | 21 | 1,285 | 552 | +733 | 1,837 |
| 排除 `switch_traffic_generator.sv` | 20 | 1,033 | 317 | +716 | 1,350 |
| 再排除带宽统计及接线 | 17 | **988** | **314** | **+674** | **1,302** |

因此，对外描述时建议使用以下结论：

> 传统 evict-DT Router 综合实现约由 48 个 RTL 文件、11.6 K 物理源码行构成；对应的 BBM Router 为 51 个文件、12.3 K 行，直接净增 716 行。若进一步扣除 42 行与 BBM 无关的带宽统计净增，则 BBM 功能本身涉及 17 个 RTL 文件，新增约 988 行、删除约 314 行，补丁规模约 1.3 K 行，净增约 674 行。若机械统计整个 `rtl/` 目录，则传统 DT 为 14,136 行，BBM 为 14,869 行，净增 733 行。

这组数字表示源码组织规模，不代表 LUT、FF、BRAM、URAM 或时序开销；硬件资源增量仍应以同一 FPGA 参数下的综合报告为准。
