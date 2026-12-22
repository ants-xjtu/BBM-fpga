# Open hardware manager
open_hw_manager
connect_hw_server
open_hw_target

# Program and Refresh
current_hw_device [lindex [get_hw_devices] 0]
refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
set_property PROGRAM.FILE {build/hb_switch.bit} [lindex [get_hw_devices] 0]
set_property PROBES.FILE {build/hb_switch.ltx} [lindex [get_hw_devices] 0]
program_hw_devices [lindex [get_hw_devices] 0]

refresh_hw_device [lindex [get_hw_devices] 0]

set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas hw_ila_1]
set_property COMPARE_VALUE.0 neq1'b0 [get_hw_probes start_traffic]

run_hw_ila hw_ila_1

set vio [lindex [get_hw_vios] 0]
set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
commit_hw_vio $vio

wait_on_hw_ila hw_ila_1 

current_hw_ila_data [upload_hw_ila_data hw_ila_1]
write_hw_ila_data -force -csv_file my_hw_ila_data.csv [current_hw_ila_data]

set hbm_core [get_hw_hbms]

refresh_hw_hbm $hbm_core

# --- 测试开始 ---
puts "INFO: 开始HBM压力测试..."

# 添加通道，运行脚本可以查看带宽
puts "添加MC0 PC0"
# add_hw_hbm_pc 0 0 $hbm_core
# add_hw_hbm_pc 0 1 $hbm_core
# add_hw_hbm_pc 1 0 $hbm_core
# add_hw_hbm_pc 1 1 $hbm_core
# add_hw_hbm_pc 2 0 $hbm_core
# add_hw_hbm_pc 2 1 $hbm_core
# add_hw_hbm_pc 3 0 $hbm_core
add_hw_hbm_pc 3 1 $hbm_core
# add_hw_hbm_pc 4 0 $hbm_core
# add_hw_hbm_pc 4 1 $hbm_core
# add_hw_hbm_pc 5 0 $hbm_core
# add_hw_hbm_pc 5 1 $hbm_core
# add_hw_hbm_pc 6 0 $hbm_core
# add_hw_hbm_pc 6 1 $hbm_core
# add_hw_hbm_pc 7 0 $hbm_core
# add_hw_hbm_pc 7 1 $hbm_core


# 1. 启动HBM活动监视器
puts "INFO: 启动HBM Activity Monitor，开始记录日志到 hbm_test_log.csv..."
run_hw_hbm_amon $hbm_core

# 2. 在这里，通过VIO、AXI总线或其他方式，启动你的设计逻辑，让它开始读写HBM
# (这部分是你的测试激励)
puts "INFO: 运行测试激励，持续30秒..."
# ... (你的激励控制代码) ...

# 3. 等待测试运行一段时间
after 10000 ;# Tcl命令: 等待60000毫秒 (60秒)

# 4. 停止测试激励
# ... (你的激励停止代码) ...
puts "INFO: 测试激励结束。"

# 5. 停止HBM活动监视器，完成日志文件写入
puts "INFO: 停止HBM Activity Monitor..."
stop_hw_hbm_amon $hbm_core

puts "SUCCESS: HBM性能测试完成，请查看 hbm_test_log.csv 文件。"
