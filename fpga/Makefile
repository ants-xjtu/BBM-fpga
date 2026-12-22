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
