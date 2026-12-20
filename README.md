# Hybrid Buffer Router Simulator Readme

## Introduction

This simulator implements a router with a two-tier packet buffer on a Xilinx Alveo U50 accelerator
card. The router stores packets in on-chip SRAM and off-chip HBM.

## Documentation

### Block Diagram

#### Overview

![Hybrid Buffer Overview](./pic/hb_switch.svg)

#### SPB

![SRAM Packet Buffer](./pic/spb.svg)

#### DPB

![DRAM Packet Buffer](./pic/dpb.svg)

**Module legend**

* `STG` = Switch Traffic Generator
* `TM` = Traffic Manager
* `BM` = Buffer Manager
* `SPB` = SRAM Packet Buffer
* `DPB` = DRAM Packet Buffer
* `CGM` = Congestion Manager
* `QM` = Queue Manager
* `SQM` = SRAM Queue Manager
* `DQM` = DRAM Queue Manager
* `Credit Scheduler` = Credit Scheduler
* `S2D DEQ` = SRAM to DRAM Dequeue
* `PBM` = Prefetch Buffer Manager
* `Port TX DEQ` = Port Transmit Dequeue
* `SRD FIFO` = SRAM Read Data FIFO
* `DRD FIFO` = DRAM Read Data FIFO
* `SCA` = SRAM Cell Arbitrator
* `PB` = Prefetch Buffer
* `Port Tx QM` = Port Transmit Queue Manager
* `Port Tx Sched` = Port Transmit Scheduler
* `S ENQ` = SRAM Enqueue
* `S DEQ` = SRAM Dequeue
* `OCB` = On-Chip Buffer
* `SDD` = SRAM Data Distribution
* `S2Tx R REQ FIFO` = SRAM to Transmit Read Request FIFO
* `S2D R REQ FIFO` = SRAM to DRAM Read Request FIFO
* `S DEQ Sched` = SRAM Dequeue Scheduler
* `DBL` = DRAM Bucket List
* `DBRC` = DRAM Bucket Reference Count
* `D ENQ` = DRAM Enqueue
* `D DEQ` = DRAM Dequeue
* `DCU` = DRAM Control Unit
* `RF Sched` = Read First Scheduler
* `DCA` = DRAM Cell Arbitrator
* `D W Req FIFO` = DRAM Write Request FIFO
* `D R Req FIFO` = DRAM Read Request FIFO
* `W R Req FIFO` = WBuffer Read Request FIFO
* `DRD FIFO` = DRAM Read Data FIFO

**Data paths**

- **Ingress to SRAM.** The SRAM packet buffer (SPB) uses statistics from the congestion manager
  (CGM) and the buffer management policy to admit or drop each packet. It splits an admitted packet
  into fixed-size cells, links the cells together, and writes them to SRAM. After writing the last
  cell, the SPB sends the SRAM queue manager (SQM) an enqueue request with the cell count, the first
  cell's address, the destination port, and other packet metadata. The SPB allocates a packet
  descriptor (PD) and places it in the corresponding queue.

- **SRAM to port.** The credit scheduler selects a queue based on its available credits. Port Tx DEQ
  extracts the packet metadata from the dequeued PD and requests a read from the SPB. It also
  reserves space in the prefetch buffer, updates the PD, and places it in the corresponding transmit
  queue. The SPB reads the data from SRAM and routes it to the SRAM read FIFO. The scheduler then
  transfers the data to the prefetch buffer.

- **SRAM to DRAM.** The CGM detects congestion from the queue length. When the credit scheduler
  selects a congested queue, it dequeues several PDs in succession and sends them to S2D DEQ. This
  module parses each PD and issues an SRAM read request. The SPB gives normal on-chip requests
  priority over these transfers. It reads the cells from SRAM and sends them to the DRAM
  packet buffer (DPB). The DPB packs data from several PDs into a 16 KB DRAM bucket, writes it to
  HBM, and sends an enqueue request to the DRAM queue manager (DQM). A single PD represents the
  batch in the destination queue. The data spans several HBM channels, each with a minimum transfer
  size of 64 bytes for reads and writes.

- **DRAM to port.** The credit scheduler dequeues a PD from a DRAM queue and sends it to Port Tx
  DEQ. Port Tx DEQ uses the PD to request a read from the DPB, which forwards the request to HBM.
  The returned data passes through the DRAM read FIFO before the scheduler transfers it to the
  prefetch buffer. Each read retrieves an entire DRAM bucket. The DPB maintains a reference count
  for each bucket and releases the bucket after all its data has been read.

### Modules

#### `hb_switch` module

