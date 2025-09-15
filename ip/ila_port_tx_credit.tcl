# 创建 ILA IP
create_ip -name ila -vendor xilinx.com -library ip -version 6.2 -module_name ila_port_tx_credit

set_property -dict [list \
    CONFIG.C_NUM_OF_PROBES {2} \
    CONFIG.C_DATA_DEPTH {8192} \
    CONFIG.C_PROBE0_WIDTH {1} \
    CONFIG.C_PROBE1_WIDTH {11} \
] [get_ips ila_port_tx_credit]