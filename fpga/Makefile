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
SYN_FILES = rtl/hb_switch.sv
SYN_FILES += rtl/admission.sv
SYN_FILES += rtl/cell_arbitrator.sv
SYN_FILES += rtl/egress_pipeline.sv
# SYN_FILES += rtl/global_pd_fifo.sv
SYN_FILES += rtl/global_shared_mem.sv
SYN_FILES += rtl/hbm_bucket_list.sv
SYN_FILES += rtl/hbm_control_unit.sv
SYN_FILES += rtl/hbm_interface.sv
SYN_FILES += rtl/hbm_mmu.sv
# SYN_FILES += rtl/hbm_read_data_fifo.sv
# SYN_FILES += rtl/hbm_read_meta_fifo.sv
# SYN_FILES += rtl/hbm_read_req_fifo.sv
# SYN_FILES += rtl/hbm_write_req_fifo.sv
SYN_FILES += rtl/integration.sv
SYN_FILES += rtl/pd_arbitrator.sv
SYN_FILES += rtl/pd_id_list.sv
SYN_FILES += rtl/prefetch_buffer.sv
# SYN_FILES += rtl/prefetch_pd_fifo.sv
SYN_FILES += rtl/prefetch_request.sv
SYN_FILES += rtl/prefetch_shared_mem.sv
SYN_FILES += rtl/queuing_system.sv
SYN_FILES += rtl/read_first_scheduler.sv
SYN_FILES += rtl/req2axi.sv
SYN_FILES += rtl/segmentation.sv
# SYN_FILES += rtl/sram_read_data_fifo.sv
SYN_FILES += rtl/statistics.sv
SYN_FILES += rtl/switch_core.sv
SYN_FILES += rtl/switch_top_hybrid_interleave.sv
SYN_FILES += rtl/switch_top_sram.sv
SYN_FILES += rtl/switch_traffic_generator.sv
# SYN_FILES += rtl/wbuffer_read_req_fifo.sv
SYN_FILES += rtl/wbuffer.sv
SYN_FILES += rtl/wr_engine.sv
SYN_FILES += rtl/fwft_fifo.sv
SYN_FILES += rtl/prbs.sv
SYN_FILES += rtl/hbm_traffic_generator.sv
SYN_FILES += rtl/rr.sv

# XDC files
XDC_FILES = fpga_au50.xdc

# IP
# IP_TCL_FILES = ip/global_addr_mem.tcl
# IP_TCL_FILES += ip/global_cell_mem.tcl
# IP_TCL_FILES += ip/global_pd_mem.tcl
# IP_TCL_FILES += ip/hbm_addr_mem.tcl
# IP_TCL_FILES += ip/hbm_read_data_mem.tcl
# IP_TCL_FILES += ip/hbm_read_meta_mem.tcl
# IP_TCL_FILES += ip/hbm_read_req_mem.tcl
# IP_TCL_FILES += ip/hbm_write_req_mem.tcl
# IP_TCL_FILES += ip/pd_id_mem.tcl
# IP_TCL_FILES += ip/prefetch_addr_mem.tcl
# IP_TCL_FILES += ip/prefetch_cell_mem.tcl
# IP_TCL_FILES += ip/prefetch_pd_mem.tcl
# IP_TCL_FILES += ip/sram_read_data_mem.tcl
# IP_TCL_FILES += ip/wbuffer_addr_mem.tcl
# IP_TCL_FILES += ip/wbuffer_data_mem.tcl
# IP_TCL_FILES += ip/wbuffer_read_req_mem.tcl
# IP_TCL_FILES += ip/ila_global_queue_info.tcl
# IP_TCL_FILES += ip/ila_pd_num.tcl
# IP_TCL_FILES += ip/ila_port.tcl
# IP_TCL_FILES += ip/vio_0.tcl
# IP_TCL_FILES += ip/ila_0.tcl
# IP_TCL_FILES += ip/hbm_0.tcl
IP_TCL_FILES += ip/axis_interconnect_0.tcl