Serves as the FPGA top level. It combines the router with traffic generation, clock division, and interface reset logic.

#### `hbm_top` module

Provides the top level for standalone HBM tests, including the HBM interface, traffic generation,
clocks, and reset logic.

#### `switch_top_hybrid` module

Connects the traffic manager to the HBM interface at the top level of the router, which uses on-chip
SRAM and off-chip HBM.

#### `switch_traffic_generator` module

Generates input packets for the router.

#### `input_port` module

A traffic generator for each port. It supports four rates, `100G`, `200G`, `400G`, and `800G`, and
three modes, `STABLE`, `ON-OFF`, and `CONGEST`.

#### `hbm_traffic_generator` module

An HBM traffic generator for standalone HBM testing.

#### `prbs` module

A pseudorandom number generator.

#### `fwft_fifo` module

A first-word-fall-through (FWFT) FIFO template backed by block RAM or a register array.

#### `traffic_manager` module

Coordinates buffer and queue management, scheduling, port prefetching, and congestion control.

#### `buffer_manager` module

Manages the on-chip SRAM and off-chip HBM packet buffers. It implements the buffer management
policy, decides which packets to admit or drop, and manages congestion.

#### `sram_packet_buffer` module

Manages packet admission, dequeue scheduling, SRAM reads and writes, free addresses, and data
distribution for the on-chip buffer.

#### `sram_enqueue` module

Applies the buffer management policy to decide whether to write each packet to SRAM or drop it.

#### `sram_dequeue` module

Manages and schedules reads from on-chip memory.

#### `sram_dequeue_scheduler` module

Uses strict priority (SP) scheduling to serve on-chip transmit requests ahead of requests to move packets to DRAM.

#### `on_chip_buffer` module

Maintains the free list and cell list that index the on-chip buffer.

#### `sram_data_distribution` module

Selects whether data read from the on-chip buffer is sent to a port or to off-chip memory.

#### `dram_packet_buffer` module

Allocates and frees space in HBM and batches packets for reads and writes.

#### `dram_enqueue` module

Batches packets from on-chip memory into HBM writes, allocates HBM memory, and sends write requests.

#### `dram_dequeue` module

Accepts dequeue requests from the scheduler and sends read requests to HBM.

#### `dram_bucket_list` module

Manages free buckets.

#### `dram_bucket_ref_cnt` module

Tracks bucket reference counts and frees a bucket when its count reaches zero.

#### `dram_control_unit` module

Manages the write buffer, schedules reads and writes, and arbitrates returning read data for off-chip memory.

#### `wbuffer` module

Allocates and frees write buffer entries, stores pending data, and tracks available addresses.

#### `read_first_scheduler` module

Schedules HBM requests individually or in batches, giving reads priority over writes.

#### `congestion_manager` module

Manages congestion and collects global statistics on buffer occupancy, queue length, and queue state.

#### `queue_manager` module

Manages on-chip and off-chip queues, tracks queue metadata, and schedules dequeues.

#### `sram_queue_manager` module

Manages enqueue and dequeue operations for all packets stored on chip.

#### `dram_queue_manager` module

Manages enqueue and dequeue operations for all packets stored off chip.

#### `sram_to_dram_credit_scheduler` module

A credit-based scheduler that selects queues for moving packets from SRAM to DRAM. Credit determines
whether a queue is scheduled.

#### `port_tx_credit_scheduler` module

A credit-based scheduler that selects queues for transmitting packets through the ports. Credit
determines whether a queue is scheduled.

#### `sram_to_dram_dequeue` module

The SRAM-to-DRAM dequeue module. It sends dequeue signals to the buffer manager and directs packets to off-chip memory.

#### `prefetch_buffer_manager` module

Coordinates port dequeues, prefetch buffer management, and port scheduling.

#### `port_tx_dequeue` module

The port dequeue module. It sends dequeue signals to the buffer manager and directs packets to a port.

#### `port_tx_queue_manager` module

Manages enqueue and dequeue operations for each port transmit queue.

#### `prefetch_buffer_enqueue` module

Arbitrates packets read from SRAM and HBM, then writes them to the prefetch buffer.

#### `prefetch_buffer` module

The prefetch buffer module, consisting of prefetch storage, a free list, and a cell list.

#### `sram_cell_arbitrator` module

Arbitrates data read from on-chip and off-chip memory according to the cell IDs assigned by the
upper layer. Lower cell IDs have priority.

#### `port_tx_scheduler` module

Polls each port in turn using time-division multiplexing (TDM).

#### `hybrid_buffer_interface` module

Carries requests and data between the router and its SRAM and HBM buffers.

