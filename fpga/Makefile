###################################################################
#
# Xilinx Vivado FPGA Makefile
#
# Copyright (c) 2016 Alex Forencich
#
###################################################################
#
# Parameters:
# FPGA_TOP - Top module name
# FPGA_FAMILY - FPGA family (e.g. VirtexUltrascale)
# FPGA_DEVICE - FPGA device (e.g. xcvu095-ffva2104-2-e)
# SYN_FILES - space-separated list of source files
# INC_FILES - space-separated list of include files
# XDC_FILES - space-separated list of timing constraint files
# XCI_FILES - space-separated list of IP XCI files
#
# Example:
#
# FPGA_TOP = fpga
# FPGA_FAMILY = VirtexUltrascale
# FPGA_DEVICE = xcvu095-ffva2104-2-e
# SYN_FILES = rtl/fpga.v
# XDC_FILES = fpga.xdc
# XCI_FILES = ip/pcspma.xci
# include ../common/vivado.mk
#
###################################################################

# FPGA settings
FPGA_PART = xcu50-fsvh2104-2-e
FPGA_TOP = hb_switch
FPGA_ARCH = virtexuplus

# Files for synthesis
SYN_FILES = rtl/buffer_manager.sv
SYN_FILES += rtl/congestion_manager.sv
SYN_FILES += fpga/bbm_step.mem
SYN_FILES += rtl/dram_bucket_list.sv
SYN_FILES += rtl/dram_bucket_ref_cnt.sv
SYN_FILES += rtl/dram_cell_arbitrator.sv
SYN_FILES += rtl/dram_control_unit.sv
SYN_FILES += rtl/dram_dequeue.sv
SYN_FILES += rtl/dram_enqueue.sv
SYN_FILES += rtl/dram_load_balance.sv
SYN_FILES += rtl/dram_packet_buffer.sv
SYN_FILES += rtl/dram_queue_manager.sv
SYN_FILES += rtl/fwft_fifo.sv
SYN_FILES += rtl/hb_switch.sv
SYN_FILES += rtl/hbm_manager.sv
# SYN_FILES += rtl/hbm_top.sv
SYN_FILES += rtl/hbm_traffic_generator.sv
SYN_FILES += rtl/integration.sv
SYN_FILES += rtl/on_chip_buffer.sv
SYN_FILES += rtl/port_tx_credit_scheduler.sv
SYN_FILES += rtl/port_tx_dequeue.sv
SYN_FILES += rtl/port_tx_queue_manager.sv
SYN_FILES += rtl/port_tx_scheduler.sv
SYN_FILES += rtl/prbs.sv
SYN_FILES += rtl/prefetch_buffer_enqueue.sv
SYN_FILES += rtl/prefetch_buffer_manager.sv
SYN_FILES += rtl/prefetch_buffer.sv
SYN_FILES += rtl/queue_manager.sv
SYN_FILES += rtl/read_first_scheduler.sv
SYN_FILES += rtl/req2axi.sv
SYN_FILES += rtl/segmentation.sv
SYN_FILES += rtl/split_request.sv
SYN_FILES += rtl/sram_cell_arbitrator.sv
SYN_FILES += rtl/sram_data_distribution.sv
SYN_FILES += rtl/sram_dequeue_scheduler.sv
SYN_FILES += rtl/sram_dequeue.sv
SYN_FILES += rtl/sram_enqueue.sv
SYN_FILES += rtl/sram_packet_buffer.sv
SYN_FILES += rtl/sram_queue_manager.sv
SYN_FILES += rtl/sram_to_dram_credit_scheduler.sv
SYN_FILES += rtl/sram_to_dram_dequeue.sv
SYN_FILES += rtl/switch_top_hybrid.sv
SYN_FILES += rtl/switch_traffic_generator.sv
SYN_FILES += rtl/traffic_manager.sv
SYN_FILES += rtl/wbuffer.sv
SYN_FILES += rtl/wr_engine.sv
SYN_FILES += rtl/input_port.sv
SYN_FILES += rtl/sram_manager.sv
SYN_FILES += rtl/hybrid_buffer_interface.sv
SYN_FILES += rtl/multiplexer.sv
SYN_FILES += rtl/unified_queue_manager.sv
SYN_FILES += rtl/pifo.sv
SYN_FILES += rtl/fwft_pifo.sv
SYN_FILES += rtl/check_cache.sv
SYN_FILES += rtl/wbuffer_tag.sv
SYN_FILES += rtl/dram_bucket_meta.sv

# XDC files
XDC_FILES = fpga_au50.xdc

