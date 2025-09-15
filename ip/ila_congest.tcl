# 创建 ILA IP
create_ip -name ila -vendor xilinx.com -library ip -version 6.2 -module_name ila_congest

set_property -dict [list \
    CONFIG.C_NUM_OF_PROBES {16} \
    CONFIG.C_DATA_DEPTH {8192} \
    CONFIG.C_PROBE0_WIDTH {1} \
    CONFIG.C_PROBE1_WIDTH {4} \
    CONFIG.C_PROBE2_WIDTH {1} \
    CONFIG.C_PROBE3_WIDTH {4} \
    CONFIG.C_PROBE4_WIDTH {1} \
    CONFIG.C_PROBE5_WIDTH {64} \
    CONFIG.C_PROBE6_WIDTH {64} \
    CONFIG.C_PROBE7_WIDTH {64} \
    CONFIG.C_PROBE8_WIDTH {64} \
    CONFIG.C_PROBE9_WIDTH {64} \
    CONFIG.C_PROBE10_WIDTH {13} \
    CONFIG.C_PROBE11_WIDTH {17} \
    CONFIG.C_PROBE12_WIDTH {9} \
    CONFIG.C_PROBE13_WIDTH {6} \
    CONFIG.C_PROBE14_WIDTH {6} \
    CONFIG.C_PROBE15_WIDTH {9} \
] [get_ips ila_congest]