#### `sram_manager` module

Performs SRAM reads and writes.

#### `hbm_manager` module

Combines load balancing, read and write engines, and the HBM IP core.

#### `dram_load_balance` module

Distributes data destined for off-chip memory evenly across all channels for load balancing.

#### `wr_engine` module

Handles read and write requests and data in units of AXI transactions.

#### `req2axi` module

Converts upper-layer requests to AXI format for communication with the HBM IP.

#### `segmentation` module

Segments and sends data for an individual write transaction.

#### `integration` module

Receives and assembles segmented data for an individual read transaction.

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

| Parameter | Default | Description |
|:----:|:----:|:-------------------:|
| PD_WIDTH | 32 | Packet descriptor width |
| CELL_DATA_WIDTH | 4096 | Data width of one cell in bits |
| SRAM_ADDR_WIDTH | 12 | SRAM address width |
| CELL_NUM_WIDTH | 5 | Width used to represent the cell count in a PD |
| PORT_NUM | 8 | Number of router ports |
| PORT_WIDTH | 3 | Width used to represent a router port |
| PD_NUM_WIDTH | 32 | Width used to represent the number of PDs |
| DRAM_BUCKET_ADDR_WIDTH | 14 | DRAM bucket address width |
| HBM_ADDR_WIDTH_PER_PORT | 23 | HBM address width |
| PREFETCH_ADDR_WIDTH | 9 | Prefetch buffer address width |
| SRAM_READ_REQ_FIFO_DEPTH | 512 | SRAM read request FIFO depth |
| DRAM_READ_REQ_FIFO_DEPTH | 512 | DRAM read request FIFO depth |
| DRAM_VOQ_FIFO_DEPTH | 2048 | DRAM VOQ FIFO depth |
| SRAM_VOQ_FIFO_DEPTH | 1024 | SRAM VOQ FIFO depth |
| PORT_TX_FIFO_DEPTH | 32 | Port transmit FIFO depth |
| READ_DATA_FIFO_DEPTH | 64 | SRAM/DRAM read data FIFO depth |
| PACKED_PD_NUM | 10 | Number of PDs batched for DRAM bucket reads and writes |
| PD_CELL_NUM | 3 | Number of cells represented by one PD |
| VOQ_DEPTH_WIDTH | 15 | Width used to represent VOQ depth |
| MAX_DRAM_VOQ_DEPTH | 2048 | Maximum DRAM VOQ depth |
| AQM_DROP_TH | 8192 | AQM drop threshold in packets. Each packet is fixed at 1.5 KB. The default is 8192 packets, or about 12 MB. AQM drops packets when a VOQ exceeds this total length. |
| AXI_PORT_NUM | 8 | Number of HBM pseudo-channels |
| AXI_PORT_WIDTH | 4 | Width used to represent the number of HBM pseudo-channels |
| MAX_AXI_PORT_NUM | 16 | Maximum number of HBM pseudo-channels |
| STACK_WIDTH | 1 | Number of HBM stacks |
| TXN_DATA_WIDTH | 512 | Data width of one AXI transaction |
| WBUFFER_ADDR_WIDTH | 6 | Write buffer address width |
| BURST_SIZE | 5 | HBM burst size in bytes. A value of 5 means 2 to the fifth power, or 32 bytes. |
| BURST_LENGTH | 4 | AXI transaction burst width |
| HBM_DATA_WIDTH | 256 | HBM read and write data width |
| PORT_RATE | "100G" | String specifying the router egress port rate. All egress ports currently use the same rate. Different rates per port are unsupported. The default is 100 Gbps. |

## Process

| Source file | Implementation | Behavioral simulation |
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

* ✅ Complete
* 🚧 In progress
* 🚫 Skipped

## Simulation

Simulation files are in the `sim/` directory and follow the `module_tb.sv` naming convention. They
are used for behavioral simulation of each module and can be run with the Vivado simulator or
another simulator.

To use Vivado, run the following command from the repository root.

```bash
make vivado
```

Run this command in a session with access to a graphical display. Once Vivado opens, follow the
standard behavioral simulation workflow.

## Switch Traffic Generator Configuration

Use the `Switch Traffic Generator` module to set each port’s packet rate and model different traffic patterns.

* The router has 8 input ports and 8 output ports by default.

* Egress ports support 100, 200, and 400 Gbps. The default is 100 Gbps. The aggregate rate across
  all egress ports must not exceed 1.6 Tbps.

* Ingress ports support 100, 200, 400, and 800 Gbps. The default is 100 Gbps. The aggregate rate
  across all ingress ports must not exceed 1.6 Tbps.

