# 获取当前时间戳，用于创建唯一的报告目录
set timestamp [clock format [clock seconds] -format "%Y%m%d_%H%M%S"]

# 定义报告输出目录
set REPORTS_DIR "./timing_reports_${timestamp}"

# 打印脚本开始信息
puts "\n"
puts "======================================================================"
puts "  开始执行自动化时序分析脚本"
puts "  报告将保存在: $REPORTS_DIR"
puts "======================================================================"

# 创建报告目录
if { [file isdirectory $REPORTS_DIR] } {
    puts "INFO: 报告目录已存在。"
} else {
    file mkdir $REPORTS_DIR
    puts "INFO: 已成功创建报告目录: $REPORTS_DIR"
}

# ###############################################################################
# 3. 加载设计并运行分析 (Load Design & Run Analysis)
# ###############################################################################

set PROJECT_NAME hb_switch
set IMPL_RUN_NAME impl_1
set TOP_MODULE_NAME hb_switch

# 构建设计检查点(DCP)文件的路径
set dcp_file "./${PROJECT_NAME}.runs/${IMPL_RUN_NAME}/${TOP_MODULE_NAME}_routed.dcp"

# --- 关键检查: 确认DCP文件是否存在 ---
if { ![file exists $dcp_file] } {
    puts "ERROR: 无法找到已实现的DCP文件!"
    puts "ERROR: 请检查路径: $dcp_file"
    return -code error
}

# 打开已实现的设计
puts "\nINFO: 正在打开已实现的设计检查点 (DCP)..."
open_checkpoint $dcp_file

# --- 生成整体时序总结报告 ---
puts "\nINFO: 正在生成整体时序总结报告..."
report_timing_summary -file "${REPORTS_DIR}/timing_summary.rpt"
puts "INFO: 整体时序总结报告已生成: ${REPORTS_DIR}/timing_summary.rpt"

# # --- 检查未约束的路径 ---
# puts "\nINFO: 正在检查未约束的路径..."
# set unconstrained_count [llength [get_timing_paths -unconstrained]]
# if { $unconstrained_count > 0 } {
#     puts "WARNING: 发现了 $unconstrained_count 条未被约束的路径! 请检查约束文件。"
#     report_timing -unconstrained -max_paths 100 -file "${REPORTS_DIR}/unconstrained_paths.rpt"
#     puts "WARNING: 详细的未约束路径报告已生成: ${REPORTS_DIR}/unconstrained_paths.rpt"
# } else {
#     puts "INFO: 未发现未约束的路径。"
# }

# ###############################################################################
# 4. 分析具体时序并输出结果 (Analyze Timing & Report Results)
# ###############################################################################

puts "\n------------打印20条最坏路径------------------"

report_timing -nworst 20 -setup -file failing_paths.rpt

# 这个命令强制工具报告从BRAM输出到其地址输入的所有路径
# report_timing -from [get_pins {global_shared_mem_i/global_addr_mem_free_list_i/douta[*]}] -to [get_pins {global_shared_mem_i/global_addr_mem_free_list_i/addra[*]}]

# set pins [get_pins]
# puts "all pins: $pins"

# -hierarchical 选项会搜索整个设计层级
# 通配符 '*' 匹配任何前缀路径
# set cell [get_cells -hierarchical -filter {NAME =~ "*/global_addr_mem_free_list_i"}]
# set all_pins [get_pins -of_objects $cell]
# puts "$all_pins"

# =================================================================================
#            Tcl脚本: 强制分析BRAM反馈环路时序
# =================================================================================

# 1. 用户配置: 请将此路径修改为您BRAM实例的准确层级路径
set BRAM_INSTANCE_PATH {global_shared_mem_i/global_addr_mem_free_list_i}

# ---------------------------------------------------------------------------------
puts "INFO: 正在查找BRAM实例: $BRAM_INSTANCE_PATH"
set bram_cell [get_cells $BRAM_INSTANCE_PATH]

if { [llength $bram_cell] == 0 } {
    puts "ERROR: 无法找到BRAM实例! 请检查路径是否正确。"
    return -code error
}

# 为了处理多位总线，我们以第0位为例。如果您的总线是多位的，这足以证明连接性。
# BRAM原语的物理引脚名通常是 DOUTADOUT[bit] 或 DOUTBDOUT[bit]
set bram_output_pin_pattern "${BRAM_INSTANCE_PATH}/douta[0]"
puts "INFO: 正在查找BRAM的物理输出引脚: $bram_output_pin_pattern"
set bram_output_pin [get_pins $bram_output_pin_pattern]

