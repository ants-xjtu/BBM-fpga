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

# Keep Vivado run products separate from the source checkout when requested.
VIVADO_RUN_DIR ?= $(CURDIR)/$(FPGA_TOP).runs
# Limit child runs for large HBM designs, while allowing an explicit override.
VIVADO_JOBS ?= 12

# 设置相关文件路径
SYN_FILES_REL = $(patsubst %, ../%, $(filter-out /% ./%,$(SYN_FILES))) $(filter /% ./%,$(SYN_FILES))
INC_FILES_REL = $(patsubst %, ../%, $(filter-out /% ./%,$(INC_FILES))) $(filter /% ./%,$(INC_FILES))
XCI_FILES_REL = $(patsubst %, ../%, $(filter-out /% ./%,$(XCI_FILES))) $(filter /% ./%,$(XCI_FILES))
IP_TCL_FILES_REL = $(patsubst %, ../%, $(filter-out /% ./%,$(IP_TCL_FILES))) $(filter /% ./%,$(IP_TCL_FILES))
CONFIG_TCL_FILES_REL = $(patsubst %, ../%, $(filter-out /% ./%,$(CONFIG_TCL_FILES))) $(filter /% ./%,$(CONFIG_TCL_FILES))

ifdef XDC_FILES
  XDC_FILES_REL = $(patsubst %, ../%, $(filter-out /% ./%,$(XDC_FILES))) $(filter /% ./%,$(XDC_FILES))
else
  XDC_FILES_REL = $(FPGA_TOP).xdc # 默认xdc文件名
endif

ifdef SIM_FILES
	SIM_FILES_REL = $(patsubst %, ../%, $(filter-out /% ./%,$(SIM_FILES))) $(filter /% ./%,$(SIM_FILES))
else 
	SIM_FILES_REL = 
endif

###################################################################
# Main Targets
#
# all: build everything
# clean: remove output files and project files
###################################################################

all: fpga

fpga: $(FPGA_TOP).bit

project: $(FPGA_TOP).xpr

vivado: $(FPGA_TOP).xpr
	vivado $(FPGA_TOP).xpr

synthesis: $(VIVADO_RUN_DIR)/synth_1/$(FPGA_TOP).dcp

implementation: $(VIVADO_RUN_DIR)/impl_1/$(FPGA_TOP)_routed.dcp

tmpclean::
	-rm -rf *.log *.jou *.cache *.gen *.hbs *.hw *.ip_user_files *.runs *.xpr *.html *.xml *.sim *.srcs *.str .Xil defines.v
	-rm -rf -- "$(VIVADO_RUN_DIR)"
	-rm -rf create_project.tcl update_config.tcl run_synth.tcl run_impl.tcl generate_bit.tcl

clean:: tmpclean
	-rm -rf *.bit program.tcl generate_mcs.tcl *.mcs *.prm flash.tcl

distclean:: clean
	-rm -rf rev

###################################################################
# Target implementations
###################################################################

# Vivado project file
# 生成create_project.tcl脚本，该脚本用于生成vivado项目文件，名字为$(FPGA_TOP).xpr
ifdef SIM_FILES
create_project.tcl: Makefile $(XCI_FILES_REL) $(IP_TCL_FILES_REL) 
	rm -rf defines.v														
	touch defines.v 														 										
	for x in $(DEFS); do echo '`define' $$x >> defines.v; done
	echo "create_project -force -part $(FPGA_PART) $(FPGA_TOP)" > $@
	echo "add_files -fileset sources_1 defines.v $(SYN_FILES_REL)" >> $@
	echo "add_files -fileset sim_1 $(SIM_FILES_REL)" >> $@
	echo "add_files -fileset constrs_1 $(XDC_FILES_REL)" >> $@
	for x in $(XCI_FILES_REL); do echo "import_ip $$x" >> $@; done
	for x in $(IP_TCL_FILES_REL); do echo "source $$x" >> $@; done
	for x in $(CONFIG_TCL_FILES_REL); do echo "source $$x" >> $@; done
	echo "set_property top $(FPGA_TOP) [get_filesets sources_1]" >> $@
