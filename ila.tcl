# Open hardware manager
open_hw_manager
connect_hw_server
open_hw_target

# Program and Refresh
current_hw_device [lindex [get_hw_devices] 0]
refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
set_property PROGRAM.FILE {fpga/hb_switch.bit} [lindex [get_hw_devices] 0]
set_property PROBES.FILE {fpga/hb_switch.ltx} [lindex [get_hw_devices] 0]
program_hw_devices [lindex [get_hw_devices] 0]
refresh_hw_device [lindex [get_hw_devices] 0]

# set vio [get_hw_vios]
# puts "vios: $vio"

# set ila [get_hw_ilas]
# puts "ilas: $ila"

# set probe [get_hw_probes]
# puts "probes: $probe"

# Set Up ILA Core Trigger Position and Probe Compare Values 
# set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas hw_ila_1]
# set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas hw_ila_2]
# set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas hw_ila_3]
# set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas hw_ila_4]
# set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas hw_ila_5]
set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas hw_ila_6]

# set_property COMPARE_VALUE.0 neq1'b0 [get_hw_probes start_probe_1]
# set_property COMPARE_VALUE.0 neq1'b0 [get_hw_probes start_probe_2]
# set_property COMPARE_VALUE.0 neq1'b0 [get_hw_probes start_probe_3]
# set_property COMPARE_VALUE.0 neq1'b0 [get_hw_probes start_probe_4]
# set_property COMPARE_VALUE.0 neq1'b0 [get_hw_probes start_probe_5]
set_property COMPARE_VALUE.0 neq1'b0 [get_hw_probes start_probe]

# Arm the ILA trigger and wait for it to finish capturing data
# run_hw_ila hw_ila_1
# run_hw_ila hw_ila_2
# run_hw_ila hw_ila_3
# run_hw_ila hw_ila_4
# run_hw_ila hw_ila_5
run_hw_ila hw_ila_6

# Clear user reset to probe data
set vio [lindex [get_hw_vios] 0]
set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
commit_hw_vio $vio

# Wait ila to probe data
# wait_on_hw_ila hw_ila_1 
# wait_on_hw_ila hw_ila_2
# wait_on_hw_ila hw_ila_3 
# wait_on_hw_ila hw_ila_4 
# wait_on_hw_ila hw_ila_5 
wait_on_hw_ila hw_ila_6 

# Upload the captured ILA data
# current_hw_ila_data [upload_hw_ila_data hw_ila_1] 
# current_hw_ila_data [upload_hw_ila_data hw_ila_2] 
# current_hw_ila_data [upload_hw_ila_data hw_ila_3] 
# current_hw_ila_data [upload_hw_ila_data hw_ila_4] 
# current_hw_ila_data [upload_hw_ila_data hw_ila_5] 
current_hw_ila_data [upload_hw_ila_data hw_ila_6] 

# Write ila data, which can be opened in vivado
# write_hw_ila_data -force my_hw_ila_data_1 [current_hw_ila_data]
# write_hw_ila_data -force my_hw_ila_data_2 [current_hw_ila_data]
# write_hw_ila_data -force my_hw_ila_data_3 [current_hw_ila_data]
# write_hw_ila_data -force my_hw_ila_data_4 [current_hw_ila_data]
# write_hw_ila_data -force my_hw_ila_data_5 [current_hw_ila_data]
write_hw_ila_data -force my_hw_ila_data_6 [current_hw_ila_data]

# Write ila data in csv format
# write_hw_ila_data -force -csv_file my_hw_ila_data_1.csv [current_hw_ila_data]
# write_hw_ila_data -force -csv_file my_hw_ila_data_2.csv [current_hw_ila_data]
# write_hw_ila_data -force -csv_file my_hw_ila_data_3.csv [current_hw_ila_data]
# write_hw_ila_data -force -csv_file my_hw_ila_data_4.csv [current_hw_ila_data]
# write_hw_ila_data -force -csv_file my_hw_ila_data_5.csv [current_hw_ila_data]
write_hw_ila_data -force -csv_file my_hw_ila_data_6.csv [current_hw_ila_data]

exit