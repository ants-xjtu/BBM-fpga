# 创建 ILA IP
create_ip -name ila -vendor xilinx.com -library ip -version 6.2 -module_name ila_pd_num

# 配置 ILA 属性
set_property -dict [list \
    CONFIG.C_NUM_OF_PROBES {5} \
    CONFIG.C_PROBE0_WIDTH {1} \
    CONFIG.C_PROBE1_WIDTH {32} \
    CONFIG.C_PROBE2_WIDTH {32} \
    CONFIG.C_PROBE3_WIDTH {32} \
    CONFIG.C_PROBE4_WIDTH {32} \
    CONFIG.C_PROBE0_MU_CNT {1} \
    CONFIG.C_PROBE1_MU_CNT {1} \
    CONFIG.C_PROBE2_MU_CNT {1} \
    CONFIG.C_PROBE3_MU_CNT {1} \
    CONFIG.C_PROBE4_MU_CNT {1} \
] [get_ips ila_pd_num]