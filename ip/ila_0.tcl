# 创建 ILA IP
create_ip -name ila -vendor xilinx.com -library ip -version 6.2 -module_name ila_0

# 配置 ILA 属性
set_property -dict [list \
    CONFIG.C_NUM_OF_PROBES {12} \
    CONFIG.C_DATA_DEPTH {4096} \
    CONFIG.C_PROBE0_WIDTH {1} \
    CONFIG.C_PROBE1_WIDTH {33} \
    CONFIG.C_PROBE2_WIDTH {33} \
    CONFIG.C_PROBE3_WIDTH {33} \
    CONFIG.C_PROBE4_WIDTH {33} \
    CONFIG.C_PROBE5_WIDTH {1} \
    CONFIG.C_PROBE6_WIDTH {1} \
    CONFIG.C_PROBE7_WIDTH {4} \
    CONFIG.C_PROBE8_WIDTH {13} \
    CONFIG.C_PROBE9_WIDTH {13} \
    CONFIG.C_PROBE10_WIDTH {13} \
    CONFIG.C_PROBE11_WIDTH {13} \
] [get_ips ila_0]