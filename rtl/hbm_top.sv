`timescale 1ns / 1ps

module hbm_top #(
    parameter BUFFER_TYPE = "SRAM"
)(
    input  wire         clk_100mhz_p,
    input  wire         clk_100mhz_n,
    output              hbm_cattrip_output
);

    // MMCM模块分频参数
    localparam MMCM_DIVCLK_DIVIDE = 1;
    localparam MMCM_CLKFBOUT_MULT_F = 9;
    localparam MMCM_CLKOUT0_DIVIDE_F = 2;
    localparam MMCM_CLKIN1_PERIOD = 10;

    (* keep = "TRUE" *) wire clk_100mhz_ibufds; // 100Mhz时钟差分时钟输出单端时钟
    (* keep = "TRUE" *) wire clk_100mhz_bufg; // 100Mhz全局时钟输出，MMCM输入，系统全局复位信号同步于这个时钟

    (* keep = "TRUE" *) wire clk_450mhz; // MMCM输出分频后的信号，将100Mhz -> 450Mhz
    (* keep = "TRUE" *) wire clk_450mhz_bufg; // 经过全局缓冲分配的内部时钟，所有内部系统同步于这个时钟

    // 差分时钟缓冲，将差分时钟输入转换为单端时钟
    IBUFDS #(
        .IBUF_LOW_PWR("FALSE")  // 是否启用低功耗
    )
    clk_100mhz_ibufds_i (
        .O(clk_100mhz_ibufds),
        .I(clk_100mhz_p),
        .IB(clk_100mhz_n)
    );

    // 将单端时钟连接到全局时钟缓冲
    BUFG clk_100mhz_bufg_i (
        .I(clk_100mhz_ibufds),
        .O(clk_100mhz_bufg)
    );

    // OBUF将内部信号输出外部引脚
    OBUF hbm_cattrip_i (
        .I (1'b0),
        .O (hbm_cattrip_output)
    );

    wire HBM_REF_CLK_0;
    assign HBM_REF_CLK_0 = clk_100mhz_bufg;
    wire APB_0_PCLK;
    assign APB_0_PCLK = clk_100mhz_bufg;

    wire mmcm_locked; // MMCM锁定信号

    // 外部异步复位信号，低电平有效，连接外部按键或者通过VIO接入
    // 这个复位信号不能控制MMCM，否则会造成ILA异常
    wire user_rst_n; 
    // assign rst_n = 1; // 默认不复位
    // 通过VIO控制外部复位信号，初始为0，表示复位状态，需要用户手动解除复位
    vio_0 vio_i (
        .clk(clk_100mhz_bufg),
        .probe_out0(user_rst_n)
    );

    // 全局复位信号计数器，延迟复位
    reg [3:0] cnt_rst = 4'h0;
    // MMCM复位信号
    reg rst_mmcm_n = 0;
    // 同步100Mhz时钟的外部复位信号，控制延迟复位计数器
    (* keep = "TRUE" *) reg rst_100_n = 1;
    // 双触发器转换外部输入复位信号，100Mhz对齐
    (* ASYNC_REG = "TRUE" *) reg user_rst_r1_100_n = 0;
    (* ASYNC_REG = "TRUE" *) reg user_rst_r2_100_n = 0;
    // 系统复位信号寄存器，100Mhz时钟域对齐
    (* keep = "TRUE" *) reg sys_rst_100_n = 0;
    // 双触发器CDC
    (* ASYNC_REG = "TRUE" *) reg sys_rst_r1_450_n = 0;
    (* ASYNC_REG = "TRUE" *) reg sys_rst_r2_450_n = 0;
    // 系统内部可用的复位信号，450Mhz时钟域对齐
    (* keep = "TRUE" *) reg sys_rst_450_n = 0;

    wire APB_0_PRESET_N;
    assign APB_0_PRESET_N = rst_100_n;

    // 设置计数器进行延迟复位
    always @(posedge clk_100mhz_bufg) begin
        if (cnt_rst < 4'hA) begin
            cnt_rst <= cnt_rst + 1; // 延迟周期不满足，计数器增加 
        end
        else begin
            cnt_rst <= cnt_rst; // 延迟周期满足，计数器不变
        end
    end

    // 根据计数器进行延迟MMCM复位，等待全局时钟缓冲的时钟稳定
    always @(posedge clk_100mhz_bufg) begin
        if (cnt_rst != 4'hA) begin
            rst_mmcm_n <= 1'b0; // 延迟复位状态，保持复位
        end
        else begin
            rst_mmcm_n <= 1'b1; // mmcm解除复位
        end
    end

    // 双触发器同步外部复位信号，100Mhz时钟对齐
    always @(posedge clk_100mhz_bufg) begin
        user_rst_r1_100_n <= user_rst_n;
        user_rst_r2_100_n <= user_rst_r1_100_n;
    end

    // 生成MMCM下游系统复位信号，进行100Mhz时钟同步
    always @(posedge clk_100mhz_bufg) begin
        // mmcm解除复位 且 mmcm锁定 且 外部复位信号无效，此时下游复位时钟有效，且同步于100Mhz时钟
        sys_rst_100_n <= rst_mmcm_n & mmcm_locked & user_rst_r2_100_n;
    end

    // 将系统复位信号同步至450Mhz
    always @(posedge clk_450mhz_bufg) begin
        sys_rst_r1_450_n <= sys_rst_100_n;
        sys_rst_r2_450_n <= sys_rst_r1_450_n;
    end

    // 生成内部系统可用的复位信号，该信号释放同步于450Mhz
    always @(posedge clk_450mhz_bufg) begin
        sys_rst_450_n <= sys_rst_r2_450_n;
    end

    // MMCM分频模块
    MMCME4_ADV #(
        .BANDWIDTH            ("OPTIMIZED"), // 抖动优化方式
        .CLKOUT4_CASCADE      ("FALSE"), // 使用标准分频
        .COMPENSATION         ("INTERNAL"), // 内部反馈
        .STARTUP_WAIT         ("FALSE"), // 不等待lock信号
        .DIVCLK_DIVIDE        (MMCM_DIVCLK_DIVIDE), // 1
        .CLKFBOUT_MULT_F      (MMCM_CLKFBOUT_MULT_F), // 9, 100Mhz x 9 / 1 = 900Mhz
        .CLKFBOUT_PHASE       (0.000), // 反馈时钟无相位偏移
        .CLKFBOUT_USE_FINE_PS ("FALSE"), // 反馈时钟无需相位调整
        .CLKOUT0_DIVIDE_F     (MMCM_CLKOUT0_DIVIDE_F), // 2, 900Mhz / 2 = 450Mhz
        .CLKOUT0_PHASE        (0.000), // CLKOUT0 无相位偏移
        .CLKOUT0_DUTY_CYCLE   (0.500), // 占空比 50%
        .CLKOUT0_USE_FINE_PS  ("FALSE"), // CLKOUT0 无需相位调整
        .CLKOUT1_DIVIDE       (MMCM_CLKOUT0_DIVIDE_F), // 2
        .CLKOUT2_DIVIDE       (MMCM_CLKOUT0_DIVIDE_F), // 2
        .CLKOUT3_DIVIDE       (MMCM_CLKOUT0_DIVIDE_F), // 2
        .CLKOUT4_DIVIDE       (MMCM_CLKOUT0_DIVIDE_F), // 2
        .CLKOUT5_DIVIDE       (MMCM_CLKOUT0_DIVIDE_F), // 2
        .CLKOUT6_DIVIDE       (MMCM_CLKOUT0_DIVIDE_F), // 2
        .CLKIN1_PERIOD        (MMCM_CLKIN1_PERIOD), // 10, 10ns = 100Mhz
        .REF_JITTER1          (0.010)) // 1% 抖动
    u_mmcm_0 (
        // Output clock
        .CLKFBOUT            (), // 反馈时钟，不连接说明使用内部反馈
        .CLKFBOUTB           (), // 反馈时钟取反，不使用
        .CLKOUT0             (clk_450mhz), // 时钟输出0

        .CLKOUT0B            (), // 时钟输出0的取反，不使用
        .CLKOUT1             (),
        .CLKOUT1B            (),
        .CLKOUT2             (),
        .CLKOUT2B            (),
        .CLKOUT3             (),
        .CLKOUT3B            (),
        .CLKOUT4             (),
        .CLKOUT5             (),
        .CLKOUT6             (),
        // Input clock control
        .CLKFBIN             (), //mmcm_fb 反馈时钟输入，不连接表示使用内部反馈
        .CLKIN1              (clk_100mhz_bufg), // 主输入时钟，来自BUFG
        .CLKIN2              (1'b0), // 辅助输入时钟，不使用
        // Other control and status signals
        .LOCKED              (mmcm_locked), // MMCM是否锁定
        .PWRDWN              (1'b0), // 电源关闭信号，0表示一直开启
        .RST                 (~rst_mmcm_n), // 复位信号
        // 时钟动态校准和停止检测
        .CDDCDONE            (),
        .CLKFBSTOPPED        (),
        .CLKINSTOPPED        (),
        // 动态配置，不使用
        .DO                  (),
        .DRDY                (),
        .CDDCREQ             (1'b0),
        .CLKINSEL            (1'b1),
        .DADDR               (7'b0),
        .DCLK                (1'b0),
        .DEN                 (1'b0),
        .DI                  (16'b0),
        .DWE                 (1'b0),
        // 相位控制，不使用
        .PSCLK               (1'b0),
        .PSEN                (1'b0),
        .PSINCDEC            (1'b0),
        .PSDONE              ()
    );

    // 分频后的时钟连接到全局缓冲
    BUFG clk_450mhz_bufg_i (
        .I(clk_450mhz),
        .O(clk_450mhz_bufg)
    );
    
    localparam HBM_DATA_WIDTH = 256;
    localparam HBM_ADDR_WIDTH_PER_AXI_PORT = 23; // address width per AXI ports
    localparam REQ_TYPE_WIDTH = 1;
    localparam BURST_SIZE = 5;
    localparam BURST_LENGTH = 4;
    localparam AXI_PORT_NUM = 16; // number of active AXI ports
    localparam MAX_AXI_PORT_NUM = 16; // maximum of AXI ports
    localparam AXI_PORT_WIDTH = 4;
    localparam STACK_WIDTH = 1;
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH;
    localparam AXI_ADDR_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + AXI_PORT_WIDTH + STACK_WIDTH + BURST_SIZE;

    wire DRAM_0_STAT_CATTRIP;
    wire [6:0] DRAM_0_STAT_TEMP;

    // write addr
    wire [AXI_ADDR_WIDTH-1:0] axi_awaddr [0:MAX_AXI_PORT_NUM-1];
    wire axi_awvalid [0:MAX_AXI_PORT_NUM-1];
    wire [3:0] axi_awlen [0:MAX_AXI_PORT_NUM-1];
    wire [1:0] axi_awburst [0:MAX_AXI_PORT_NUM-1];
    wire [5:0] axi_awid [0:MAX_AXI_PORT_NUM-1];
    wire [2:0] axi_awsize [0:MAX_AXI_PORT_NUM-1];
    wire axi_awready [0:MAX_AXI_PORT_NUM-1];
    // write data
    wire [HBM_DATA_WIDTH-1:0] axi_wdata [0:MAX_AXI_PORT_NUM-1];
    wire axi_wlast [0:MAX_AXI_PORT_NUM-1];
    wire [HBM_DATA_WIDTH/8-1:0] axi_wstrb [0:MAX_AXI_PORT_NUM-1];
    wire axi_wvalid [0:MAX_AXI_PORT_NUM-1];
    wire axi_wready [0:MAX_AXI_PORT_NUM-1];
    // write response
    wire axi_bready [0:MAX_AXI_PORT_NUM-1];
    wire [5:0] axi_bid [0:MAX_AXI_PORT_NUM-1];
    wire [1:0] axi_bresp [0:MAX_AXI_PORT_NUM-1];
    wire axi_bvalid [0:MAX_AXI_PORT_NUM-1];
    // read addr
    wire [AXI_ADDR_WIDTH-1:0] axi_araddr [0:MAX_AXI_PORT_NUM-1];
    wire axi_arvalid [0:MAX_AXI_PORT_NUM-1];
    wire [3:0] axi_arlen [0:MAX_AXI_PORT_NUM-1];
    wire [1:0] axi_arburst [0:MAX_AXI_PORT_NUM-1];
    wire [5:0] axi_arid [0:MAX_AXI_PORT_NUM-1];
    wire [2:0] axi_arsize [0:MAX_AXI_PORT_NUM-1];
    wire axi_arready [0:MAX_AXI_PORT_NUM-1];
    // read response
    wire axi_rready [0:MAX_AXI_PORT_NUM-1];
    wire [5:0] axi_rid [0:MAX_AXI_PORT_NUM-1];
    wire [HBM_DATA_WIDTH-1:0] axi_rdata [0:MAX_AXI_PORT_NUM-1];
    wire [1:0] axi_rresp [0:MAX_AXI_PORT_NUM-1];
    wire axi_rlast [0:MAX_AXI_PORT_NUM-1];
    wire axi_rvalid [0:MAX_AXI_PORT_NUM-1];

    // APB
    wire [31:0] APB_0_PWDATA = 32'h0;
    wire [21:0] APB_0_PADDR = 22'h0;
    wire APB_0_PENABLE = 1'b0;
    wire APB_0_PSEL = 1'b0;
    wire APB_0_PWRITE = 1'b0;
    wire [31:0] APB_0_PRDATA;
    wire APB_0_PREADY;
    wire APB_0_PSLVERR;

    wire apb_complete_0;
    reg apb_complete_0_r1 = 0;
    reg apb_complete_0_r2 = 0;

    always @(posedge clk_450mhz_bufg) begin
        apb_complete_0_r1 <= apb_complete_0;
        apb_complete_0_r2 <= apb_complete_0_r1;
    end

    // start
    wire tg_running [0:AXI_PORT_NUM-1];
    reg start_traffic = 0;
    reg stop_traffic = 0;
    reg [15:0] start_cnt = 16'h0000;
    reg hbm_running = 1;

    integer i;
    always @(*) begin
        hbm_running = 1;
        for (i = 0; i < AXI_PORT_NUM; i++) begin
            if ((~apb_complete_0_r2) || (~tg_running[i])) begin
                hbm_running = 0;
                break;
            end
        end
    end

    always @(posedge clk_450mhz_bufg) begin
        if (~sys_rst_450_n) begin
            start_cnt <= 0;
            start_traffic <= 0;
            stop_traffic <= 1;
        end
        else begin
            if (~hbm_running) begin
                start_cnt <= 0;
                start_traffic <= 0;
                stop_traffic <= 1;
            end
            else if (start_cnt < 16'd1000) begin
                start_cnt <= start_cnt + 1;
                start_traffic <= 0;
                stop_traffic <= 1;
            end
            else begin
                start_cnt <= start_cnt;
                stop_traffic <= 0;
                start_traffic <= 1;
            end
        end
    end

    // reset tree
    (* keep = "true" *) reg rst_axi_g0_n;
    (* keep = "true" *) reg rst_axi_g1_n;
    (* keep = "true" *) reg rst_axi_g2_n;
    (* keep = "true" *) reg rst_axi_g3_n;

    (* keep = "true" *) reg rst_axi_g0_p0_n;
    (* keep = "true" *) reg rst_axi_g0_p1_n;
    (* keep = "true" *) reg rst_axi_g0_p2_n;
    (* keep = "true" *) reg rst_axi_g0_p3_n;
    (* keep = "true" *) reg rst_axi_g1_p0_n;
    (* keep = "true" *) reg rst_axi_g1_p1_n;
    (* keep = "true" *) reg rst_axi_g1_p2_n;
    (* keep = "true" *) reg rst_axi_g1_p3_n;
    (* keep = "true" *) reg rst_axi_g2_p0_n;
    (* keep = "true" *) reg rst_axi_g2_p1_n;
    (* keep = "true" *) reg rst_axi_g2_p2_n;
    (* keep = "true" *) reg rst_axi_g2_p3_n;
    (* keep = "true" *) reg rst_axi_g3_p0_n;
    (* keep = "true" *) reg rst_axi_g3_p1_n;
    (* keep = "true" *) reg rst_axi_g3_p2_n;
    (* keep = "true" *) reg rst_axi_g3_p3_n;

    always @(posedge clk_450mhz_bufg) begin
        rst_axi_g0_n <= sys_rst_450_n;
        rst_axi_g0_p0_n <= rst_axi_g0_n;
        rst_axi_g0_p1_n <= rst_axi_g0_n;
        rst_axi_g0_p2_n <= rst_axi_g0_n;
        rst_axi_g0_p3_n <= rst_axi_g0_n;
    end

    always @(posedge clk_450mhz_bufg) begin
        rst_axi_g1_n <= sys_rst_450_n;
        rst_axi_g1_p0_n <= rst_axi_g1_n;
        rst_axi_g1_p1_n <= rst_axi_g1_n;
        rst_axi_g1_p2_n <= rst_axi_g1_n;
        rst_axi_g1_p3_n <= rst_axi_g1_n;
    end

    always @(posedge clk_450mhz_bufg) begin
        rst_axi_g2_n <= sys_rst_450_n;
        rst_axi_g2_p0_n <= rst_axi_g2_n;
        rst_axi_g2_p1_n <= rst_axi_g2_n;
        rst_axi_g2_p2_n <= rst_axi_g2_n;
        rst_axi_g2_p3_n <= rst_axi_g2_n;
    end

    always @(posedge clk_450mhz_bufg) begin
        rst_axi_g3_n <= sys_rst_450_n;
        rst_axi_g3_p0_n <= rst_axi_g3_n;
        rst_axi_g3_p1_n <= rst_axi_g3_n;
        rst_axi_g3_p2_n <= rst_axi_g3_n;
        rst_axi_g3_p3_n <= rst_axi_g3_n;
    end

    (* keep = "true" *) reg rst_axi_n [0:MAX_AXI_PORT_NUM-1];

    always @(posedge clk_450mhz_bufg) begin
        rst_axi_n[0] <= rst_axi_g0_p0_n;
        rst_axi_n[1] <= rst_axi_g0_p1_n;
        rst_axi_n[2] <= rst_axi_g0_p2_n;
        rst_axi_n[3] <= rst_axi_g0_p3_n;
        rst_axi_n[4] <= rst_axi_g1_p0_n;
        rst_axi_n[5] <= rst_axi_g1_p1_n;
        rst_axi_n[6] <= rst_axi_g1_p2_n;
        rst_axi_n[7] <= rst_axi_g1_p3_n;
        rst_axi_n[8] <= rst_axi_g2_p0_n;
        rst_axi_n[9] <= rst_axi_g2_p1_n;
        rst_axi_n[10] <= rst_axi_g2_p2_n;
        rst_axi_n[11] <= rst_axi_g2_p3_n;
        rst_axi_n[12] <= rst_axi_g3_p0_n;
        rst_axi_n[13] <= rst_axi_g3_p1_n;
        rst_axi_n[14] <= rst_axi_g3_p2_n;
        rst_axi_n[15] <= rst_axi_g3_p3_n; 
    end

    // linear 32B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(256),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(0)
    ) hbm_traffic_generator_0_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[0]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[0]),
        .axi_awvalid(axi_awvalid[0]),
        .axi_awid(axi_awid[0]),
        .axi_awready(axi_awready[0]),
        .axi_awburst(axi_awburst[0]),
        .axi_awsize(axi_awsize[0]),
        .axi_awlen(axi_awlen[0]),
        // write data
        .axi_wdata(axi_wdata[0]),
        .axi_wstrb(axi_wstrb[0]),
        .axi_wlast(axi_wlast[0]),
        .axi_wvalid(axi_wvalid[0]),
        .axi_wready(axi_wready[0]),
        // write response
        .axi_bready(axi_bready[0]),
        .axi_bid(axi_bid[0]),
        .axi_bresp(axi_bresp[0]),
        .axi_bvalid(axi_bvalid[0]),
        // read address channel
        .axi_araddr(axi_araddr[0]),
        .axi_arvalid(axi_arvalid[0]),
        .axi_arid(axi_arid[0]),
        .axi_arready(axi_arready[0]),
        .axi_arburst(axi_arburst[0]),
        .axi_arsize(axi_arsize[0]),
        .axi_arlen(axi_arlen[0]),
        // read data
        .axi_rready(axi_rready[0]),
        .axi_rid(axi_rid[0]),
        .axi_rdata(axi_rdata[0]),
        .axi_rresp(axi_rresp[0]),
        .axi_rlast(axi_rlast[0]),
        .axi_rvalid(axi_rvalid[0]),
        .running(tg_running[0])
    );

    // linear 64B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(512),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(1)
    ) hbm_traffic_generator_1_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[1]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[1]),
        .axi_awvalid(axi_awvalid[1]),
        .axi_awid(axi_awid[1]),
        .axi_awready(axi_awready[1]),
        .axi_awburst(axi_awburst[1]),
        .axi_awsize(axi_awsize[1]),
        .axi_awlen(axi_awlen[1]),
        // write data
        .axi_wdata(axi_wdata[1]),
        .axi_wstrb(axi_wstrb[1]),
        .axi_wlast(axi_wlast[1]),
        .axi_wvalid(axi_wvalid[1]),
        .axi_wready(axi_wready[1]),
        // write response
        .axi_bready(axi_bready[1]),
        .axi_bid(axi_bid[1]),
        .axi_bresp(axi_bresp[1]),
        .axi_bvalid(axi_bvalid[1]),
        // read address channel
        .axi_araddr(axi_araddr[1]),
        .axi_arvalid(axi_arvalid[1]),
        .axi_arid(axi_arid[1]),
        .axi_arready(axi_arready[1]),
        .axi_arburst(axi_arburst[1]),
        .axi_arsize(axi_arsize[1]),
        .axi_arlen(axi_arlen[1]),
        // read data
        .axi_rready(axi_rready[1]),
        .axi_rid(axi_rid[1]),
        .axi_rdata(axi_rdata[1]),
        .axi_rresp(axi_rresp[1]),
        .axi_rlast(axi_rlast[1]),
        .axi_rvalid(axi_rvalid[1]),
        .running(tg_running[1])
    );

    // linear 128B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(1024),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(2)
    ) hbm_traffic_generator_2_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[2]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[2]),
        .axi_awvalid(axi_awvalid[2]),
        .axi_awid(axi_awid[2]),
        .axi_awready(axi_awready[2]),
        .axi_awburst(axi_awburst[2]),
        .axi_awsize(axi_awsize[2]),
        .axi_awlen(axi_awlen[2]),
        // write data
        .axi_wdata(axi_wdata[2]),
        .axi_wstrb(axi_wstrb[2]),
        .axi_wlast(axi_wlast[2]),
        .axi_wvalid(axi_wvalid[2]),
        .axi_wready(axi_wready[2]),
        // write response
        .axi_bready(axi_bready[2]),
        .axi_bid(axi_bid[2]),
        .axi_bresp(axi_bresp[2]),
        .axi_bvalid(axi_bvalid[2]),
        // read address channel
        .axi_araddr(axi_araddr[2]),
        .axi_arvalid(axi_arvalid[2]),
        .axi_arid(axi_arid[2]),
        .axi_arready(axi_arready[2]),
        .axi_arburst(axi_arburst[2]),
        .axi_arsize(axi_arsize[2]),
        .axi_arlen(axi_arlen[2]),
        // read data
        .axi_rready(axi_rready[2]),
        .axi_rid(axi_rid[2]),
        .axi_rdata(axi_rdata[2]),
        .axi_rresp(axi_rresp[2]),
        .axi_rlast(axi_rlast[2]),
        .axi_rvalid(axi_rvalid[2]),
        .running(tg_running[2])
    );

    // linear 256B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(2048),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(3)
    ) hbm_traffic_generator_3_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[3]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[3]),
        .axi_awvalid(axi_awvalid[3]),
        .axi_awid(axi_awid[3]),
        .axi_awready(axi_awready[3]),
        .axi_awburst(axi_awburst[3]),
        .axi_awsize(axi_awsize[3]),
        .axi_awlen(axi_awlen[3]),
        // write data
        .axi_wdata(axi_wdata[3]),
        .axi_wstrb(axi_wstrb[3]),
        .axi_wlast(axi_wlast[3]),
        .axi_wvalid(axi_wvalid[3]),
        .axi_wready(axi_wready[3]),
        // write response
        .axi_bready(axi_bready[3]),
        .axi_bid(axi_bid[3]),
        .axi_bresp(axi_bresp[3]),
        .axi_bvalid(axi_bvalid[3]),
        // read address channel
        .axi_araddr(axi_araddr[3]),
        .axi_arvalid(axi_arvalid[3]),
        .axi_arid(axi_arid[3]),
        .axi_arready(axi_arready[3]),
        .axi_arburst(axi_arburst[3]),
        .axi_arsize(axi_arsize[3]),
        .axi_arlen(axi_arlen[3]),
        // read data
        .axi_rready(axi_rready[3]),
        .axi_rid(axi_rid[3]),
        .axi_rdata(axi_rdata[3]),
        .axi_rresp(axi_rresp[3]),
        .axi_rlast(axi_rlast[3]),
        .axi_rvalid(axi_rvalid[3]),
        .running(tg_running[3])
    );

    // linear 512B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(4)
    ) hbm_traffic_generator_4_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[4]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[4]),
        .axi_awvalid(axi_awvalid[4]),
        .axi_awid(axi_awid[4]),
        .axi_awready(axi_awready[4]),
        .axi_awburst(axi_awburst[4]),
        .axi_awsize(axi_awsize[4]),
        .axi_awlen(axi_awlen[4]),
        // write data
        .axi_wdata(axi_wdata[4]),
        .axi_wstrb(axi_wstrb[4]),
        .axi_wlast(axi_wlast[4]),
        .axi_wvalid(axi_wvalid[4]),
        .axi_wready(axi_wready[4]),
        // write response
        .axi_bready(axi_bready[4]),
        .axi_bid(axi_bid[4]),
        .axi_bresp(axi_bresp[4]),
        .axi_bvalid(axi_bvalid[4]),
        // read address channel
        .axi_araddr(axi_araddr[4]),
        .axi_arvalid(axi_arvalid[4]),
        .axi_arid(axi_arid[4]),
        .axi_arready(axi_arready[4]),
        .axi_arburst(axi_arburst[4]),
        .axi_arsize(axi_arsize[4]),
        .axi_arlen(axi_arlen[4]),
        // read data
        .axi_rready(axi_rready[4]),
        .axi_rid(axi_rid[4]),
        .axi_rdata(axi_rdata[4]),
        .axi_rresp(axi_rresp[4]),
        .axi_rlast(axi_rlast[4]),
        .axi_rvalid(axi_rvalid[4]),
        .running(tg_running[4])
    );

    // linear 1KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .MODE("WR"),
        .BATCH_SIZE(2),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(5)
    ) hbm_traffic_generator_5_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[5]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[5]),
        .axi_awvalid(axi_awvalid[5]),
        .axi_awid(axi_awid[5]),
        .axi_awready(axi_awready[5]),
        .axi_awburst(axi_awburst[5]),
        .axi_awsize(axi_awsize[5]),
        .axi_awlen(axi_awlen[5]),
        // write data
        .axi_wdata(axi_wdata[5]),
        .axi_wstrb(axi_wstrb[5]),
        .axi_wlast(axi_wlast[5]),
        .axi_wvalid(axi_wvalid[5]),
        .axi_wready(axi_wready[5]),
        // write response
        .axi_bready(axi_bready[5]),
        .axi_bid(axi_bid[5]),
        .axi_bresp(axi_bresp[5]),
        .axi_bvalid(axi_bvalid[5]),
        // read address channel
        .axi_araddr(axi_araddr[5]),
        .axi_arvalid(axi_arvalid[5]),
        .axi_arid(axi_arid[5]),
        .axi_arready(axi_arready[5]),
        .axi_arburst(axi_arburst[5]),
        .axi_arsize(axi_arsize[5]),
        .axi_arlen(axi_arlen[5]),
        // read data
        .axi_rready(axi_rready[5]),
        .axi_rid(axi_rid[5]),
        .axi_rdata(axi_rdata[5]),
        .axi_rresp(axi_rresp[5]),
        .axi_rlast(axi_rlast[5]),
        .axi_rvalid(axi_rvalid[5]),
        .running(tg_running[5])
    );

    // linear 2KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .MODE("WR"),
        .BATCH_SIZE(4),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(6)
    ) hbm_traffic_generator_6_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[6]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[6]),
        .axi_awvalid(axi_awvalid[6]),
        .axi_awid(axi_awid[6]),
        .axi_awready(axi_awready[6]),
        .axi_awburst(axi_awburst[6]),
        .axi_awsize(axi_awsize[6]),
        .axi_awlen(axi_awlen[6]),
        // write data
        .axi_wdata(axi_wdata[6]),
        .axi_wstrb(axi_wstrb[6]),
        .axi_wlast(axi_wlast[6]),
        .axi_wvalid(axi_wvalid[6]),
        .axi_wready(axi_wready[6]),
        // write response
        .axi_bready(axi_bready[6]),
        .axi_bid(axi_bid[6]),
        .axi_bresp(axi_bresp[6]),
        .axi_bvalid(axi_bvalid[6]),
        // read address channel
        .axi_araddr(axi_araddr[6]),
        .axi_arvalid(axi_arvalid[6]),
        .axi_arid(axi_arid[6]),
        .axi_arready(axi_arready[6]),
        .axi_arburst(axi_arburst[6]),
        .axi_arsize(axi_arsize[6]),
        .axi_arlen(axi_arlen[6]),
        // read data
        .axi_rready(axi_rready[6]),
        .axi_rid(axi_rid[6]),
        .axi_rdata(axi_rdata[6]),
        .axi_rresp(axi_rresp[6]),
        .axi_rlast(axi_rlast[6]),
        .axi_rvalid(axi_rvalid[6]),
        .running(tg_running[6])
    );

    wire [63:0] d_w_cnt;
    wire [63:0] d_aw_cnt;

    // linear 4KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .MODE("WR"),
        .BATCH_SIZE(8),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(7)
    ) hbm_traffic_generator_7_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[7]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[7]),
        .axi_awvalid(axi_awvalid[7]),
        .axi_awid(axi_awid[7]),
        .axi_awready(axi_awready[7]),
        .axi_awburst(axi_awburst[7]),
        .axi_awsize(axi_awsize[7]),
        .axi_awlen(axi_awlen[7]),
        // write data
        .axi_wdata(axi_wdata[7]),
        .axi_wstrb(axi_wstrb[7]),
        .axi_wlast(axi_wlast[7]),
        .axi_wvalid(axi_wvalid[7]),
        .axi_wready(axi_wready[7]),
        // write response
        .axi_bready(axi_bready[7]),
        .axi_bid(axi_bid[7]),
        .axi_bresp(axi_bresp[7]),
        .axi_bvalid(axi_bvalid[7]),
        // read address channel
        .axi_araddr(axi_araddr[7]),
        .axi_arvalid(axi_arvalid[7]),
        .axi_arid(axi_arid[7]),
        .axi_arready(axi_arready[7]),
        .axi_arburst(axi_arburst[7]),
        .axi_arsize(axi_arsize[7]),
        .axi_arlen(axi_arlen[7]),
        // read data
        .axi_rready(axi_rready[7]),
        .axi_rid(axi_rid[7]),
        .axi_rdata(axi_rdata[7]),
        .axi_rresp(axi_rresp[7]),
        .axi_rlast(axi_rlast[7]),
        .axi_rvalid(axi_rvalid[7]),
        .running(tg_running[7]),
        .d_w_cnt(d_w_cnt),
        .d_aw_cnt(d_aw_cnt)
    );

    // linear 32B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(256),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(8)
    ) hbm_traffic_generator_8_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[8]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[8]),
        .axi_awvalid(axi_awvalid[8]),
        .axi_awid(axi_awid[8]),
        .axi_awready(axi_awready[8]),
        .axi_awburst(axi_awburst[8]),
        .axi_awsize(axi_awsize[8]),
        .axi_awlen(axi_awlen[8]),
        // write data
        .axi_wdata(axi_wdata[8]),
        .axi_wstrb(axi_wstrb[8]),
        .axi_wlast(axi_wlast[8]),
        .axi_wvalid(axi_wvalid[8]),
        .axi_wready(axi_wready[8]),
        // write response
        .axi_bready(axi_bready[8]),
        .axi_bid(axi_bid[8]),
        .axi_bresp(axi_bresp[8]),
        .axi_bvalid(axi_bvalid[8]),
        // read address channel
        .axi_araddr(axi_araddr[8]),
        .axi_arvalid(axi_arvalid[8]),
        .axi_arid(axi_arid[8]),
        .axi_arready(axi_arready[8]),
        .axi_arburst(axi_arburst[8]),
        .axi_arsize(axi_arsize[8]),
        .axi_arlen(axi_arlen[8]),
        // read data
        .axi_rready(axi_rready[8]),
        .axi_rid(axi_rid[8]),
        .axi_rdata(axi_rdata[8]),
        .axi_rresp(axi_rresp[8]),
        .axi_rlast(axi_rlast[8]),
        .axi_rvalid(axi_rvalid[8]),
        .running(tg_running[8])
    );

    // linear 64B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(512),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(9)
    ) hbm_traffic_generator_9_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[9]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[9]),
        .axi_awvalid(axi_awvalid[9]),
        .axi_awid(axi_awid[9]),
        .axi_awready(axi_awready[9]),
        .axi_awburst(axi_awburst[9]),
        .axi_awsize(axi_awsize[9]),
        .axi_awlen(axi_awlen[9]),
        // write data
        .axi_wdata(axi_wdata[9]),
        .axi_wstrb(axi_wstrb[9]),
        .axi_wlast(axi_wlast[9]),
        .axi_wvalid(axi_wvalid[9]),
        .axi_wready(axi_wready[9]),
        // write response
        .axi_bready(axi_bready[9]),
        .axi_bid(axi_bid[9]),
        .axi_bresp(axi_bresp[9]),
        .axi_bvalid(axi_bvalid[9]),
        // read address channel
        .axi_araddr(axi_araddr[9]),
        .axi_arvalid(axi_arvalid[9]),
        .axi_arid(axi_arid[9]),
        .axi_arready(axi_arready[9]),
        .axi_arburst(axi_arburst[9]),
        .axi_arsize(axi_arsize[9]),
        .axi_arlen(axi_arlen[9]),
        // read data
        .axi_rready(axi_rready[9]),
        .axi_rid(axi_rid[9]),
        .axi_rdata(axi_rdata[9]),
        .axi_rresp(axi_rresp[9]),
        .axi_rlast(axi_rlast[9]),
        .axi_rvalid(axi_rvalid[9]),
        .running(tg_running[9])
    );
    
    // random 128B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(1024),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(10)
    ) hbm_traffic_generator_10_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[10]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[10]),
        .axi_awvalid(axi_awvalid[10]),
        .axi_awid(axi_awid[10]),
        .axi_awready(axi_awready[10]),
        .axi_awburst(axi_awburst[10]),
        .axi_awsize(axi_awsize[10]),
        .axi_awlen(axi_awlen[10]),
        // write data
        .axi_wdata(axi_wdata[10]),
        .axi_wstrb(axi_wstrb[10]),
        .axi_wlast(axi_wlast[10]),
        .axi_wvalid(axi_wvalid[10]),
        .axi_wready(axi_wready[10]),
        // write response
        .axi_bready(axi_bready[10]),
        .axi_bid(axi_bid[10]),
        .axi_bresp(axi_bresp[10]),
        .axi_bvalid(axi_bvalid[10]),
        // read address channel
        .axi_araddr(axi_araddr[10]),
        .axi_arvalid(axi_arvalid[10]),
        .axi_arid(axi_arid[10]),
        .axi_arready(axi_arready[10]),
        .axi_arburst(axi_arburst[10]),
        .axi_arsize(axi_arsize[10]),
        .axi_arlen(axi_arlen[10]),
        // read data
        .axi_rready(axi_rready[10]),
        .axi_rid(axi_rid[10]),
        .axi_rdata(axi_rdata[10]),
        .axi_rresp(axi_rresp[10]),
        .axi_rlast(axi_rlast[10]),
        .axi_rvalid(axi_rvalid[10]),
        .running(tg_running[10])
    );

    // random 256B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(2048),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(11)
    ) hbm_traffic_generator_11_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[11]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[11]),
        .axi_awvalid(axi_awvalid[11]),
        .axi_awid(axi_awid[11]),
        .axi_awready(axi_awready[11]),
        .axi_awburst(axi_awburst[11]),
        .axi_awsize(axi_awsize[11]),
        .axi_awlen(axi_awlen[11]),
        // write data
        .axi_wdata(axi_wdata[11]),
        .axi_wstrb(axi_wstrb[11]),
        .axi_wlast(axi_wlast[11]),
        .axi_wvalid(axi_wvalid[11]),
        .axi_wready(axi_wready[11]),
        // write response
        .axi_bready(axi_bready[11]),
        .axi_bid(axi_bid[11]),
        .axi_bresp(axi_bresp[11]),
        .axi_bvalid(axi_bvalid[11]),
        // read address channel
        .axi_araddr(axi_araddr[11]),
        .axi_arvalid(axi_arvalid[11]),
        .axi_arid(axi_arid[11]),
        .axi_arready(axi_arready[11]),
        .axi_arburst(axi_arburst[11]),
        .axi_arsize(axi_arsize[11]),
        .axi_arlen(axi_arlen[11]),
        // read data
        .axi_rready(axi_rready[11]),
        .axi_rid(axi_rid[11]),
        .axi_rdata(axi_rdata[11]),
        .axi_rresp(axi_rresp[11]),
        .axi_rlast(axi_rlast[11]),
        .axi_rvalid(axi_rvalid[11]),
        .running(tg_running[11])
    );

    // random 512B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .MODE("WR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(12)
    ) hbm_traffic_generator_12_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[12]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[12]),
        .axi_awvalid(axi_awvalid[12]),
        .axi_awid(axi_awid[12]),
        .axi_awready(axi_awready[12]),
        .axi_awburst(axi_awburst[12]),
        .axi_awsize(axi_awsize[12]),
        .axi_awlen(axi_awlen[12]),
        // write data
        .axi_wdata(axi_wdata[12]),
        .axi_wstrb(axi_wstrb[12]),
        .axi_wlast(axi_wlast[12]),
        .axi_wvalid(axi_wvalid[12]),
        .axi_wready(axi_wready[12]),
        // write response
        .axi_bready(axi_bready[12]),
        .axi_bid(axi_bid[12]),
        .axi_bresp(axi_bresp[12]),
        .axi_bvalid(axi_bvalid[12]),
        // read address channel
        .axi_araddr(axi_araddr[12]),
        .axi_arvalid(axi_arvalid[12]),
        .axi_arid(axi_arid[12]),
        .axi_arready(axi_arready[12]),
        .axi_arburst(axi_arburst[12]),
        .axi_arsize(axi_arsize[12]),
        .axi_arlen(axi_arlen[12]),
        // read data
        .axi_rready(axi_rready[12]),
        .axi_rid(axi_rid[12]),
        .axi_rdata(axi_rdata[12]),
        .axi_rresp(axi_rresp[12]),
        .axi_rlast(axi_rlast[12]),
        .axi_rvalid(axi_rvalid[12]),
        .running(tg_running[12])
    );

    // random 1KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .MODE("WR"),
        .BATCH_SIZE(2),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(13)
    ) hbm_traffic_generator_13_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[13]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[13]),
        .axi_awvalid(axi_awvalid[13]),
        .axi_awid(axi_awid[13]),
        .axi_awready(axi_awready[13]),
        .axi_awburst(axi_awburst[13]),
        .axi_awsize(axi_awsize[13]),
        .axi_awlen(axi_awlen[13]),
        // write data
        .axi_wdata(axi_wdata[13]),
        .axi_wstrb(axi_wstrb[13]),
        .axi_wlast(axi_wlast[13]),
        .axi_wvalid(axi_wvalid[13]),
        .axi_wready(axi_wready[13]),
        // write response
        .axi_bready(axi_bready[13]),
        .axi_bid(axi_bid[13]),
        .axi_bresp(axi_bresp[13]),
        .axi_bvalid(axi_bvalid[13]),
        // read address channel
        .axi_araddr(axi_araddr[13]),
        .axi_arvalid(axi_arvalid[13]),
        .axi_arid(axi_arid[13]),
        .axi_arready(axi_arready[13]),
        .axi_arburst(axi_arburst[13]),
        .axi_arsize(axi_arsize[13]),
        .axi_arlen(axi_arlen[13]),
        // read data
        .axi_rready(axi_rready[13]),
        .axi_rid(axi_rid[13]),
        .axi_rdata(axi_rdata[13]),
        .axi_rresp(axi_rresp[13]),
        .axi_rlast(axi_rlast[13]),
        .axi_rvalid(axi_rvalid[13]),
        .running(tg_running[13])
    );

    // random 2KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .MODE("WR"),
        .BATCH_SIZE(4),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(14)
    ) hbm_traffic_generator_14_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[14]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[14]),
        .axi_awvalid(axi_awvalid[14]),
        .axi_awid(axi_awid[14]),
        .axi_awready(axi_awready[14]),
        .axi_awburst(axi_awburst[14]),
        .axi_awsize(axi_awsize[14]),
        .axi_awlen(axi_awlen[14]),
        // write data
        .axi_wdata(axi_wdata[14]),
        .axi_wstrb(axi_wstrb[14]),
        .axi_wlast(axi_wlast[14]),
        .axi_wvalid(axi_wvalid[14]),
        .axi_wready(axi_wready[14]),
        // write response
        .axi_bready(axi_bready[14]),
        .axi_bid(axi_bid[14]),
        .axi_bresp(axi_bresp[14]),
        .axi_bvalid(axi_bvalid[14]),
        // read address channel
        .axi_araddr(axi_araddr[14]),
        .axi_arvalid(axi_arvalid[14]),
        .axi_arid(axi_arid[14]),
        .axi_arready(axi_arready[14]),
        .axi_arburst(axi_arburst[14]),
        .axi_arsize(axi_arsize[14]),
        .axi_arlen(axi_arlen[14]),
        // read data
        .axi_rready(axi_rready[14]),
        .axi_rid(axi_rid[14]),
        .axi_rdata(axi_rdata[14]),
        .axi_rresp(axi_rresp[14]),
        .axi_rlast(axi_rlast[14]),
        .axi_rvalid(axi_rvalid[14]),
        .running(tg_running[14])
    );

    // random 4KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .MODE("WR"),
        .BATCH_SIZE(8),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .ID(15)
    ) hbm_traffic_generator_15_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(rst_axi_n[15]),
        // start traffic
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // prbs
        .prbs_seed(23'h123456),
        // axi
        // write address
        .axi_awaddr(axi_awaddr[15]),
        .axi_awvalid(axi_awvalid[15]),
        .axi_awid(axi_awid[15]),
        .axi_awready(axi_awready[15]),
        .axi_awburst(axi_awburst[15]),
        .axi_awsize(axi_awsize[15]),
        .axi_awlen(axi_awlen[15]),
        // write data
        .axi_wdata(axi_wdata[15]),
        .axi_wstrb(axi_wstrb[15]),
        .axi_wlast(axi_wlast[15]),
        .axi_wvalid(axi_wvalid[15]),
        .axi_wready(axi_wready[15]),
        // write response
        .axi_bready(axi_bready[15]),
        .axi_bid(axi_bid[15]),
        .axi_bresp(axi_bresp[15]),
        .axi_bvalid(axi_bvalid[15]),
        // read address channel
        .axi_araddr(axi_araddr[15]),
        .axi_arvalid(axi_arvalid[15]),
        .axi_arid(axi_arid[15]),
        .axi_arready(axi_arready[15]),
        .axi_arburst(axi_arburst[15]),
        .axi_arsize(axi_arsize[15]),
        .axi_arlen(axi_arlen[15]),
        // read data
        .axi_rready(axi_rready[15]),
        .axi_rid(axi_rid[15]),
        .axi_rdata(axi_rdata[15]),
        .axi_rresp(axi_rresp[15]),
        .axi_rlast(axi_rlast[15]),
        .axi_rvalid(axi_rvalid[15]),
        .running(tg_running[15])
    );

    hbm_0 hbm_i (
        .HBM_REF_CLK_0(HBM_REF_CLK_0),
        // port 0 signals
        .AXI_00_ACLK(clk_450mhz_bufg),
        .AXI_00_ARESET_N(rst_axi_n[0]),
        .AXI_00_ARADDR(axi_araddr[0]),
        .AXI_00_ARBURST(axi_arburst[0]),
        .AXI_00_ARID(axi_arid[0]),
        .AXI_00_ARLEN(axi_arlen[0]),
        .AXI_00_ARREADY(axi_arready[0]),
        .AXI_00_ARSIZE(axi_arsize[0]),
        .AXI_00_ARVALID(axi_arvalid[0]),
        .AXI_00_AWADDR(axi_awaddr[0]),
        .AXI_00_AWBURST(axi_awburst[0]),
        .AXI_00_AWID(axi_awid[0]),
        .AXI_00_AWLEN(axi_awlen[0]),
        .AXI_00_AWREADY(axi_awready[0]),
        .AXI_00_AWSIZE(axi_awsize[0]),
        .AXI_00_AWVALID(axi_awvalid[0]),
        .AXI_00_BID(axi_bid[0]),
        .AXI_00_BREADY(axi_bready[0]),
        .AXI_00_BRESP(axi_bresp[0]),
        .AXI_00_BVALID(axi_bvalid[0]),
        .AXI_00_RDATA(axi_rdata[0]),
        .AXI_00_RID(axi_rid[0]),
        .AXI_00_RLAST(axi_rlast[0]),
        .AXI_00_RREADY(axi_rready[0]),
        .AXI_00_RRESP(axi_rresp[0]),
        .AXI_00_RVALID(axi_rvalid[0]),
        .AXI_00_WDATA(axi_wdata[0]),
        .AXI_00_WLAST(axi_wlast[0]),
        .AXI_00_WREADY(axi_wready[0]),
        .AXI_00_WSTRB(axi_wstrb[0]),
        .AXI_00_WVALID(axi_wvalid[0]),
        // port 1 signals
        .AXI_01_ACLK(clk_450mhz_bufg),
        .AXI_01_ARESET_N(rst_axi_n[1]),
        .AXI_01_ARADDR(axi_araddr[1]),
        .AXI_01_ARBURST(axi_arburst[1]),
        .AXI_01_ARID(axi_arid[1]),
        .AXI_01_ARLEN(axi_arlen[1]),
        .AXI_01_ARREADY(axi_arready[1]),
        .AXI_01_ARSIZE(axi_arsize[1]),
        .AXI_01_ARVALID(axi_arvalid[1]),
        .AXI_01_AWADDR(axi_awaddr[1]),
        .AXI_01_AWBURST(axi_awburst[1]),
        .AXI_01_AWID(axi_awid[1]),
        .AXI_01_AWLEN(axi_awlen[1]),
        .AXI_01_AWREADY(axi_awready[1]),
        .AXI_01_AWSIZE(axi_awsize[1]),
        .AXI_01_AWVALID(axi_awvalid[1]),
        .AXI_01_BID(axi_bid[1]),
        .AXI_01_BREADY(axi_bready[1]),
        .AXI_01_BRESP(axi_bresp[1]),
        .AXI_01_BVALID(axi_bvalid[1]),
        .AXI_01_RDATA(axi_rdata[1]),
        .AXI_01_RID(axi_rid[1]),
        .AXI_01_RLAST(axi_rlast[1]),
        .AXI_01_RREADY(axi_rready[1]),
        .AXI_01_RRESP(axi_rresp[1]),
        .AXI_01_RVALID(axi_rvalid[1]),
        .AXI_01_WDATA(axi_wdata[1]),
        .AXI_01_WLAST(axi_wlast[1]),
        .AXI_01_WREADY(axi_wready[1]),
        .AXI_01_WSTRB(axi_wstrb[1]),
        .AXI_01_WVALID(axi_wvalid[1]),
        // port 2 signals
        .AXI_02_ACLK(clk_450mhz_bufg),
        .AXI_02_ARESET_N(rst_axi_n[2]),
        .AXI_02_ARADDR(axi_araddr[2]),
        .AXI_02_ARBURST(axi_arburst[2]),
        .AXI_02_ARID(axi_arid[2]),
        .AXI_02_ARLEN(axi_arlen[2]),
        .AXI_02_ARREADY(axi_arready[2]),
        .AXI_02_ARSIZE(axi_arsize[2]),
        .AXI_02_ARVALID(axi_arvalid[2]),
        .AXI_02_AWADDR(axi_awaddr[2]),
        .AXI_02_AWBURST(axi_awburst[2]),
        .AXI_02_AWID(axi_awid[2]),
        .AXI_02_AWLEN(axi_awlen[2]),
        .AXI_02_AWREADY(axi_awready[2]),
        .AXI_02_AWSIZE(axi_awsize[2]),
        .AXI_02_AWVALID(axi_awvalid[2]),
        .AXI_02_BID(axi_bid[2]),
        .AXI_02_BREADY(axi_bready[2]),
        .AXI_02_BRESP(axi_bresp[2]),
        .AXI_02_BVALID(axi_bvalid[2]),
        .AXI_02_RDATA(axi_rdata[2]),
        .AXI_02_RID(axi_rid[2]),
        .AXI_02_RLAST(axi_rlast[2]),
        .AXI_02_RREADY(axi_rready[2]),
        .AXI_02_RRESP(axi_rresp[2]),
        .AXI_02_RVALID(axi_rvalid[2]),
        .AXI_02_WDATA(axi_wdata[2]),
        .AXI_02_WLAST(axi_wlast[2]),
        .AXI_02_WREADY(axi_wready[2]),
        .AXI_02_WSTRB(axi_wstrb[2]),
        .AXI_02_WVALID(axi_wvalid[2]),
        // port 3 signals
        .AXI_03_ACLK(clk_450mhz_bufg),
        .AXI_03_ARESET_N(rst_axi_n[3]),
        .AXI_03_ARADDR(axi_araddr[3]),
        .AXI_03_ARBURST(axi_arburst[3]),
        .AXI_03_ARID(axi_arid[3]),
        .AXI_03_ARLEN(axi_arlen[3]),
        .AXI_03_ARREADY(axi_arready[3]),
        .AXI_03_ARSIZE(axi_arsize[3]),
        .AXI_03_ARVALID(axi_arvalid[3]),
        .AXI_03_AWADDR(axi_awaddr[3]),
        .AXI_03_AWBURST(axi_awburst[3]),
        .AXI_03_AWID(axi_awid[3]),
        .AXI_03_AWLEN(axi_awlen[3]),
        .AXI_03_AWREADY(axi_awready[3]),
        .AXI_03_AWSIZE(axi_awsize[3]),
        .AXI_03_AWVALID(axi_awvalid[3]),
        .AXI_03_BID(axi_bid[3]),
        .AXI_03_BREADY(axi_bready[3]),
        .AXI_03_BRESP(axi_bresp[3]),
        .AXI_03_BVALID(axi_bvalid[3]),
        .AXI_03_RDATA(axi_rdata[3]),
        .AXI_03_RID(axi_rid[3]),
        .AXI_03_RLAST(axi_rlast[3]),
        .AXI_03_RREADY(axi_rready[3]),
        .AXI_03_RRESP(axi_rresp[3]),
        .AXI_03_RVALID(axi_rvalid[3]),
        .AXI_03_WDATA(axi_wdata[3]),
        .AXI_03_WLAST(axi_wlast[3]),
        .AXI_03_WREADY(axi_wready[3]),
        .AXI_03_WSTRB(axi_wstrb[3]),
        .AXI_03_WVALID(axi_wvalid[3]),
        // port 4 signals
        .AXI_04_ACLK(clk_450mhz_bufg),
        .AXI_04_ARESET_N(rst_axi_n[4]),
        .AXI_04_ARADDR(axi_araddr[4]),
        .AXI_04_ARBURST(axi_arburst[4]),
        .AXI_04_ARID(axi_arid[4]),
        .AXI_04_ARLEN(axi_arlen[4]),
        .AXI_04_ARREADY(axi_arready[4]),
        .AXI_04_ARSIZE(axi_arsize[4]),
        .AXI_04_ARVALID(axi_arvalid[4]),
        .AXI_04_AWADDR(axi_awaddr[4]),
        .AXI_04_AWBURST(axi_awburst[4]),
        .AXI_04_AWID(axi_awid[4]),
        .AXI_04_AWLEN(axi_awlen[4]),
        .AXI_04_AWREADY(axi_awready[4]),
        .AXI_04_AWSIZE(axi_awsize[4]),
        .AXI_04_AWVALID(axi_awvalid[4]),
        .AXI_04_BID(axi_bid[4]),
        .AXI_04_BREADY(axi_bready[4]),
        .AXI_04_BRESP(axi_bresp[4]),
        .AXI_04_BVALID(axi_bvalid[4]),
        .AXI_04_RDATA(axi_rdata[4]),
        .AXI_04_RID(axi_rid[4]),
        .AXI_04_RLAST(axi_rlast[4]),
        .AXI_04_RREADY(axi_rready[4]),
        .AXI_04_RRESP(axi_rresp[4]),
        .AXI_04_RVALID(axi_rvalid[4]),
        .AXI_04_WDATA(axi_wdata[4]),
        .AXI_04_WLAST(axi_wlast[4]),
        .AXI_04_WREADY(axi_wready[4]),
        .AXI_04_WSTRB(axi_wstrb[4]),
        .AXI_04_WVALID(axi_wvalid[4]),
        // port 5 signals
        .AXI_05_ACLK(clk_450mhz_bufg),
        .AXI_05_ARESET_N(rst_axi_n[5]),
        .AXI_05_ARADDR(axi_araddr[5]),
        .AXI_05_ARBURST(axi_arburst[5]),
        .AXI_05_ARID(axi_arid[5]),
        .AXI_05_ARLEN(axi_arlen[5]),
        .AXI_05_ARREADY(axi_arready[5]),
        .AXI_05_ARSIZE(axi_arsize[5]),
        .AXI_05_ARVALID(axi_arvalid[5]),
        .AXI_05_AWADDR(axi_awaddr[5]),
        .AXI_05_AWBURST(axi_awburst[5]),
        .AXI_05_AWID(axi_awid[5]),
        .AXI_05_AWLEN(axi_awlen[5]),
        .AXI_05_AWREADY(axi_awready[5]),
        .AXI_05_AWSIZE(axi_awsize[5]),
        .AXI_05_AWVALID(axi_awvalid[5]),
        .AXI_05_BID(axi_bid[5]),
        .AXI_05_BREADY(axi_bready[5]),
        .AXI_05_BRESP(axi_bresp[5]),
        .AXI_05_BVALID(axi_bvalid[5]),
        .AXI_05_RDATA(axi_rdata[5]),
        .AXI_05_RID(axi_rid[5]),
        .AXI_05_RLAST(axi_rlast[5]),
        .AXI_05_RREADY(axi_rready[5]),
        .AXI_05_RRESP(axi_rresp[5]),
        .AXI_05_RVALID(axi_rvalid[5]),
        .AXI_05_WDATA(axi_wdata[5]),
        .AXI_05_WLAST(axi_wlast[5]),
        .AXI_05_WREADY(axi_wready[5]),
        .AXI_05_WSTRB(axi_wstrb[5]),
        .AXI_05_WVALID(axi_wvalid[5]),
        // port 6 signals
        .AXI_06_ACLK(clk_450mhz_bufg),
        .AXI_06_ARESET_N(rst_axi_n[6]),
        .AXI_06_ARADDR(axi_araddr[6]),
        .AXI_06_ARBURST(axi_arburst[6]),
        .AXI_06_ARID(axi_arid[6]),
        .AXI_06_ARLEN(axi_arlen[6]),
        .AXI_06_ARREADY(axi_arready[6]),
        .AXI_06_ARSIZE(axi_arsize[6]),
        .AXI_06_ARVALID(axi_arvalid[6]),
        .AXI_06_AWADDR(axi_awaddr[6]),
        .AXI_06_AWBURST(axi_awburst[6]),
        .AXI_06_AWID(axi_awid[6]),
        .AXI_06_AWLEN(axi_awlen[6]),
        .AXI_06_AWREADY(axi_awready[6]),
        .AXI_06_AWSIZE(axi_awsize[6]),
        .AXI_06_AWVALID(axi_awvalid[6]),
        .AXI_06_BID(axi_bid[6]),
        .AXI_06_BREADY(axi_bready[6]),
        .AXI_06_BRESP(axi_bresp[6]),
        .AXI_06_BVALID(axi_bvalid[6]),
        .AXI_06_RDATA(axi_rdata[6]),
        .AXI_06_RID(axi_rid[6]),
        .AXI_06_RLAST(axi_rlast[6]),
        .AXI_06_RREADY(axi_rready[6]),
        .AXI_06_RRESP(axi_rresp[6]),
        .AXI_06_RVALID(axi_rvalid[6]),
        .AXI_06_WDATA(axi_wdata[6]),
        .AXI_06_WLAST(axi_wlast[6]),
        .AXI_06_WREADY(axi_wready[6]),
        .AXI_06_WSTRB(axi_wstrb[6]),
        .AXI_06_WVALID(axi_wvalid[6]),
        // port 7 signals
        .AXI_07_ACLK(clk_450mhz_bufg),
        .AXI_07_ARESET_N(rst_axi_n[7]),
        .AXI_07_ARADDR(axi_araddr[7]),
        .AXI_07_ARBURST(axi_arburst[7]),
        .AXI_07_ARID(axi_arid[7]),
        .AXI_07_ARLEN(axi_arlen[7]),
        .AXI_07_ARREADY(axi_arready[7]),
        .AXI_07_ARSIZE(axi_arsize[7]),
        .AXI_07_ARVALID(axi_arvalid[7]),
        .AXI_07_AWADDR(axi_awaddr[7]),
        .AXI_07_AWBURST(axi_awburst[7]),
        .AXI_07_AWID(axi_awid[7]),
        .AXI_07_AWLEN(axi_awlen[7]),
        .AXI_07_AWREADY(axi_awready[7]),
        .AXI_07_AWSIZE(axi_awsize[7]),
        .AXI_07_AWVALID(axi_awvalid[7]),
        .AXI_07_BID(axi_bid[7]),
        .AXI_07_BREADY(axi_bready[7]),
        .AXI_07_BRESP(axi_bresp[7]),
        .AXI_07_BVALID(axi_bvalid[7]),
        .AXI_07_RDATA(axi_rdata[7]),
        .AXI_07_RID(axi_rid[7]),
        .AXI_07_RLAST(axi_rlast[7]),
        .AXI_07_RREADY(axi_rready[7]),
        .AXI_07_RRESP(axi_rresp[7]),
        .AXI_07_RVALID(axi_rvalid[7]),
        .AXI_07_WDATA(axi_wdata[7]),
        .AXI_07_WLAST(axi_wlast[7]),
        .AXI_07_WREADY(axi_wready[7]),
        .AXI_07_WSTRB(axi_wstrb[7]),
        .AXI_07_WVALID(axi_wvalid[7]),
        // port 0 signals
        .AXI_08_ACLK(clk_450mhz_bufg),
        .AXI_08_ARESET_N(rst_axi_n[8]),
        .AXI_08_ARADDR(axi_araddr[8]),
        .AXI_08_ARBURST(axi_arburst[8]),
        .AXI_08_ARID(axi_arid[8]),
        .AXI_08_ARLEN(axi_arlen[8]),
        .AXI_08_ARREADY(axi_arready[8]),
        .AXI_08_ARSIZE(axi_arsize[8]),
        .AXI_08_ARVALID(axi_arvalid[8]),
        .AXI_08_AWADDR(axi_awaddr[8]),
        .AXI_08_AWBURST(axi_awburst[8]),
        .AXI_08_AWID(axi_awid[8]),
        .AXI_08_AWLEN(axi_awlen[8]),
        .AXI_08_AWREADY(axi_awready[8]),
        .AXI_08_AWSIZE(axi_awsize[8]),
        .AXI_08_AWVALID(axi_awvalid[8]),
        .AXI_08_BID(axi_bid[8]),
        .AXI_08_BREADY(axi_bready[8]),
        .AXI_08_BRESP(axi_bresp[8]),
        .AXI_08_BVALID(axi_bvalid[8]),
        .AXI_08_RDATA(axi_rdata[8]),
        .AXI_08_RID(axi_rid[8]),
        .AXI_08_RLAST(axi_rlast[8]),
        .AXI_08_RREADY(axi_rready[8]),
        .AXI_08_RRESP(axi_rresp[8]),
        .AXI_08_RVALID(axi_rvalid[8]),
        .AXI_08_WDATA(axi_wdata[8]),
        .AXI_08_WLAST(axi_wlast[8]),
        .AXI_08_WREADY(axi_wready[8]),
        .AXI_08_WSTRB(axi_wstrb[8]),
        .AXI_08_WVALID(axi_wvalid[8]),
        // port 9 signals
        .AXI_09_ACLK(clk_450mhz_bufg),
        .AXI_09_ARESET_N(rst_axi_n[9]),
        .AXI_09_ARADDR(axi_araddr[9]),
        .AXI_09_ARBURST(axi_arburst[9]),
        .AXI_09_ARID(axi_arid[9]),
        .AXI_09_ARLEN(axi_arlen[9]),
        .AXI_09_ARREADY(axi_arready[9]),
        .AXI_09_ARSIZE(axi_arsize[9]),
        .AXI_09_ARVALID(axi_arvalid[9]),
        .AXI_09_AWADDR(axi_awaddr[9]),
        .AXI_09_AWBURST(axi_awburst[9]),
        .AXI_09_AWID(axi_awid[9]),
        .AXI_09_AWLEN(axi_awlen[9]),
        .AXI_09_AWREADY(axi_awready[9]),
        .AXI_09_AWSIZE(axi_awsize[9]),
        .AXI_09_AWVALID(axi_awvalid[9]),
        .AXI_09_BID(axi_bid[9]),
        .AXI_09_BREADY(axi_bready[9]),
        .AXI_09_BRESP(axi_bresp[9]),
        .AXI_09_BVALID(axi_bvalid[9]),
        .AXI_09_RDATA(axi_rdata[9]),
        .AXI_09_RID(axi_rid[9]),
        .AXI_09_RLAST(axi_rlast[9]),
        .AXI_09_RREADY(axi_rready[9]),
        .AXI_09_RRESP(axi_rresp[9]),
        .AXI_09_RVALID(axi_rvalid[9]),
        .AXI_09_WDATA(axi_wdata[9]),
        .AXI_09_WLAST(axi_wlast[9]),
        .AXI_09_WREADY(axi_wready[9]),
        .AXI_09_WSTRB(axi_wstrb[9]),
        .AXI_09_WVALID(axi_wvalid[9]),
        // port 10 signals
        .AXI_10_ACLK(clk_450mhz_bufg),
        .AXI_10_ARESET_N(rst_axi_n[10]),
        .AXI_10_ARADDR(axi_araddr[10]),
        .AXI_10_ARBURST(axi_arburst[10]),
        .AXI_10_ARID(axi_arid[10]),
        .AXI_10_ARLEN(axi_arlen[10]),
        .AXI_10_ARREADY(axi_arready[10]),
        .AXI_10_ARSIZE(axi_arsize[10]),
        .AXI_10_ARVALID(axi_arvalid[10]),
        .AXI_10_AWADDR(axi_awaddr[10]),
        .AXI_10_AWBURST(axi_awburst[10]),
        .AXI_10_AWID(axi_awid[10]),
        .AXI_10_AWLEN(axi_awlen[10]),
        .AXI_10_AWREADY(axi_awready[10]),
        .AXI_10_AWSIZE(axi_awsize[10]),
        .AXI_10_AWVALID(axi_awvalid[10]),
        .AXI_10_BID(axi_bid[10]),
        .AXI_10_BREADY(axi_bready[10]),
        .AXI_10_BRESP(axi_bresp[10]),
        .AXI_10_BVALID(axi_bvalid[10]),
        .AXI_10_RDATA(axi_rdata[10]),
        .AXI_10_RID(axi_rid[10]),
        .AXI_10_RLAST(axi_rlast[10]),
        .AXI_10_RREADY(axi_rready[10]),
        .AXI_10_RRESP(axi_rresp[10]),
        .AXI_10_RVALID(axi_rvalid[10]),
        .AXI_10_WDATA(axi_wdata[10]),
        .AXI_10_WLAST(axi_wlast[10]),
        .AXI_10_WREADY(axi_wready[10]),
        .AXI_10_WSTRB(axi_wstrb[10]),
        .AXI_10_WVALID(axi_wvalid[10]),
        // port 11 signals
        .AXI_11_ACLK(clk_450mhz_bufg),
        .AXI_11_ARESET_N(rst_axi_n[11]),
        .AXI_11_ARADDR(axi_araddr[11]),
        .AXI_11_ARBURST(axi_arburst[11]),
        .AXI_11_ARID(axi_arid[11]),
        .AXI_11_ARLEN(axi_arlen[11]),
        .AXI_11_ARREADY(axi_arready[11]),
        .AXI_11_ARSIZE(axi_arsize[11]),
        .AXI_11_ARVALID(axi_arvalid[11]),
        .AXI_11_AWADDR(axi_awaddr[11]),
        .AXI_11_AWBURST(axi_awburst[11]),
        .AXI_11_AWID(axi_awid[11]),
        .AXI_11_AWLEN(axi_awlen[11]),
        .AXI_11_AWREADY(axi_awready[11]),
        .AXI_11_AWSIZE(axi_awsize[11]),
        .AXI_11_AWVALID(axi_awvalid[11]),
        .AXI_11_BID(axi_bid[11]),
        .AXI_11_BREADY(axi_bready[11]),
        .AXI_11_BRESP(axi_bresp[11]),
        .AXI_11_BVALID(axi_bvalid[11]),
        .AXI_11_RDATA(axi_rdata[11]),
        .AXI_11_RID(axi_rid[11]),
        .AXI_11_RLAST(axi_rlast[11]),
        .AXI_11_RREADY(axi_rready[11]),
        .AXI_11_RRESP(axi_rresp[11]),
        .AXI_11_RVALID(axi_rvalid[11]),
        .AXI_11_WDATA(axi_wdata[11]),
        .AXI_11_WLAST(axi_wlast[11]),
        .AXI_11_WREADY(axi_wready[11]),
        .AXI_11_WSTRB(axi_wstrb[11]),
        .AXI_11_WVALID(axi_wvalid[11]),
        // port 12 signals
        .AXI_12_ACLK(clk_450mhz_bufg),
        .AXI_12_ARESET_N(rst_axi_n[12]),
        .AXI_12_ARADDR(axi_araddr[12]),
        .AXI_12_ARBURST(axi_arburst[12]),
        .AXI_12_ARID(axi_arid[12]),
        .AXI_12_ARLEN(axi_arlen[12]),
        .AXI_12_ARREADY(axi_arready[12]),
        .AXI_12_ARSIZE(axi_arsize[12]),
        .AXI_12_ARVALID(axi_arvalid[12]),
        .AXI_12_AWADDR(axi_awaddr[12]),
        .AXI_12_AWBURST(axi_awburst[12]),
        .AXI_12_AWID(axi_awid[12]),
        .AXI_12_AWLEN(axi_awlen[12]),
        .AXI_12_AWREADY(axi_awready[12]),
        .AXI_12_AWSIZE(axi_awsize[12]),
        .AXI_12_AWVALID(axi_awvalid[12]),
        .AXI_12_BID(axi_bid[12]),
        .AXI_12_BREADY(axi_bready[12]),
        .AXI_12_BRESP(axi_bresp[12]),
        .AXI_12_BVALID(axi_bvalid[12]),
        .AXI_12_RDATA(axi_rdata[12]),
        .AXI_12_RID(axi_rid[12]),
        .AXI_12_RLAST(axi_rlast[12]),
        .AXI_12_RREADY(axi_rready[12]),
        .AXI_12_RRESP(axi_rresp[12]),
        .AXI_12_RVALID(axi_rvalid[12]),
        .AXI_12_WDATA(axi_wdata[12]),
        .AXI_12_WLAST(axi_wlast[12]),
        .AXI_12_WREADY(axi_wready[12]),
        .AXI_12_WSTRB(axi_wstrb[12]),
        .AXI_12_WVALID(axi_wvalid[12]),
        // port 13 signals
        .AXI_13_ACLK(clk_450mhz_bufg),
        .AXI_13_ARESET_N(rst_axi_n[13]),
        .AXI_13_ARADDR(axi_araddr[13]),
        .AXI_13_ARBURST(axi_arburst[13]),
        .AXI_13_ARID(axi_arid[13]),
        .AXI_13_ARLEN(axi_arlen[13]),
        .AXI_13_ARREADY(axi_arready[13]),
        .AXI_13_ARSIZE(axi_arsize[13]),
        .AXI_13_ARVALID(axi_arvalid[13]),
        .AXI_13_AWADDR(axi_awaddr[13]),
        .AXI_13_AWBURST(axi_awburst[13]),
        .AXI_13_AWID(axi_awid[13]),
        .AXI_13_AWLEN(axi_awlen[13]),
        .AXI_13_AWREADY(axi_awready[13]),
        .AXI_13_AWSIZE(axi_awsize[13]),
        .AXI_13_AWVALID(axi_awvalid[13]),
        .AXI_13_BID(axi_bid[13]),
        .AXI_13_BREADY(axi_bready[13]),
        .AXI_13_BRESP(axi_bresp[13]),
        .AXI_13_BVALID(axi_bvalid[13]),
        .AXI_13_RDATA(axi_rdata[13]),
        .AXI_13_RID(axi_rid[13]),
        .AXI_13_RLAST(axi_rlast[13]),
        .AXI_13_RREADY(axi_rready[13]),
        .AXI_13_RRESP(axi_rresp[13]),
        .AXI_13_RVALID(axi_rvalid[13]),
        .AXI_13_WDATA(axi_wdata[13]),
        .AXI_13_WLAST(axi_wlast[13]),
        .AXI_13_WREADY(axi_wready[13]),
        .AXI_13_WSTRB(axi_wstrb[13]),
        .AXI_13_WVALID(axi_wvalid[13]),
        // port 14 signals
        .AXI_14_ACLK(clk_450mhz_bufg),
        .AXI_14_ARESET_N(rst_axi_n[14]),
        .AXI_14_ARADDR(axi_araddr[14]),
        .AXI_14_ARBURST(axi_arburst[14]),
        .AXI_14_ARID(axi_arid[14]),
        .AXI_14_ARLEN(axi_arlen[14]),
        .AXI_14_ARREADY(axi_arready[14]),
        .AXI_14_ARSIZE(axi_arsize[14]),
        .AXI_14_ARVALID(axi_arvalid[14]),
        .AXI_14_AWADDR(axi_awaddr[14]),
        .AXI_14_AWBURST(axi_awburst[14]),
        .AXI_14_AWID(axi_awid[14]),
        .AXI_14_AWLEN(axi_awlen[13]),
        .AXI_14_AWREADY(axi_awready[14]),
        .AXI_14_AWSIZE(axi_awsize[14]),
        .AXI_14_AWVALID(axi_awvalid[14]),
        .AXI_14_BID(axi_bid[14]),
        .AXI_14_BREADY(axi_bready[14]),
        .AXI_14_BRESP(axi_bresp[14]),
        .AXI_14_BVALID(axi_bvalid[14]),
        .AXI_14_RDATA(axi_rdata[14]),
        .AXI_14_RID(axi_rid[14]),
        .AXI_14_RLAST(axi_rlast[14]),
        .AXI_14_RREADY(axi_rready[14]),
        .AXI_14_RRESP(axi_rresp[14]),
        .AXI_14_RVALID(axi_rvalid[14]),
        .AXI_14_WDATA(axi_wdata[14]),
        .AXI_14_WLAST(axi_wlast[14]),
        .AXI_14_WREADY(axi_wready[14]),
        .AXI_14_WSTRB(axi_wstrb[14]),
        .AXI_14_WVALID(axi_wvalid[14]),
        // port 15 signals
        .AXI_15_ACLK(clk_450mhz_bufg),
        .AXI_15_ARESET_N(rst_axi_n[15]),
        .AXI_15_ARADDR(axi_araddr[15]),
        .AXI_15_ARBURST(axi_arburst[15]),
        .AXI_15_ARID(axi_arid[15]),
        .AXI_15_ARLEN(axi_arlen[15]),
        .AXI_15_ARREADY(axi_arready[15]),
        .AXI_15_ARSIZE(axi_arsize[15]),
        .AXI_15_ARVALID(axi_arvalid[15]),
        .AXI_15_AWADDR(axi_awaddr[15]),
        .AXI_15_AWBURST(axi_awburst[15]),
        .AXI_15_AWID(axi_awid[15]),
        .AXI_15_AWLEN(axi_awlen[15]),
        .AXI_15_AWREADY(axi_awready[15]),
        .AXI_15_AWSIZE(axi_awsize[15]),
        .AXI_15_AWVALID(axi_awvalid[15]),
        .AXI_15_BID(axi_bid[15]),
        .AXI_15_BREADY(axi_bready[15]),
        .AXI_15_BRESP(axi_bresp[15]),
        .AXI_15_BVALID(axi_bvalid[15]),
        .AXI_15_RDATA(axi_rdata[15]),
        .AXI_15_RID(axi_rid[15]),
        .AXI_15_RLAST(axi_rlast[15]),
        .AXI_15_RREADY(axi_rready[15]),
        .AXI_15_RRESP(axi_rresp[15]),
        .AXI_15_RVALID(axi_rvalid[15]),
        .AXI_15_WDATA(axi_wdata[15]),
        .AXI_15_WLAST(axi_wlast[15]),
        .AXI_15_WREADY(axi_wready[15]),
        .AXI_15_WSTRB(axi_wstrb[15]),
        .AXI_15_WVALID(axi_wvalid[15]),
        // APB port
        .APB_0_PCLK(APB_0_PCLK),
        .APB_0_PRESET_N(APB_0_PRESET_N),
        .APB_0_PWDATA(APB_0_PWDATA),
        .APB_0_PADDR(APB_0_PADDR),
        .APB_0_PENABLE(APB_0_PENABLE),
        .APB_0_PSEL(APB_0_PSEL),
        .APB_0_PWRITE(APB_0_PWRITE),
        .APB_0_PRDATA(APB_0_PRDATA),
        .APB_0_PREADY(APB_0_PREADY),
        .APB_0_PSLVERR(APB_0_PSLVERR),
        .apb_complete_0(apb_complete_0),
        // DRAM TEMPERATURE
        .DRAM_0_STAT_CATTRIP(DRAM_0_STAT_CATTRIP),
        .DRAM_0_STAT_TEMP(DRAM_0_STAT_TEMP)
    );

    ila_hbm ila_hbm_i(
        .clk(clk_450mhz_bufg),
        .probe0(start_traffic),
        .probe1(axi_araddr[0][27:5]),
        .probe2(axi_arvalid[0]),
        .probe3(axi_araddr[1][27:5]),
        .probe4(axi_arvalid[1]),
        .probe5(axi_araddr[2][27:5]),
        .probe6(axi_arvalid[2]),
        .probe7(axi_araddr[3][27:5]),
        .probe8(axi_arvalid[3]),
        .probe9(axi_araddr[4][27:5]),
        .probe10(axi_arvalid[4]),
        .probe11(axi_araddr[5][27:5]),
        .probe12(axi_arvalid[5]),
        .probe13(axi_araddr[6][27:5]),
        .probe14(axi_arvalid[6]),
        .probe15(axi_araddr[7][27:5]),
        .probe16(axi_arvalid[7]),
        .probe17(axi_araddr[8][27:5]),
        .probe18(axi_arvalid[8]),
        .probe19(axi_araddr[9][27:5]),
        .probe20(axi_arvalid[9]),
        .probe21(axi_araddr[10][27:5]),
        .probe22(axi_arvalid[10]),
        .probe23(axi_araddr[11][27:5]),
        .probe24(axi_arvalid[11]),
        .probe25(axi_araddr[12][27:5]),
        .probe26(axi_arvalid[12]),
        .probe27(axi_araddr[13][27:5]),
        .probe28(axi_arvalid[13]),
        .probe29(axi_araddr[14][27:5]),
        .probe30(axi_arvalid[14]),
        .probe31(axi_araddr[15][27:5]),
        .probe32(axi_arvalid[15]),
        .probe33(axi_awaddr[0][27:5]),
        .probe34(axi_awvalid[0]),
        .probe35(axi_awaddr[1][27:5]),
        .probe36(axi_awvalid[1]),
        .probe37(axi_awaddr[2][27:5]),
        .probe38(axi_awvalid[2]),
        .probe39(axi_awaddr[3][27:5]),
        .probe40(axi_awvalid[3]),
        .probe41(axi_awaddr[4][27:5]),
        .probe42(axi_awvalid[4]),
        .probe43(axi_awaddr[5][27:5]),
        .probe44(axi_awvalid[5]),
        .probe45(axi_awaddr[6][27:5]),
        .probe46(axi_awvalid[6]),
        .probe47(axi_awaddr[7][27:5]),
        .probe48(axi_awvalid[7]),
        .probe49(axi_awaddr[8][27:5]),
        .probe50(axi_awvalid[8]),
        .probe51(axi_awaddr[9][27:5]),
        .probe52(axi_awvalid[9]),
        .probe53(axi_awaddr[10][27:5]),
        .probe54(axi_awvalid[10]),
        .probe55(axi_awaddr[11][27:5]),
        .probe56(axi_awvalid[11]),
        .probe57(axi_awaddr[12][27:5]),
        .probe58(axi_awvalid[12]),
        .probe59(axi_awaddr[13][27:5]),
        .probe60(axi_awvalid[13]),
        .probe61(axi_awaddr[14][27:5]),
        .probe62(axi_awvalid[14]),
        .probe63(axi_awaddr[15][27:5]),
        .probe64(axi_awvalid[15]),
        .probe65(d_w_cnt),
        .probe66(d_aw_cnt)
    );

endmodule