# Open hardware manager
open_hw_manager
connect_hw_server
open_hw_target

# Program and Refresh
current_hw_device [lindex [get_hw_devices] 0]
refresh_hw_device -update_hw_probes false [lindex [get_hw_devices] 0]
set_property PROGRAM.FILE {fpga/xdma_example_top.bit} [lindex [get_hw_devices] 0]
set_property PROBES.FILE {fpga/xdma_example_top.ltx} [lindex [get_hw_devices] 0]
program_hw_devices [lindex [get_hw_devices] 0]
refresh_hw_device [lindex [get_hw_devices] 0]

# Set Up ILA Core Trigger Position and Probe Compare Values 
set_property CONTROL.TRIGGER_POSITION 0 [get_hw_ilas hw_ila_1] 
set_property COMPARE_VALUE.0 neq8'h00 [get_hw_probes dout_probe]

# Arm the ILA trigger and wait for it to finish capturing data
run_hw_ila hw_ila_1

# Clear user reset to probe data
set vio [lindex [get_hw_vios] 0]
set_property OUTPUT_VALUE 1 [get_hw_probes user_rst_n -of_objects $vio]
commit_hw_vio $vio

# Wait ila to probe data
wait_on_hw_ila hw_ila_1 

# Upload the captured ILA data
current_hw_ila_data [upload_hw_ila_data hw_ila_1] 

# Write ila data, which can be opened in vivado
write_hw_ila_data -force my_hw_ila_data [current_hw_ila_data]

# Write ila data in csv format
write_hw_ila_data -force -csv_file my_hw_ila_data.csv [current_hw_ila_data]

exit