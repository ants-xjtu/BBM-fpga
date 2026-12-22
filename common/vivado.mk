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

# phony targets
.PHONY: fpga vivado tmpclean clean distclean test all

# prevent make from deleting intermediate files and reports
# 保护中间文件不被删除，因为vivado项目中的中间文件生成非常耗时
.PRECIOUS: %.xpr %.bit %.mcs %.prm
# 不要自动删除中间文件
.SECONDARY:

CONFIG ?= config.mk
-include ../$(CONFIG)

# Keep all generated Vivado products below the source checkout's build tree.
# BUILD_SUBDIR is interpreted relative to BUILD_ROOT. BUILD_DIR may be an
# absolute path for callers that need a separate workspace.
SOURCE_ROOT ?= $(abspath ..)
BUILD_ROOT ?= $(SOURCE_ROOT)/build
override BUILD_ROOT := $(abspath $(BUILD_ROOT))

ifneq ($(strip $(BUILD_DIR)),)
  ifeq ($(filter /%,$(BUILD_DIR)),)
    override BUILD_DIR := $(BUILD_ROOT)/$(BUILD_DIR)
  endif
else
  override BUILD_DIR := $(BUILD_ROOT)/$(BUILD_SUBDIR)
endif
override BUILD_DIR := $(abspath $(BUILD_DIR))

override VIVADO_RUN_DIR := $(BUILD_DIR)/$(FPGA_TOP).runs
# Vivado 2025.1 is unstable with higher parallelism for this design.
VIVADO_JOBS ?= 4

PROJECT_BASE = $(BUILD_DIR)/$(FPGA_TOP)
PROJECT_FILE = $(PROJECT_BASE).xpr
DEFINES_FILE = $(BUILD_DIR)/defines.v
CREATE_PROJECT_TCL = $(BUILD_DIR)/create_project.tcl
UPDATE_CONFIG_TCL = $(BUILD_DIR)/update_config.tcl
RUN_SYNTH_TCL = $(BUILD_DIR)/run_synth.tcl
RUN_IMPL_TCL = $(BUILD_DIR)/run_impl.tcl
GENERATE_BIT_TCL = $(BUILD_DIR)/generate_bit.tcl
PROGRAM_TCL = $(BUILD_DIR)/program.tcl
GENERATE_MCS_TCL = $(BUILD_DIR)/generate_mcs.tcl
FLASH_TCL = $(BUILD_DIR)/flash.tcl
BIT_FILE = $(BUILD_DIR)/$(FPGA_TOP).bit
LTX_FILE = $(BUILD_DIR)/$(FPGA_TOP).ltx
MCS_FILE = $(BUILD_DIR)/$(FPGA_TOP).mcs
PRM_FILE = $(BUILD_DIR)/$(FPGA_TOP).prm

resolve_source = $(if $(filter /%,$1),$1,$(SOURCE_ROOT)/$1)
SYN_FILES_ABS = $(foreach file,$(SYN_FILES),$(call resolve_source,$(file)))
INC_FILES_ABS = $(foreach file,$(INC_FILES),$(call resolve_source,$(file)))
XCI_FILES_ABS = $(foreach file,$(XCI_FILES),$(call resolve_source,$(file)))
IP_TCL_FILES_ABS = $(foreach file,$(IP_TCL_FILES),$(call resolve_source,$(file)))
CONFIG_TCL_FILES_ABS = $(foreach file,$(CONFIG_TCL_FILES),$(call resolve_source,$(file)))

ifdef XDC_FILES
  XDC_FILES_ABS = $(foreach file,$(XDC_FILES),$(call resolve_source,$(file)))
else
  XDC_FILES_ABS = $(call resolve_source,$(FPGA_TOP).xdc)
endif

ifdef SIM_FILES
	SIM_FILES_ABS = $(foreach file,$(SIM_FILES),$(call resolve_source,$(file)))
else
	SIM_FILES_ABS =
endif

###################################################################
# Main Targets
#
# all: build everything
# clean: remove output files and project files
###################################################################

all: fpga

fpga: $(BIT_FILE)

project: $(PROJECT_FILE)

vivado: $(PROJECT_FILE)
	cd "$(BUILD_DIR)" && vivado "$(PROJECT_FILE)"

synthesis: $(VIVADO_RUN_DIR)/synth_1/$(FPGA_TOP).dcp

implementation: $(VIVADO_RUN_DIR)/impl_1/$(FPGA_TOP)_routed.dcp

tmpclean::
	-rm -rf -- "$(BUILD_DIR)"

clean:: tmpclean

distclean:: clean

###################################################################
# Target implementations
###################################################################

# Vivado project file
# 生成create_project.tcl脚本，该脚本用于生成vivado项目文件，名字为$(FPGA_TOP).xpr
$(DEFINES_FILE):
	mkdir -p "$(@D)"
	: > "$@"
	for x in $(DEFS); do echo '`define' $$x >> "$@"; done