Ingress traffic supports three modes, `STABLE`, `ON-OFF`, and `CONGEST`.

* In `STABLE` mode, packets are sent continuously. Set the ingress and egress rates equal to model stable traffic.

* `CONGEST` mode models sustained congestion. Packets are sent continuously, so configure the
  ingress rate higher than the egress rate. The resulting congestion eventually causes AQM packet
  drops in the router.

* `ON-OFF` mode models burst traffic. The generator sends a configured number of packets during the
  ON interval, then stops during the OFF interval. Set the ingress rate higher than the egress rate,
  and set OFF to at least ON so the average burst bandwidth stays within the router capacity.

See `rtl/switch_traffic_generator.sv` for configuration details.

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

Set the parameters of the `input_port` module.

* `PORT_RATE` sets the port rate. Supported values are `100G`, `200G`, `400G`, and `800G`.

* `TYPE` sets the traffic mode. Supported values are `STABLE`, `ON-OFF`, and `CONGEST`.

* `ON` and `OFF` apply only to `ON-OFF` mode and specify packet counts. In the example, 600 means
  sending 600 packets, pausing for an interval of 600 packets, and then repeating. With a fixed
  packet size of 1.5 KB, this produces a 900 KB burst and about 450 KB of queue growth at 200G to
  100G.

> Two recommended checks are stable traffic on all eight ports and a single congested port at 400G
> to 100G. Observe the on-chip and off-chip forwarding paths and port line rate.

## Running

Run `make` from the repository root to synthesize and implement the design. This generates
`fpga/hb_switch.bit` and `fpga/hb_switch.ltx`.
After the build, run the following commands in order. Only the first step requires the FPGA to be connected.

```bash
bash run.sh
bash post-process.sh
bash plot.sh
```

| Script | Input and output |
|---|---|
| `run.sh` | Calls `hbswitch_dbg.tcl` to program the FPGA once per selected index and saves raw ILA captures as CSV files in `results/run/`. |
| `post-process.sh` | Merges captures from `results/run/` into `ila_raw.csv` and computes the available metrics in `results/default/`. |
| `plot.sh` | Reads processed CSV files from `results/default/` and plots the captured metrics. A full capture produces 43 PNGs with the current V3 map, 31 with V2, or 52 with the legacy map. |

All three scripts use the `results/` prefix. Capture selection requires `tclsh`. Post-processing and plotting require Python, pandas, and Matplotlib.
`post-process.sh -o` and `plot.sh -i` use the same data directory. The following commands use
`results/8_to_8_all_stable/`.

```bash
bash post-process.sh -o 8_to_8_all_stable
bash plot.sh -i 8_to_8_all_stable
```

Use `run.sh -o` and `post-process.sh -i` to give each experiment a dedicated raw
capture directory. The following example keeps the raw probes under
`results/scenario-2/bbm/run/` and the decoded tables under `results/scenario-2/bbm/`.

```bash
bash run.sh -o scenario-2/bbm/run --image-dir /path/to/images sram_usage dram_usage buffer_throughput
bash post-process.sh -i scenario-2/bbm/run -o scenario-2/bbm
```

Result paths that already include the `results/` prefix and absolute paths are accepted as
provided. The raw and decoded directories must differ. The scripts create them as needed.
`--image-dir` selects a directory containing both `hb_switch.bit` and `hb_switch.ltx`
and requires one hardware target with one XCU50 device. The script reads the
VIO instance name in the matching LTX file. `vio_stats_v3_i` selects `current`,
`vio_stats_v2_i` selects `v2`, and `vio_i` selects `legacy`. Shared signals keep
the same names and raw CSV filenames across layouts. For an unrecognized VIO
name, specify the layout with `--probe-map current|v2|legacy`.

**Each successful capture replaces the raw probe CSVs in its selected directory.**
Run `post-process.sh` after each capture. By default it replaces the decoded CSVs
and removes metrics for probes omitted from the new capture.

To publish only specific tables, pair each `-o` directory with a comma-separated
`-f` list of CSV filenames. The following command decodes the probes once and
writes the SRAM table to both destinations. It leaves other files untouched.

```bash
bash post-process.sh -i scenario-2/bbm/run \
  -o main/bbm -f sram_buffer_usage.csv,dram_buffer_usage.csv \
  -o comparison/bbm -f sram_buffer_usage.csv
```

All selected tables must be present in the capture. Use regular output files
and directories outside the raw capture directory.

Traffic mode is determined by the configuration in `switch_traffic_generator`. If ILA capture hangs,
check reset, `start_traffic`, and the modules' `running` signals.