else
create_project.tcl: Makefile $(XCI_FILES_REL) $(IP_TCL_FILES_REL) 
	rm -rf defines.v														
	touch defines.v 														 										
	for x in $(DEFS); do echo '`define' $$x >> defines.v; done
	echo "create_project -force -part $(FPGA_PART) $(FPGA_TOP)" > $@
	echo "add_files -fileset sources_1 defines.v $(SYN_FILES_REL)" >> $@
	echo "add_files -fileset constrs_1 $(XDC_FILES_REL)" >> $@
	for x in $(XCI_FILES_REL); do echo "import_ip $$x" >> $@; done
	for x in $(IP_TCL_FILES_REL); do echo "source $$x" >> $@; done
	for x in $(CONFIG_TCL_FILES_REL); do echo "source $$x" >> $@; done
	echo "set_property top $(FPGA_TOP) [get_filesets sources_1]" >> $@
endif

# 生成update_config.tcl脚本，用于vivado项目的配置
update_config.tcl: $(CONFIG_TCL_FILES_REL)
	echo "open_project -quiet $(FPGA_TOP).xpr" > $@
	for x in $(CONFIG_TCL_FILES_REL); do echo "source $$x" >> $@; done

# 生成$(FPGA_TOP).xpr文件，运行上述两个脚本
$(FPGA_TOP).xpr: create_project.tcl update_config.tcl
	vivado -nojournal -nolog -mode batch $(foreach x,$?,-source $x)

# synthesis run
# 执行综合流程，生成dcp文件
$(VIVADO_RUN_DIR)/synth_1/$(FPGA_TOP).dcp: $(FPGA_TOP).xpr $(SYN_FILES_REL) $(INC_FILES_REL) $(XDC_FILES_REL) $(CONFIG_TCL_FILES_REL)
	echo "open_project $(FPGA_TOP).xpr" > run_synth.tcl
	echo "reset_run synth_1" >> run_synth.tcl
	echo "launch_runs -dir {$(VIVADO_RUN_DIR)} -jobs $(VIVADO_JOBS) synth_1" >> run_synth.tcl
	echo "wait_on_run synth_1" >> run_synth.tcl
	vivado -nojournal -nolog -mode batch -source run_synth.tcl

# implementation run
# 执行实现流程，生成dcp文件
$(VIVADO_RUN_DIR)/impl_1/$(FPGA_TOP)_routed.dcp: $(VIVADO_RUN_DIR)/synth_1/$(FPGA_TOP).dcp
	echo "open_project $(FPGA_TOP).xpr" > run_impl.tcl
	echo "reset_run impl_1" >> run_impl.tcl
	echo "launch_runs -dir {$(VIVADO_RUN_DIR)} -jobs $(VIVADO_JOBS) impl_1" >> run_impl.tcl
	echo "wait_on_run impl_1" >> run_impl.tcl
	vivado -nojournal -nolog -mode batch -source run_impl.tcl

# bit file
# 生成bit文件，放入rev文件夹，自动维护历史版本
$(FPGA_TOP).bit: $(VIVADO_RUN_DIR)/impl_1/$(FPGA_TOP)_routed.dcp
	echo "open_project $(FPGA_TOP).xpr" > generate_bit.tcl
	echo "open_run impl_1" >> generate_bit.tcl
	echo "write_bitstream -force $(FPGA_TOP).bit" >> generate_bit.tcl
	echo "write_debug_probes -force $(FPGA_TOP).ltx " >> generate_bit.tcl
	vivado -nojournal -nolog -mode batch -source generate_bit.tcl
	mkdir -p rev
	EXT=bit; COUNT=100; \
	while [ -e rev/$(FPGA_TOP)_rev$$COUNT.$$EXT ]; \
	do COUNT=$$((COUNT+1)); done; \
	cp $@ rev/$(FPGA_TOP)_rev$$COUNT.$$EXT; \
	echo "Output: rev/$(FPGA_TOP)_rev$$COUNT.$$EXT";
