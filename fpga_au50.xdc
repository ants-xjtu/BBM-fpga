# 设置电压基准为GND
set_property CFGBVS GND                                [current_design]
# 设置接口电压 1.8V
set_property CONFIG_VOLTAGE 1.8                        [current_design]
# 启用配置失败自动回退
set_property BITSTREAM.CONFIG.CONFIGFALLBACK ENABLE    [current_design]
# 设置bitstream压缩，加快配置速度
set_property BITSTREAM.GENERAL.COMPRESS TRUE           [current_design]
# 设置配置模式 SPI x4，即4-bit flash
set_property CONFIG_MODE SPIx4                         [current_design]
# 设置 spi总线宽度 4bit
set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4           [current_design]
# 设置配置时钟速率 85Mhz
set_property BITSTREAM.CONFIG.CONFIGRATE 85.0          [current_design]
# 禁用外部时钟
set_property BITSTREAM.CONFIG.EXTMASTERCCLK_EN DISABLE [current_design]
# SPI在时钟下沿进行采样
set_property BITSTREAM.CONFIG.SPI_FALL_EDGE YES        [current_design]
# 未使用的引脚上拉
set_property BITSTREAM.CONFIG.UNUSEDPIN PULLUP         [current_design]
# 32-bit 地址模式flash
set_property BITSTREAM.CONFIG.SPI_32BIT_ADDR YES       [current_design]
# 过温自动关断
set_property BITSTREAM.CONFIG.OVERTEMPSHUTDOWN Enable  [current_design]
# 设置功耗预算63w
set_operating_conditions -design_power_budget 63

# 强制锁定mmcm的位置
set_property LOC MMCM_X0Y0 [get_cells -hier -filter {NAME =~ u_mmcm_0}]

# # 设置逻辑区域
# create_pblock pblock_1
 
#        resize_pblock pblock_1 -add {SLICE_X0Y0:SLICE_X116Y239 DSP48E2_X0Y0:DSP48E2_X15Y89 RAMB18_X0Y0:RAMB18_X7Y95 RAMB36_X0Y0:RAMB36_X7Y47 URAM288_X0Y0:URAM288_X1Y63}
# add_cells_to_pblock pblock_1 -top


# # CDC 豁免 
# create_waiver  -type CDC -id CDC-1 -user "hbm:1.0"  -description "This is a safe CDC in this design per review with team" -from [get_pins u_atg_vio_*/inst/DECODER_INST/Hold_probe_in_reg/C] -to [get_pins u_atg_vio_*/inst/PROBE_IN_INST/probe_in_reg_reg[*]/CE]
# create_waiver  -type CDC -id CDC-4 -user "hbm:1.0"  -description "This is a safe CDC in this design per review with team" -from [get_pins u_atg_vio_*/inst/PROBE_IN_INST/probe_in_reg_reg[*]/C] -to [get_pins u_atg_vio_*/inst/PROBE_IN_INST/data_int_sync1_reg[*]/D]

# 保留层级
# set_property KEEP_HIERARCHY yes [get_cells -hier sram_manager_i]
# set_property KEEP_HIERARCHY yes [get_cells -hier hybrid_buffer_interface_i]
# set_property KEEP_HIERARCHY yes [get_cells -hier hbm_manager_i]
# set_property KEEP_HIERARCHY yes [get_cells -hier traffic_manager_i]

# # 创建 pblock
# create_pblock pblock_sram_manager
# create_pblock pblock_traffic_manager
# create_pblock pblock_hbm_manager
# create_pblock pblock_hybrid_buffer_infc

# # 添加模块
# add_cells_to_pblock [get_pblocks pblock_sram_manager] \
#     [get_cells -hier sram_manager_i]

# add_cells_to_pblock [get_pblocks pblock_traffic_manager] \
#     [get_cells -hier traffic_manager_i]

# add_cells_to_pblock [get_pblocks pblock_hbm_manager] \
#     [get_cells -hier hbm_manager_i]

# add_cells_to_pblock [get_pblocks pblock_hybrid_buffer_infc] \
#     [get_cells -hier hybrid_buffer_interface_i]

# # 限制 SLR
# resize_pblock pblock_sram_manager -add {SLR1}
# resize_pblock pblock_traffic_manager -add {SLR0}
# resize_pblock pblock_hbm_manager -add {SLR0}
# resize_pblock pblock_hybrid_buffer_infc -add {SLR0}

# # 限制路由
# set_property CONTAIN_ROUTING true [get_pblocks pblock_sram_manager]
# set_property CONTAIN_ROUTING true [get_pblocks pblock_traffic_manager]
# set_property CONTAIN_ROUTING true [get_pblocks pblock_hbm_manager]
# set_property CONTAIN_ROUTING true [get_pblocks pblock_hybrid_buffer_infc]

# # 禁止自动扩展
# set_property IS_SOFT false [get_pblocks pblock_sram_manager]
# set_property IS_SOFT false [get_pblocks pblock_traffic_manager]
# set_property IS_SOFT false [get_pblocks pblock_hbm_manager]
# set_property IS_SOFT false [get_pblocks pblock_hybrid_buffer_infc]

# 设置debug核心
set_property C_USER_SCAN_CHAIN 1 [get_debug_cores dbg_hub]
connect_debug_port dbg_hub/clk [get_nets */APB_0_PCLK]

# 连接HBM信号，用于监听是否过热，此端口必须连接，否则会报错
# 如果未使用HBM IP, 则将信号拉低，否则未定义的信号会导致SC异常关闭开发板 
set_property PACKAGE_PIN J18 [get_ports hbm_cattrip_output]
set_property IOSTANDARD LVCMOS18 [get_ports hbm_cattrip_output] 

# 差分时钟输入
set_property -dict {LOC BB18 IOSTANDARD LVDS} [get_ports clk_100mhz_p]
set_property -dict {LOC BC18 IOSTANDARD LVDS} [get_ports clk_100mhz_n]
# 设置时钟周期 10ns = 100Mhz
create_clock -period 10 -name clk_100mhz [get_ports clk_100mhz_p] 

# 设置假路径，不进行时序分析
# set_false_path -from [get_pins sys_rst_100_n_reg/C] -to [get_pins sys_rst_r1_450_n_reg/D]
# set_false_path -from [get_pins hbm_interface_i/hbm_i/inst/ONE_STACK.u_hbm_top/ONE_STACK_HBM.hbm_apb_mst_0/apb_switch_r_reg/C] -to [get_pins apb_complete_0_r1_reg/D]
set_false_path -from [get_pins user_rst_r2_n_reg/Q] -to [get_pins sys_rst_r2_n_reg/CLR]
set_false_path -from [get_pins user_rst_r2_n_reg/Q] -to [get_pins sys_rst_r1_n_reg/CLR]
