create_ip -vendor xilinx.com -library ip -name blk_mem_gen -version 8.4 -module_name prefetch_addr_mem

# set absolute coe file path
set coe_path [file normalize "../ip/prefetch_addr_mem.coe"]

# port A read, port B write
set_property -dict [list \
    CONFIG.Memory_Type {True_Dual_Port_RAM} \
    CONFIG.Write_Width_A {8} \
    CONFIG.Write_Depth_A {256} \
    CONFIG.Read_Width_A {8} \
    CONFIG.Register_PortA_Output_of_Memory_Primitives {FALSE} \
    CONFIG.Write_Width_B {8} \
    CONFIG.Read_Width_B {8} \
    CONFIG.Enable_B {Use_ENB_Pin} \
    CONFIG.Register_PortB_Output_of_Memory_Primitives {FALSE} \
    CONFIG.Load_Init_File {TRUE} \
    CONFIG.Coe_File $coe_path \
    CONFIG.Fill_Remaining_Memory_Locations {TRUE} \
    CONFIG.Port_A_Clock {450} \
    CONFIG.Port_A_Write_Rate {0} \
    CONFIG.Port_A_Enable_Rate {100} \
    CONFIG.Port_B_Clock {450} \
    CONFIG.Port_B_Write_Rate {100} \
    CONFIG.Port_B_Enable_Rate {100} \
] [get_ips prefetch_addr_mem] 

generate_target {simulation} [get_ips prefetch_addr_mem]
export_ip_user_files -of_objects [get_ips prefetch_addr_mem] -no_script -sync -force -quiet