# IP
IP_TCL_FILES = ip/global_addr_mem.tcl
IP_TCL_FILES += ip/global_cell_mem.tcl
IP_TCL_FILES += ip/dram_bucket_mem.tcl
IP_TCL_FILES += ip/dram_bucket_ref_cnt_mem.tcl
IP_TCL_FILES += ip/prefetch_addr_mem.tcl
IP_TCL_FILES += ip/prefetch_cell_mem.tcl
IP_TCL_FILES += ip/wbuffer_data_mem.tcl
IP_TCL_FILES += ip/vio_0.tcl
IP_TCL_FILES += ip/ila_hbm.tcl
IP_TCL_FILES += ip/ila_congest.tcl
IP_TCL_FILES += ip/ila_dram_voq_len.tcl
IP_TCL_FILES += ip/ila_sram_voq_len.tcl
IP_TCL_FILES += ip/ila_voq_state.tcl
IP_TCL_FILES += ip/ila_voq_len.tcl
IP_TCL_FILES += ip/ila_dropped_pkt.tcl
IP_TCL_FILES += ip/ila_hbm_manager.tcl
IP_TCL_FILES += ip/hbm_0.tcl
IP_TCL_FILES += ip/wbuffer_tag_mem.tcl
IP_TCL_FILES += ip/dram_bucket_meta_mem.tcl

# Simulation
SIM_FILES += sim/traffic_manager_tb.sv
SIM_FILES += sim/buffer_manager_tb.sv
SIM_FILES += sim/sram_packet_buffer_tb.sv
SIM_FILES += sim/sram_enqueue_tb.sv
SIM_FILES += sim/sram_dequeue_tb.sv
SIM_FILES += sim/sram_dequeue_scheduler_tb.sv
SIM_FILES += sim/sram_data_distribution_tb.sv
SIM_FILES += sim/dram_packet_buffer_tb.sv
SIM_FILES += sim/dram_enqueue_tb.sv
SIM_FILES += sim/dram_dequeue_tb.sv
SIM_FILES += sim/sram_cell_arbitrator_tb.sv
SIM_FILES += sim/dram_cell_arbitrator_tb.sv
SIM_FILES += sim/on_chip_buffer_tb.sv
SIM_FILES += sim/dram_bucket_list_tb.sv
SIM_FILES += sim/dram_bucket_ref_cnt_tb.sv
SIM_FILES += sim/dram_load_balance_tb.sv
SIM_FILES += sim/dram_control_unit_tb.sv
SIM_FILES += sim/integration_N_1_tb.sv
SIM_FILES += sim/integration_N_4_tb.sv
SIM_FILES += sim/prefetch_buffer_tb.sv
SIM_FILES += sim/port_tx_dequeue_tb.sv
SIM_FILES += sim/prefetch_buffer_manager_tb.sv
SIM_FILES += sim/prefetch_buffer_enqueue_tb.sv
SIM_FILES += sim/port_tx_queue_manager_tb.sv
SIM_FILES += sim/port_tx_scheduler_tb.sv
SIM_FILES += sim/queue_manager_tb.sv
SIM_FILES += sim/sram_queue_manager_tb.sv
SIM_FILES += sim/dram_queue_manager_tb.sv
SIM_FILES += sim/sram_to_dram_credit_scheduler_tb.sv
SIM_FILES += sim/port_tx_credit_scheduler_tb.sv
SIM_FILES += sim/sram_to_dram_dequeue_tb.sv
SIM_FILES += sim/read_first_scheduler_tb.sv
SIM_FILES += sim/req2axi_tb.sv
SIM_FILES += sim/segmentation_N_1_tb.sv
SIM_FILES += sim/segmentation_N_4_tb.sv
SIM_FILES += sim/split_request_tb.sv
SIM_FILES += sim/congestion_manager_tb.sv
SIM_FILES += sim/bbm_step_lut_tb.sv
SIM_FILES += sim/bbm_dt_evict_table_tb.sv
SIM_FILES += sim/wbuffer_tb.sv
SIM_FILES += sim/wr_engine_tb.sv
SIM_FILES += sim/fwft_fifo_tb.sv
SIM_FILES += sim/prbs_tb.sv
SIM_FILES += sim/input_port_tb.sv
SIM_FILES += sim/switch_traffic_generator_tb.sv
SIM_FILES += sim/multiplexer_tb.sv
SIM_FILES += sim/switch_traffic_generator_random_tb.sv
SIM_FILES += sim/sram_manager_tb.sv
SIM_FILES += sim/hybrid_buffer_interface_tb.sv
SIM_FILES += sim/check_cache_tb.sv
SIM_FILES += sim/wbuffer_tag_tb.sv
SIM_FILES += sim/dram_bucket_meta_tb.sv
SIM_FILES += sim/fwft_pifo_tb.sv
SIM_FILES += sim/pifo_tb.sv

