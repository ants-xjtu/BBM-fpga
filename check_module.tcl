########################################################################
# check_module_slr.tcl
#
# 功能：
# 1. 打开 Vivado 工程
# 2. 打开实现后的 design
# 3. 查看模块 / 层级所在的 SLR
#
# 使用方式：
# vivado -mode tcl -source check_module_slr.tcl
########################################################################

# =========================
# 用户需要修改的部分
# =========================

# Vivado 工程路径
set PROJ_PATH "./fpga/hb_switch.xpr"

# 实现 run 名称（一般是 impl_1）
set IMPL_RUN "impl_1"

# 要重点查看的模块（层级路径）
# 例如：top/u_user/my_module
set TARGET_MODULE "traffic_manager_i"
# 如果留空，则不单独检查
# set TARGET_MODULE ""

# =========================
# 打开工程 & 实现设计
# =========================

puts "===> Opening project: $PROJ_PATH"
open_project $PROJ_PATH

puts "===> Opening implemented design: $IMPL_RUN"
open_run $IMPL_RUN

# 确保是 implemented design
if {[current_design -quiet] eq ""} {
    puts "ERROR: No design is open. Make sure implementation is complete."
    exit
}

puts "===> Current design: [current_design]"

# =========================
# 工具函数：报告模块的 SLR 分布
# =========================

proc report_module_slr {module_path} {
    puts "--------------------------------------------------"
    puts "Module: $module_path"

    set cells [get_cells -hier $module_path]
    if {[llength $cells] == 0} {
        puts "  ERROR: Module not found or optimized away."
        return
    }
    puts "$cells"

    array set slr_count {}

    foreach c $cells {
        # set site [get_property SITE $c]
        # puts "$site"
        # if {$site eq ""} { continue }

        # set slr [get_property SLR [get_sites $site]]
        # incr slr_count($slr)

        report_property $c

        # get_property SLR [get_sites [get_property SITE $c]]
    }

    foreach slr [lsort [array names slr_count]] {
        puts "  $slr : $slr_count($slr) cells"
    }

    if {[llength [array names slr_count]] > 1} {
        puts "  WARNING: MODULE CROSSES MULTIPLE SLRs!"
    }
}

# =========================
# 1. 查看目标模块（如果指定）
# =========================

if {$TARGET_MODULE ne ""} {
    report_module_slr $TARGET_MODULE
}

# =========================
# 2. 扫描整个设计，找出跨 SLR 的模块
# =========================

# puts ""
# puts "===> Scanning design for cross-SLR modules..."

# set top_modules [get_cells -hierarchical -filter {IS_PRIMITIVE == 0}]

# foreach m $top_modules {
#     set leafs [get_cells -hierarchical -filter {IS_PRIMITIVE == 1} -of $m]
#     if {[llength $leafs] == 0} { continue }

#     set slrs {}
#     foreach l $leafs {
#         set site [get_property SITE $l]
#         if {$site eq ""} { continue }
#         lappend slrs [get_property SLR [get_sites $site]]
#     }

#     set slrs [lsort -unique $slrs]
#     if {[llength $slrs] > 1} {
#         puts "CROSS-SLR MODULE: $m -> $slrs"
#     }
# }

puts ""
puts "===> Done."
