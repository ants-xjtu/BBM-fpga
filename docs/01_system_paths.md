# 系统主路径与跨层数据流

这一篇从“包如何穿过实例树”来读代码。重点不是单个模块，而是模块之间如何串起来。

## 1. 关键内部数据结构

### 1.1 SRAM PD

`sram_queue_manager` 生成的 PD 形式为：

```text
{sram_enqueue_start_buffer, location=0, sram_enqueue_port, sram_enqueue_cell_num}
```

语义：

- `location=0` 表示数据当前仍在 SRAM。
- `start_buffer` 是该包首个 SRAM cell 的地址。
- `cell_num` 是包包含的 cell 数。

### 1.2 DRAM PD

`dram_queue_manager` 生成的 PD 形式为：

```text
{dram_enqueue_wbuffer, dram_enqueue_bucket, location=1, dram_enqueue_port, dram_enqueue_cell_num}
```

语义：

- `location=1` 表示数据当前逻辑上位于 DRAM bucket。
- `wbuffer` 是对应 wbuffer 起始槽位。
- `bucket` 是该 batch 在 HBM 中的 bucket 地址。
- `cell_num` 固定等于 `PACKED_CELL_NUM`。

### 1.3 Port TX PD

`port_tx_dequeue` 输出给 `port_tx_queue_manager` 的 PD 为：

```text
{start_prefetch_buffer_reg, port, cell_num_out}
```

语义：

- `start_prefetch_buffer_reg` 是本次发包在 prefetch buffer 中的首 cell 地址。
- `cell_num_out` 对 SRAM 包等于原始 `cell_num`，对 DRAM bucket 分片等于 `PD_CELL_NUM`。

### 1.4 DRAM 请求和 meta

- `dram req = {dram_addr, req_type}`
- `req_type = 0` 表示读，`1` 表示写
- `sram_read_meta = prefetch_addr`
- `dram_read_meta = {dram_bucket_addr, prefetch_addr}`

也就是说：

- SRAM 读回数据只需要知道要写入哪个 prefetch 地址。
- DRAM 读回数据除了 prefetch 地址，还要带上 bucket 地址给引用计数模块。

## 2. 主路径一：Ingress -> SRAM

### 2.1 经过的实例路径

```text
hb_switch.switch_traffic_generator_i
  -> hb_switch.switch_top_hybrid_i.traffic_manager_i
  -> traffic_manager_i.buffer_manager_i
  -> buffer_manager_i.sram_packet_buffer_i
  -> sram_packet_buffer_i.sram_enqueue_i
  -> hb_switch.switch_top_hybrid_i.hybrid_buffer_interfac_i
  -> hb_switch.switch_top_hybrid_i.sram_manager_i
  -> traffic_manager_i.queue_manager_i.sram_queue_manager_i
  -> buffer_manager_i.congestion_manager_i
```

### 2.2 流程图

```mermaid
graph TD
    A[switch_traffic_generator_i] --> B[traffic_manager_i]
    B --> C[sram_enqueue_i]
    C --> D[congestion_manager_i]
    C --> E[hybrid_buffer_interfac_i]
    E --> F[sram_manager_i]
    C --> G[sram_queue_manager_i]
```

### 2.3 关键交互

1. `switch_traffic_generator_i` 通过 `pkt_valid/next_pkt` 和 `cell_valid/cell_rd` 把一整个包逐 cell 送入 `traffic_manager_i`。
2. `buffer_manager_i` 把新包交给 `sram_packet_buffer_i.sram_enqueue_i`。
3. `congestion_manager_i` 根据 `free_sram_cells`、`voq_len` 和 AQM/DT 阈值给出 `admission_grant_map`。
4. `sram_enqueue_i`：
   - 若准入失败，丢弃整包并拉高 `pkt_drop`。
   - 若准入成功，逐 cell 拉高 `sram_write_en`，通过 `sram_write_addr` 写入 SRAM。
5. 每次写 cell 时，`on_chip_buffer_i` 通过 free list 分配一个新的 SRAM 地址。
6. 当最后一个 cell 写完后，`sram_enqueue_i` 拉高 `sram_enqueue`，把对应 SRAM PD 推入 `sram_queue_manager_i`。

### 2.4 资源和状态更新

- `congestion_manager_i`
  - 用 `sram_write_en` 更新 `free_sram_cells` 和 `sram_voq_len`
  - 用 `sram_enqueue` 更新已接收包统计
- `sram_queue_manager_i`
  - 为对应 `port` 的 SRAM VOQ 入队一个 PD

## 3. 主路径二：SRAM -> Port

### 3.1 经过的实例路径

```text
queue_manager_i.port_tx_credit_scheduler_i
  -> prefetch_buffer_manager_i.port_tx_dequeue_i
  -> sram_packet_buffer_i.sram_dequeue_i
  -> sram_dequeue_i.sram_dequeue_scheduler_i
  -> hybrid_buffer_interfac_i
  -> sram_manager_i
  -> sram_data_distribution_i
  -> prefetch_buffer_manager_i.prefetch_buffer_enqueue_i
  -> prefetch_buffer_manager_i.prefetch_buffer_i
  -> prefetch_buffer_manager_i.port_tx_queue_manager_i
  -> prefetch_buffer_manager_i.port_tx_scheduler_i
```

