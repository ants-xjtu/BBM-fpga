# 创建 ILA IP
create_ip -name ila -vendor xilinx.com -library ip -version 6.2 -module_name ila_dropped_pkt

set_property -dict [list \
    CONFIG.C_TRIGIN_EN {TRUE} \
    CONFIG.C_NUM_OF_PROBES {2} \
    CONFIG.C_DATA_DEPTH {16384} \
    CONFIG.C_PROBE0_WIDTH {1} \
    CONFIG.C_PROBE1_WIDTH {64} \
] [get_ips ila_dropped_pkt]