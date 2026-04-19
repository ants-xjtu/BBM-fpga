# COE 文件与 .xpr 项目文件在同一目录
create_ip -name blk_mem_gen -vendor xilinx.com -library ip -version 8.4 \
          -module_name integer_inverse_table

set_property -dict [list \
    CONFIG.Memory_Type {Single_Port_RAM} \
    CONFIG.Write_Width_A {8} \
    CONFIG.Write_Depth_A {256} \
    CONFIG.Enable_A {Always_Enabled} \
    CONFIG.Load_Init_File {true} \
    CONFIG.Coe_File {../../../../inverse.coe} \
] [get_ips integer_inverse_table]