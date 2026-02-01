create_ip -name vio -vendor xilinx.com -library ip -version 3.0 -module_name vio_0

set_property -dict [list \
    CONFIG.C_NUM_PROBE_IN {0} \
    CONFIG.C_NUM_PROBE_OUT {2} \
    CONFIG.C_PROBE_OUT0_INIT_VAL {0x0} \
    CONFIG.C_PROBE_OUT0_WIDTH {1} \
    CONFIG.C_PROBE_OUT1_INIT_VAL {0x00000000} \
    CONFIG.C_PROBE_OUT1_WIDTH {32} \
] [get_ips vio_0]