ifdef SIM_FILES
$(CREATE_PROJECT_TCL): $(DEFINES_FILE) $(XCI_FILES_ABS) $(IP_TCL_FILES_ABS) $(CONFIG_TCL_FILES_ABS) $(SIM_FILES_ABS)
	mkdir -p "$(@D)"
	echo "create_project -force -part $(FPGA_PART) {$(PROJECT_BASE)}" > "$@"
	echo "add_files -fileset sources_1 {$(DEFINES_FILE) $(SYN_FILES_ABS)}" >> "$@"
	echo "add_files -fileset sim_1 {$(SIM_FILES_ABS)}" >> "$@"
	echo "add_files -fileset constrs_1 {$(XDC_FILES_ABS)}" >> "$@"
	for x in $(XCI_FILES_ABS); do echo "import_ip {$$x}" >> "$@"; done
	for x in $(IP_TCL_FILES_ABS); do echo "source {$$x}" >> "$@"; done
	for x in $(CONFIG_TCL_FILES_ABS); do echo "source {$$x}" >> "$@"; done
	echo "set_property top $(FPGA_TOP) [get_filesets sources_1]" >> "$@"
else
$(CREATE_PROJECT_TCL): $(DEFINES_FILE) $(XCI_FILES_ABS) $(IP_TCL_FILES_ABS) $(CONFIG_TCL_FILES_ABS)
	mkdir -p "$(@D)"
	echo "create_project -force -part $(FPGA_PART) {$(PROJECT_BASE)}" > "$@"
	echo "add_files -fileset sources_1 {$(DEFINES_FILE) $(SYN_FILES_ABS)}" >> "$@"
	echo "add_files -fileset constrs_1 {$(XDC_FILES_ABS)}" >> "$@"
	for x in $(XCI_FILES_ABS); do echo "import_ip {$$x}" >> "$@"; done
	for x in $(IP_TCL_FILES_ABS); do echo "source {$$x}" >> "$@"; done
	for x in $(CONFIG_TCL_FILES_ABS); do echo "source {$$x}" >> "$@"; done
	echo "set_property top $(FPGA_TOP) [get_filesets sources_1]" >> "$@"
endif

# 生成update_config.tcl脚本，用于vivado项目的配置
$(UPDATE_CONFIG_TCL): $(CONFIG_TCL_FILES_ABS)
	mkdir -p "$(@D)"
	echo "open_project -quiet {$(PROJECT_FILE)}" > "$@"
	for x in $(CONFIG_TCL_FILES_ABS); do echo "source {$$x}" >> "$@"; done

# 生成$(FPGA_TOP).xpr文件，运行上述两个脚本
$(PROJECT_FILE): $(CREATE_PROJECT_TCL) $(UPDATE_CONFIG_TCL)
	cd "$(BUILD_DIR)" && vivado -nojournal -nolog -mode batch $(foreach x,$?,-source "$x")

# synthesis run
# 执行综合流程，生成dcp文件
$(RUN_SYNTH_TCL): $(PROJECT_FILE) $(SYN_FILES_ABS) $(INC_FILES_ABS) $(XDC_FILES_ABS) $(CONFIG_TCL_FILES_ABS)
	mkdir -p "$(@D)"
	echo "open_project {$(PROJECT_FILE)}" > "$@"
	echo "reset_run synth_1" >> "$@"
	echo "launch_runs -dir {$(VIVADO_RUN_DIR)} -jobs $(VIVADO_JOBS) synth_1" >> "$@"
	echo "wait_on_run synth_1" >> "$@"

$(VIVADO_RUN_DIR)/synth_1/$(FPGA_TOP).dcp: $(RUN_SYNTH_TCL)
	cd "$(BUILD_DIR)" && vivado -nojournal -nolog -mode batch -source "$(RUN_SYNTH_TCL)"

# implementation run
# 执行实现流程，生成dcp文件
$(RUN_IMPL_TCL): $(PROJECT_FILE) $(VIVADO_RUN_DIR)/synth_1/$(FPGA_TOP).dcp
	mkdir -p "$(@D)"
	echo "open_project {$(PROJECT_FILE)}" > "$@"
	echo "reset_run impl_1" >> "$@"
	echo "launch_runs -dir {$(VIVADO_RUN_DIR)} -jobs $(VIVADO_JOBS) impl_1" >> "$@"
	echo "wait_on_run impl_1" >> "$@"

$(VIVADO_RUN_DIR)/impl_1/$(FPGA_TOP)_routed.dcp: $(RUN_IMPL_TCL)
	cd "$(BUILD_DIR)" && vivado -nojournal -nolog -mode batch -source "$(RUN_IMPL_TCL)"

# bit file
# 生成bit文件，放入rev文件夹，自动维护历史版本
$(GENERATE_BIT_TCL): $(PROJECT_FILE) $(VIVADO_RUN_DIR)/impl_1/$(FPGA_TOP)_routed.dcp
	mkdir -p "$(@D)"
	echo "open_project {$(PROJECT_FILE)}" > "$@"
	echo "open_run impl_1" >> "$@"
	echo "write_bitstream -force {$(BIT_FILE)}" >> "$@"
	echo "write_debug_probes -force {$(LTX_FILE)}" >> "$@"

$(BIT_FILE): $(GENERATE_BIT_TCL)
	cd "$(BUILD_DIR)" && vivado -nojournal -nolog -mode batch -source "$(GENERATE_BIT_TCL)"
