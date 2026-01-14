# 神秘的用来 debug 的 ila
create_ip -name ila -vendor xilinx.com -library ip -version 6.2 -module_name ila_hbmmgr

set_property -dict [list \
    CONFIG.C_NUM_OF_PROBES {6} \
    CONFIG.C_DATA_DEPTH {16384} \
    CONFIG.C_PROBE0_WIDTH {1} \
    CONFIG.C_PROBE1_WIDTH {1} \
    CONFIG.C_PROBE2_WIDTH {1} \
    CONFIG.C_PROBE3_WIDTH {1} \
    CONFIG.C_PROBE4_WIDTH {1} \
    CONFIG.C_PROBE5_WIDTH {7} \
] [get_ips ila_hbmmgr]