if { [llength $bram_output_pin] == 0 } {
    puts "ERROR: 找不到BRAM的物理输出引脚 '$bram_output_pin_pattern'。"
    puts "ERROR: 这强烈表明BRAM的A端口被优化掉了。请检查综合后原理图。"
    return -code error
}

# 获取连接到这个输出引脚的物理线网
set feedback_net [get_nets -of_objects $bram_output_pin]
if { [llength $feedback_net] == 0 } {
    puts "ERROR: BRAM的输出引脚处于悬空状态，未连接到任何线网。"
    return -code error
}
puts "INFO: 找到连接到输出引脚的线网是: [get_property NAME $feedback_net]"

# 获取这个线网驱动的所有负载引脚
set net_loads [get_pins -of_objects $feedback_net -filter {IS_LEAF}]
puts "INFO: 此线网驱动的负载引脚包括:"
puts $net_loads

# 检查addra是否在负载列表中
set addr_pin_pattern "${BRAM_INSTANCE_PATH}/ADDRA[*]"
set addr_pin_in_loads [get_pins -of_objects $net_loads -filter "NAME =~ $addr_pin_pattern"]

if { [llength $addr_pin_in_loads] > 0 } {
    puts "\nCONFIRMED: BRAM的地址输入端确实是其数据输出端的负载！反馈路径存在。"
} else {
    puts "\nCRITICAL: BRAM的地址输入端不是其数据输出端的负载！反馈路径在综合后不存在。"
    puts "CRITICAL: 这证实了逻辑被优化的猜想。请检查综合原理图以及上游逻辑。"
    return -code error
}


# 强制报告从BRAM时钟输入，到该线网所有负载的时序
puts "\nINFO: 正在强制生成从BRAM时钟到所有反馈负载的时序报告..."
# 起点是BRAM的时钟引脚，终点是反馈线网上的所有叶子引脚
set report [report_timing -from [get_pins -of_objects $bram_cell -filter {NAME =~ "*/CLKA*"}] -to $net_loads]

if { [string length $report] > 0 } {
    puts "---------------------- 时序报告 ----------------------"
    puts $report
    puts "------------------------------------------------------"
    puts "INFO: 时序报告已生成。请检查上面的Slack值。"
} else {
    puts "WARNING: 无法生成时序报告，可能路径已被约束为例外。请检查 'report_exceptions'。 "
}

# set timing_passed 1

# # --- 分析建立时间 (Setup Timing) ---
# puts "\n------------------- 建立时间 (Setup) 分析 -------------------"
# set wns [get_property WNS [get_timing_paths -setup -nworst 1]]
# set tns [get_property TNS [get_timing_paths -setup -nworst 1]]

# puts "最差建立时间裕量 (WNS): $wns ns"
# puts "总建立时间负裕量 (TNS): $tns ns"

# if { $wns < 0 } {
#     set timing_passed 0
#     puts "ERROR: 建立时间（Setup）检查失败! 正在生成详细报告..."
#     report_timing -nworst $NUM_WORST_PATHS -setup -file "${REPORTS_DIR}/failing_setup_paths.rpt"
#     puts "ERROR: 详细的失败路径报告已生成: ${REPORTS_DIR}/failing_setup_paths.rpt"
# } else {
#     puts "INFO: 建立时间（Setup）检查通过。"
# }

# # --- 分析保持时间 (Hold Timing) ---
# puts "\n------------------- 保持时间 (Hold) 分析 --------------------"
# set whs [get_property WHS [get_timing_paths -hold -nworst 1]]
# set ths [get_property THS [get_timing_paths -hold -nworst 1]]

# puts "最差保持时间裕量 (WHS): $whs ns"
# puts "总保持时间负裕量 (THS): $ths ns"

# if { $whs < 0 } {
#     set timing_passed 0
#     puts "ERROR: 保持时间（Hold）检查失败! 正在生成详细报告..."
#     report_timing -nworst $NUM_WORST_PATHS -hold -file "${REPORTS_DIR}/failing_hold_paths.rpt"
#     puts "ERROR: 详细的失败路径报告已生成: ${REPORTS_DIR}/failing_hold_paths.rpt"
# } else {
#     puts "INFO: 保持时间（Hold）检查通过。"
# }


# # ###############################################################################
# # 5. 最终总结与清理 (Final Summary & Cleanup)
# # ###############################################################################

# puts "\n======================================================================"
# if { $timing_passed } {
#     puts "                      最终结论: 时序满足 (PASS)"
# } else {
#     puts "                      最终结论: 时序违例 (FAIL)"
#     puts "                      请检查 '${REPORTS_DIR}' 目录下的报告文件。"
# }
# puts "======================================================================"

# 关闭工程，释放内存和license
close_project

puts "INFO: 脚本执行完毕。\n"