To check timing, run the Tcl script from the `fpga/` directory. Start at the repository root.

```bash
cp time_report.tcl fpga
cd fpga
vivado -mode batch -source time_report.tcl
```

The script writes `falling_path.rpt` to the `fpga/` directory. It contains several worst-case paths.
A negative `Slack` indicates a timing violation.

### Selecting ILA captures

The current V3 design exposes 38 statistics probes. Each is registered once in
`hb_switch` before entering the 64-input multiplexer. Inputs 38–63 are tied to
zero. The ILA uses `start_traffic` directly as its trigger, independently of the
multiplexer. V3 and V2 have identical mappings at indices 0–20. V3 adds the
four measurements for each of ports 4–7 at indices 21–36.

The multiplexer uses two pipelined 8-to-1 stages. The first stage registers a
word from each group along with the group number. The second stage registers
the selected word and drives ILA probe 1 directly. The top-level `out_reg`
signal is now a wire, so the ILA sees the same sample latency and CSV name.

To check all 64 indices and the ILA sample timing without a board, run the
following from the FPGA repository root.

```bash
iverilog -g2012 -s multiplexer_tb -o /tmp/multiplexer_tb.vvp rtl/multiplexer.sv sim/multiplexer_tb.sv
vvp /tmp/multiplexer_tb.vvp
```

| Current V3 index | Measurement |
|---|---|
| 0 | Egress port transmission (`port_tx`) |
| 1 | Egress cell transmission (`cell_tx`) |
| 2 | SRAM occupancy (`sram_usage`) |
| 3 | DRAM occupancy (`dram_usage`) |
| 4 | Total packet drops (`total_dropped_pkt`) |
| `5 + 4p`, p = 0–7 | Port p SRAM queue length (`sram_voq_len_p`) |
| `6 + 4p`, p = 0–7 | Port p DRAM queue length (`dram_voq_len_p`) |
| `7 + 4p`, p = 0–7 | Port p total queue length (`voq_len_p`) |
| `8 + 4p`, p = 0–7 | Port p queue state (`voq_state_p`) |
| 37 | Eight buffer throughput counters decoded from handshake signals (`buffer_throughput`) |
| 38–63 | Tied to zero |

The V2 map has 22 probes. It uses the same indices 0–20 as V3 for the global
counters and ports 0–3, then puts `buffer_throughput` at index 21. Indices 22–63
are zero. The `legacy` map preserves the original indices. Inspect it with
`bash run.sh --probe-map legacy --list`.

To select a subset, pass signal names or decimal indices separated by spaces or
commas. Use `--list` to see available names and `--dry-run` to preview the indices.
Both work offline.

```bash
bash run.sh --list
bash run.sh --dry-run sram_usage dram_usage total_dropped_pkt
bash run.sh --probe-map current 2 3 4
bash post-process.sh -o memory
```

On the current design, removing `--dry-run` from the second command runs the
same three captures as the third command. Without an LTX file, offline queries
default to the current map. An explicit map that conflicts with a recognized LTX
file stops the capture.
The script passes each index once, in first-request order, to Vivado through
`-tclargs`. Each index starts a separate traffic run.

The example produces `sram_buffer_usage.csv`, `dram_buffer_usage.csv` and
`tm_dropped_pkts.csv` under `results/memory/`. DRAM read and write bandwidth require
`buffer_throughput` (index 37 on V3, 21 on V2, or 51 on legacy). Port throughput
requires both `port_tx` and `cell_tx`.

The Artifact runner requests only the probes needed for each figure and scenario.
For the baseline plots in scenarios 1 and 4, the migration marker uses the latest
of the first measured 0-to-1 VOQ state transitions across the selected queues.
The state change indicates congestion. The first completed DRAM transfer can occur
later. Scenario 1's `dt-2d2s` baseline needs only the states of ports 2 and 3.

## Custom Module

To add a custom module, create a source file under `rtl/`, for example `my_module.sv`, and add it to
`fpga/Makefile` as shown below.

```Makefile
SYN_FILES += rtl/my_module.sv
```

To simulate the module, place its testbench in `sim/` and name it `<module_name>_tb.sv`, for example
`my_module_tb.sv`. Then add it to `fpga/Makefile` as shown below.

```Makefile
SIM_FILES += sim/my_module_tb.sv
```

Then run the following command.

```bash
make vivado
```

This opens the Vivado GUI.

## TBD

- Check whether total DRAM reads and writes from `hbm_manager` match changes in `dram_voq_len`.
- Check whether port output volume matches changes in `sram_voq_len`.
- Check whether rank and step calculations are as expected.