# Simulation
SIM_FILES = sim/admission_C_4_tb.sv
SIM_FILES += sim/cell_arbitrator_tb.sv
SIM_FILES += sim/egp_C_4_P_4_tb.sv
# SIM_FILES += sim/global_pd_fifo_tb.sv
SIM_FILES += sim/global_shared_mem_tb.sv
SIM_FILES += sim/hbm_bucket_list_tb.sv
SIM_FILES += sim/hbm_control_unit_tb.sv
SIM_FILES += sim/hbm_mmu_tb.sv
# SIM_FILES += sim/hbm_read_data_fifo_tb.sv
# SIM_FILES += sim/hbm_read_meta_fifo_tb.sv
# SIM_FILES += sim/hbm_read_req_fifo_tb.sv
# SIM_FILES += sim/hbm_write_req_fifo_tb.sv
SIM_FILES += sim/integration_N_1_tb.sv
SIM_FILES += sim/integration_N_4_tb.sv
SIM_FILES += sim/pd_arbitrator_tb.sv
SIM_FILES += sim/pd_id_list_tb.sv
SIM_FILES += sim/prefetch_buffer_tb.sv
# SIM_FILES += sim/prefetch_pd_fifo_tb.sv
SIM_FILES += sim/prefetch_request_C_4_tb.sv
SIM_FILES += sim/prefetch_shared_mem_tb.sv
SIM_FILES += sim/queuing_system_tb.sv
SIM_FILES += sim/read_first_scheduler_tb.sv
SIM_FILES += sim/req2axi_tb.sv
SIM_FILES += sim/segmentation_N_1_tb.sv
SIM_FILES += sim/segmentation_N_4_tb.sv
# SIM_FILES += sim/sram_read_data_fifo_tb.sv
SIM_FILES += sim/statistics_tb.sv
SIM_FILES += sim/switch_core_tb.sv
# SIM_FILES += sim/wbuffer_read_req_fifo_tb.sv
SIM_FILES += sim/wbuffer_tb.sv
SIM_FILES += sim/wr_engine_tb.sv
SIM_FILES += sim/fwft_fifo_tb.sv
SIM_FILES += sim/prbs_tb.sv
SIM_FILES += sim/axis_interconnect_tb.sv
SIM_FILES += sim/rr_tb.sv

# Configuration
CONFIG_TCL_FILES = config.tcl

include ../common/vivado.mk

program: $(FPGA_TOP).bit
	echo "open_hw_manager" > program.tcl
	echo "connect_hw_server" >> program.tcl
	echo "open_hw_target" >> program.tcl
	echo "current_hw_device [lindex [get_hw_devices] 0]" >> program.tcl
	echo "refresh_hw_device -update_hw_probes false [current_hw_device]" >> program.tcl
	echo "set_property PROGRAM.FILE {$(FPGA_TOP).bit} [current_hw_device]" >> program.tcl
	echo "program_hw_devices [current_hw_device]" >> program.tcl
	echo "exit" >> program.tcl
	vivado -nojournal -nolog -mode batch -source program.tcl

%.mcs %.prm: %.bit
	echo "write_cfgmem -force -format mcs -size 128 -interface SPIx4 -loadbit {up 0x01002000 $*.bit} -checksum -file $*.mcs" > generate_mcs.tcl
	echo "exit" >> generate_mcs.tcl
	vivado -nojournal -nolog -mode batch -source generate_mcs.tcl
	mkdir -p rev
	COUNT=100; \
	while [ -e rev/$*_rev$$COUNT.bit ]; \
	do COUNT=$$((COUNT+1)); done; \
	COUNT=$$((COUNT-1)); \
	for x in .mcs .prm; \
	do cp $*$$x rev/$*_rev$$COUNT$$x; \
	echo "Output: rev/$*_rev$$COUNT$$x"; done;

flash: $(FPGA_TOP).mcs $(FPGA_TOP).prm
	echo "open_hw_manager" > flash.tcl
	echo "connect_hw_server" >> flash.tcl
	echo "open_hw_target" >> flash.tcl
	echo "current_hw_device [lindex [get_hw_devices] 0]" >> flash.tcl
	echo "refresh_hw_device -update_hw_probes false [current_hw_device]" >> flash.tcl
	echo "create_hw_cfgmem -hw_device [current_hw_device] [lindex [get_cfgmem_parts {mt25qu01g-spi-x1_x2_x4}] 0]" >> flash.tcl
	echo "current_hw_cfgmem -hw_device [current_hw_device] [get_property PROGRAM.HW_CFGMEM [current_hw_device]]" >> flash.tcl
	echo "set_property PROGRAM.FILES [list \"$(FPGA_TOP).mcs\"] [current_hw_cfgmem]" >> flash.tcl
	echo "set_property PROGRAM.PRM_FILES [list \"$(FPGA_TOP).prm\"] [current_hw_cfgmem]" >> flash.tcl
	echo "set_property PROGRAM.ERASE 1 [current_hw_cfgmem]" >> flash.tcl
	echo "set_property PROGRAM.CFG_PROGRAM 1 [current_hw_cfgmem]" >> flash.tcl
	echo "set_property PROGRAM.VERIFY 1 [current_hw_cfgmem]" >> flash.tcl
	echo "set_property PROGRAM.CHECKSUM 0 [current_hw_cfgmem]" >> flash.tcl
	echo "set_property PROGRAM.ADDRESS_RANGE {use_file} [current_hw_cfgmem]" >> flash.tcl
	echo "set_property PROGRAM.UNUSED_PIN_TERMINATION {pull-none} [current_hw_cfgmem]" >> flash.tcl
	echo "create_hw_bitstream -hw_device [current_hw_device] [get_property PROGRAM.HW_CFGMEM_BITFILE [current_hw_device]]" >> flash.tcl
	echo "program_hw_devices [current_hw_device]" >> flash.tcl
	echo "refresh_hw_device [current_hw_device]" >> flash.tcl
	echo "program_hw_cfgmem -hw_cfgmem [current_hw_cfgmem]" >> flash.tcl
	echo "boot_hw_device [current_hw_device]" >> flash.tcl
	echo "exit" >> flash.tcl
	vivado -nojournal -nolog -mode batch -source flash.tcl