### 3.2 流程图

```mermaid
graph TD
    A[port_tx_credit_scheduler_i] --> B[port_tx_dequeue_i]
    B --> C[sram_dequeue_i]
    C --> D[sram_dequeue_scheduler_i]
    D --> E[sram_manager_i]
    E --> F[sram_data_distribution_i]
    F --> G[prefetch_buffer_enqueue_i]
    G --> H[prefetch_buffer_i]
    B --> I[port_tx_queue_manager_i]
    I --> J[port_tx_scheduler_i]
    H --> J
```

### 3.3 关键交互

1. `port_tx_credit_scheduler_i` 观察每个端口的：
   - `voq_state`
   - `dram_voq_len`
   - `egress_buffer_balance`
   决定当前端口从 SRAM VOQ 还是 DRAM VOQ 取 PD。
2. 若选中 SRAM PD，`port_tx_dequeue_i` 解析出：
   - 目标端口
   - SRAM 起始地址
   - 原始 `cell_num`
3. `port_tx_dequeue_i` 同时做两件事：
   - 为每个待发 cell 在 `prefetch_buffer_i` 中申请空间
   - 对 `sram_packet_buffer_i` 发出逐 cell 的 `sram_read_to_tx*` 请求
4. `sram_dequeue_scheduler_i` 优先调度 `to_tx` 请求，再考虑 `to_dram` 请求。
5. `sram_manager_i` 读出 cell 后，`sram_data_distribution_i` 将数据和 `prefetch_addr` 对齐。
6. `prefetch_buffer_enqueue_i` 把读回的 cell 写入 `prefetch_buffer_i`。
7. `port_tx_dequeue_i` 在最后一个 cell 对应的读请求发出时，同时形成一个 `Port TX PD`，送入 `port_tx_queue_manager_i`。
8. `port_tx_scheduler_i` 依据端口 TDM 和 `PORT_RATE`，从 `prefetch_buffer_i` 逐 cell 读出并拉高 `cell_tx`。

### 3.4 路径中的“谁释放资源”

- SRAM cell 的释放发生在 `sram_dequeue_scheduler_i -> sram_manager_i` 的读路径上，`on_chip_buffer_i` 用 `sram_read_en` 回收地址。
- Prefetch cell 的释放发生在 `port_tx_scheduler_i` 读完 `prefetch_buffer_i` 后，由 `prefetch_buffer_i.free_en` 回收地址。
- egress credit 由 `prefetch_buffer_manager` 在 `cell_tx` 时回加。

## 4. 主路径三：SRAM -> DRAM

### 4.1 经过的实例路径

```text
queue_manager_i.sram_to_dram_credit_scheduler_i
  -> traffic_manager_i.sram_to_dram_dequeue_i
  -> sram_packet_buffer_i.sram_dequeue_i
  -> sram_dequeue_i.sram_dequeue_scheduler_i
  -> sram_manager_i
  -> sram_data_distribution_i
  -> dram_packet_buffer_i.dram_enqueue_i
  -> dram_packet_buffer_i.dram_control_unit_i
  -> switch_top_hybrid_i.hbm_manager_i
  -> queue_manager_i.dram_queue_manager_i
```

### 4.2 流程图

```mermaid
graph TD
    A[sram_to_dram_credit_scheduler_i] --> B[sram_to_dram_dequeue_i]
    B --> C[sram_dequeue_i]
    C --> D[sram_dequeue_scheduler_i]
    D --> E[sram_manager_i]
    E --> F[sram_data_distribution_i]
    F --> G[dram_enqueue_i]
    G --> H[dram_control_unit_i]
    H --> I[hbm_manager_i]
    G --> J[dram_queue_manager_i]
```

### 4.3 关键交互

1. `congestion_manager_i` 把某个端口的 `voq_state` 切到 `CONGEST` 后，`sram_to_dram_credit_scheduler_i` 才会开始考虑该端口。
2. `sram_to_dram_credit_scheduler_i` 只有在该端口 `sram_voq_depth >= PACKED_PD_NUM` 时才启动一个搬移 batch。
3. `sram_to_dram_dequeue_i` 把一个 SRAM PD 展开成逐 cell 的 `sram_read_to_dram` 请求。
4. `sram_dequeue_scheduler_i` 在有足够 `wbuffer_balance` 时才允许 `to_dram` 读取继续推进。
5. `sram_data_distribution_i` 把从 SRAM 读出的 cell 连同原始目的端口一起送给 `dram_enqueue_i`。
6. `dram_enqueue_i`：
   - 第一个 cell 到来时申请一个新的 `dram_bucket`
   - 每个 cell 到来时申请一个新的 `wbuffer` 槽位
   - 按 `cnt` 形成 `wr_dram_addr = {bucket, cnt, 1'b0}`
7. 当累计到 `PACKED_CELL_NUM` 个 cell 时，`dram_enqueue_i` 拉高 `dram_enqueue`，向 `dram_queue_manager_i` 推入一个 DRAM PD。

