create_ip -vendor xilinx.com -library ip -name blk_mem_gen -version 8.4 -module_name sram_read_data_mem

# port A write, port B read
set_property -dict [list \
    CONFIG.Memory_Type {True_Dual_Port_RAM} \
    CONFIG.Write_Width_A {2120} \
    CONFIG.Write_Depth_A {64} \
    CONFIG.Read_Width_A {2120} \
    CONFIG.Register_PortA_Output_of_Memory_Primitives {FALSE} \
    CONFIG.Write_Width_B {2120} \
    CONFIG.Read_Width_B {2120} \
    CONFIG.Enable_B {Use_ENB_Pin} \
    CONFIG.Register_PortB_Output_of_Memory_Primitives {FALSE} \
    CONFIG.Port_A_Clock {450} \
    CONFIG.Port_A_Write_Rate {100} \
    CONFIG.Port_A_Enable_Rate {100} \
    CONFIG.Port_B_Clock {450} \
    CONFIG.Port_B_Write_Rate {0} \
    CONFIG.Port_B_Enable_Rate {100} \
] [get_ips sram_read_data_mem] 

generate_target {simulation} [get_ips sram_read_data_mem]
export_ip_user_files -of_objects [get_ips sram_read_data_mem] -no_script -sync -force -quiet