# Configuration
CONFIG_TCL_FILES = config.tcl

include ../common/vivado.mk

bbm_step.mem: ../scripts/generate_inverse.py
	python3 ../scripts/generate_inverse.py

$(CREATE_PROJECT_TCL): bbm_step.mem

program: $(BIT_FILE)
	mkdir -p "$(BUILD_DIR)"
	echo "open_hw_manager" > "$(PROGRAM_TCL)"
	echo "connect_hw_server" >> "$(PROGRAM_TCL)"
	echo "open_hw_target" >> "$(PROGRAM_TCL)"
	echo "current_hw_device [lindex [get_hw_devices] 0]" >> "$(PROGRAM_TCL)"
	echo "refresh_hw_device -update_hw_probes false [current_hw_device]" >> "$(PROGRAM_TCL)"
	echo "set_property PROGRAM.FILE {$(BIT_FILE)} [current_hw_device]" >> "$(PROGRAM_TCL)"
	echo "program_hw_devices [current_hw_device]" >> "$(PROGRAM_TCL)"
	echo "exit" >> "$(PROGRAM_TCL)"
	cd "$(BUILD_DIR)" && vivado -nojournal -nolog -mode batch -source "$(PROGRAM_TCL)"

$(MCS_FILE) $(PRM_FILE): $(BIT_FILE)
	mkdir -p "$(BUILD_DIR)"
	echo "write_cfgmem -force -format mcs -size 128 -interface SPIx4 -loadbit {up 0x01002000 $(BIT_FILE)} -checksum -file $(MCS_FILE)" > "$(GENERATE_MCS_TCL)"
	echo "exit" >> "$(GENERATE_MCS_TCL)"
	cd "$(BUILD_DIR)" && vivado -nojournal -nolog -mode batch -source "$(GENERATE_MCS_TCL)"

flash: $(MCS_FILE) $(PRM_FILE)
	mkdir -p "$(BUILD_DIR)"
	echo "open_hw_manager" > "$(FLASH_TCL)"
	echo "connect_hw_server" >> "$(FLASH_TCL)"
	echo "open_hw_target" >> "$(FLASH_TCL)"
	echo "current_hw_device [lindex [get_hw_devices] 0]" >> "$(FLASH_TCL)"
	echo "refresh_hw_device -update_hw_probes false [current_hw_device]" >> "$(FLASH_TCL)"
	echo "create_hw_cfgmem -hw_device [current_hw_device] [lindex [get_cfgmem_parts {mt25qu01g-spi-x1_x2_x4}] 0]" >> "$(FLASH_TCL)"
	echo "current_hw_cfgmem -hw_device [current_hw_device] [get_property PROGRAM.HW_CFGMEM [current_hw_device]]" >> "$(FLASH_TCL)"
	echo "set_property PROGRAM.FILES [list {$(MCS_FILE)}] [current_hw_cfgmem]" >> "$(FLASH_TCL)"
	echo "set_property PROGRAM.PRM_FILES [list {$(PRM_FILE)}] [current_hw_cfgmem]" >> "$(FLASH_TCL)"
	echo "set_property PROGRAM.ERASE 1 [current_hw_cfgmem]" >> "$(FLASH_TCL)"
	echo "set_property PROGRAM.CFG_PROGRAM 1 [current_hw_cfgmem]" >> "$(FLASH_TCL)"
	echo "set_property PROGRAM.VERIFY 1 [current_hw_cfgmem]" >> "$(FLASH_TCL)"
	echo "set_property PROGRAM.CHECKSUM 0 [current_hw_cfgmem]" >> "$(FLASH_TCL)"
	echo "set_property PROGRAM.ADDRESS_RANGE {use_file} [current_hw_cfgmem]" >> "$(FLASH_TCL)"
	echo "set_property PROGRAM.UNUSED_PIN_TERMINATION {pull-none} [current_hw_cfgmem]" >> "$(FLASH_TCL)"
	echo "create_hw_bitstream -hw_device [current_hw_device] [get_property PROGRAM.HW_CFGMEM_BITFILE [current_hw_cfgmem]]" >> "$(FLASH_TCL)"
	echo "program_hw_devices [current_hw_device]" >> "$(FLASH_TCL)"
	echo "refresh_hw_device [current_hw_device]" >> "$(FLASH_TCL)"
	echo "program_hw_cfgmem -hw_cfgmem [current_hw_cfgmem]" >> "$(FLASH_TCL)"
	echo "boot_hw_device [current_hw_device]" >> "$(FLASH_TCL)"
	echo "exit" >> "$(FLASH_TCL)"
	cd "$(BUILD_DIR)" && vivado -nojournal -nolog -mode batch -source "$(FLASH_TCL)"