### 4.4 资源和状态更新

- SRAM 侧：读出的 cell 会被回收地址。
- DRAM 侧：
  - `dram_bucket_list_i` 分配 bucket
  - `wbuffer_i` 暂存尚未真正写入 HBM 的数据
  - `dram_queue_manager_i` 入队一个新的 DRAM PD

## 5. 主路径四：DRAM -> Port

### 5.1 经过的实例路径

```text
queue_manager_i.port_tx_credit_scheduler_i
  -> prefetch_buffer_manager_i.port_tx_dequeue_i
  -> dram_packet_buffer_i.dram_dequeue_i
  -> dram_packet_buffer_i.dram_control_unit_i
  -> switch_top_hybrid_i.hbm_manager_i
  -> dram_packet_buffer_i.dram_control_unit_i.dram_cell_arbitrator_i
  -> prefetch_buffer_manager_i.prefetch_buffer_enqueue_i
  -> prefetch_buffer_i
  -> port_tx_queue_manager_i
  -> port_tx_scheduler_i
  -> dram_bucket_ref_cnt_i
```

### 5.2 流程图

```mermaid
graph TD
    A[port_tx_credit_scheduler_i] --> B[port_tx_dequeue_i]
    B --> C[dram_dequeue_i]
    C --> D[dram_control_unit_i]
    D --> E[hbm_manager_i]
    E --> D
    D --> F[dram_cell_arbitrator_i]
    F --> G[prefetch_buffer_enqueue_i]
    G --> H[prefetch_buffer_i]
    B --> I[port_tx_queue_manager_i]
    I --> J[port_tx_scheduler_i]
```

### 5.3 关键交互

1. 当端口处于拥塞态，或者对应 `dram_voq_len != 0` 时，`port_tx_credit_scheduler_i` 会从 DRAM VOQ 取 PD。
2. `port_tx_dequeue_i` 解析一个 DRAM PD 后：
   - 向 `dram_dequeue_i` 发起 `dram_read_en`
   - 为返回的 cell 分配 prefetch 空间
   - 每消费 `PD_CELL_NUM` 个 cell，就形成一个新的 `Port TX PD`
3. `dram_dequeue_i` 根据 bucket 基地址和计数器，逐 cell 生成：
   - `rd_dram_addr = {bucket, cnt, 1'b0}`
   - `rd_wbuffer_addr = wbuffer_start + cnt`
4. `dram_control_unit_i` 对每个读请求做两类判断：
   - 如果对应 wbuffer 槽位里还缓存着同地址的数据，则直接命中 `wbuffer`
   - 否则向 `hbm_manager_i` 发真实 HBM 读请求
5. `dram_cell_arbitrator_i` 把“wbuffer 命中返回”和“HBM 返回”统一输出为一条流，送入 `prefetch_buffer_enqueue_i`。
6. `prefetch_buffer_enqueue_i` 再把这些数据写入 `prefetch_buffer_i`，后续由 `port_tx_scheduler_i` 发出。

### 5.4 bucket 释放时机

`dram_bucket_ref_cnt_i` 不是在 `dram_dequeue` 时释放 bucket，而是在：

- `dram_read_to_tx`
- 且下游真正接受了该 cell

之后，对对应 bucket 的引用计数加一。只有当同一 bucket 的 `PACKED_CELL_NUM` 个 cell 都被送出后，才拉高 `free_dram_bucket`，回收到 `dram_bucket_list_i`。

## 6. 路径交汇点总表

| 交汇点 | 输入路径 | 输出路径 | 作用 |
| --- | --- | --- | --- |
| `buffer_manager_i` | 新包 / SRAM 读请求 / DRAM 读请求 | SRAM/HBM 实体访问 | 缓存实体总入口 |
| `queue_manager_i` | `sram_enqueue`, `dram_enqueue` | `pd_to_dram`, `pd_to_tx` | 把缓存实体事件转换成可调度 PD |
| `sram_dequeue_scheduler_i` | `to_tx`, `to_dram` 两类 SRAM 读请求 | 单一路径 SRAM 读口 | 片上读请求仲裁点 |
| `prefetch_buffer_enqueue_i` | SRAM 回读、DRAM 回读 | `prefetch_buffer_i` | 发送前数据汇合点 |
| `dram_control_unit_i` | write req / read req / HBM 返回 | HBM 请求 / 发端口返回 | DRAM/HBM 控制中心 |

## 7. 读代码时最容易混淆的两个点

### 7.1 “队列管理”和“缓存管理”是分开的

- `buffer_manager` 关心的是“数据实际存在哪、如何申请释放地址、如何读写”。
- `queue_manager` 关心的是“哪个端口的哪个包描述符该先被取出来”。

### 7.2 DRAM 路径里的逻辑位置和物理位置不是一回事

在 DRAM 路径上，一个包逻辑上已经属于 DRAM VOQ，但在物理上可能仍暂时存在 `wbuffer` 中，尚未真正写入 HBM。  
所以 `dram_control_unit` 先检查 `wbuffer_tag + check_cache`，命中则直接旁路，不命中才访问 HBM。
