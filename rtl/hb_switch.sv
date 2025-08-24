`timescale 1ns / 1ps

module hb_switch #(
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

    // SRAM parameters
    localparam CELL_DATA_WIDTH = 2048;
    localparam PD_WIDTH = 128;
    localparam PORT_WIDTH = 4;
    localparam PORT_NUM = 4;
    localparam PD_NUM_WIDTH = 32;
    localparam CELL_GLOBAL_NUM_WIDTH = 10;
    localparam CELL_SRAM_ADDR_WIDTH = 10; // 256KB On-chip SRAM
    localparam CELL_PREFETCH_ADDR_WIDTH = 6; // 16KB Port Prefetch Buffer, 4KB per port
    localparam CELL_ID_WIDTH = 64;
    localparam CELL_NUM_WIDTH = 6;
    localparam PKT_LEN_WIDTH = 14;
    localparam PD_ID_WIDTH = 18;
    localparam GLOBAL_PD_FIFO_DEPTH = 1 << 8; // most 256 PDs (1K cell, 256KB ram) queue per port
    localparam PREFETCH_PD_FIFO_DEPTH = 1 << 2; // most 4 PDs (16 cell, 4KB ram) queue per port,  
    localparam SRAM_READ_DATA_FIFO_DEPTH = 1 << 6;
    
    // HBM parmeters
    localparam CELL_HBM_ADDR_WIDTH = 23;
    localparam HBM_BUCKET_ADDR_WIDTH = 20;
    localparam CELL_WBUFFER_ADDR_WIDTH = 6;
    localparam AXI_PORT_NUM = 16;
    localparam AXI_PORT_WIDTH = 4;
    localparam MAX_AXI_PORT_NUM = 16;
    localparam TXN_DATA_WIDTH = 4096;
    localparam REQ_TYPE_WIDTH = 1;
    localparam ADDR_WIDTH_PER_AXI_PORT = 23;
    localparam BURST_LENGTH = 4;
    localparam BURST_SIZE = 5;
    localparam REQ_WIDTH = ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH;
    localparam STACK_WIDTH = 1;

    wire DRAM_0_STAT_CATTRIP;
    wire [6:0] DRAM_0_STAT_TEMP;

    // wire [CELL_DATA_WIDTH-1:0] cell_in = ~0;
    // reg cell_valid_in = 0;
    // wire cell_rd;

    // wire [PD_WIDTH-1:0] pd_in;
    // reg pd_valid_in = 0;
    // wire pd_rd;

    // wire cell_valid_out;
    // wire [PORT_WIDTH-1:0] port_txmit;
    // wire pd_valid_out;

    // wire [PD_NUM_WIDTH:0] total_pd;
    // wire [PD_NUM_WIDTH:0] accepted_pd;
    // wire [PD_NUM_WIDTH:0] buffered_pd;
    // wire [PD_NUM_WIDTH:0] dropped_pd;
    // wire [CELL_GLOBAL_NUM_WIDTH:0] pd_global_queue_len [0:PORT_NUM-1];

    // // 标记系统开始运行
    // wire start_probe;
    // reg [12:0] cnt;

    // wire [CELL_SRAM_ADDR_WIDTH:0] d_free_sram_cells;
    // wire [CELL_NUM_WIDTH-1:0] d_cell_num;
    // wire d_pd_global_queue_rd_0;
    // wire [PORT_WIDTH-1:0] d_cell_read_port;
    // wire [PORT_WIDTH-1:0] d_cell_write_port;
    // wire d_cell_read_en;
    // wire d_cell_write_en;
    // wire d_cell_write_location;

    // // 全部写入port 0
    // reg [PORT_WIDTH-1:0] pd_port_in = 0;
    // reg [PKT_LEN_WIDTH-1:0] pkt_len_in = 1024;
    // reg [CELL_NUM_WIDTH-1:0] cell_num_in = 4;

    // assign pd_in = {pd_port_in, pkt_len_in, cell_num_in};

    // always @(posedge clk_450mhz_bufg) begin
    //     if (~sys_rst_450_n) begin
    //         cnt <= 0;
    //     end
    //     else begin
    //         if (start_probe) begin
    //             if (cnt < 2048) begin
    //                 pd_valid_in <= 1;
    //                 cell_valid_in <= 1;
    //                 cnt <= cnt + 1;
    //             end
    //             else begin
    //                 pd_valid_in <= 0;
    //                 cell_valid_in <= 0;
    //                 cnt <= cnt;
    //             end
    //         end
    //     end
    // end

    // switch_top_sram #(
    //     .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
    //     .PD_WIDTH(PD_WIDTH),
    //     .PORT_WIDTH(PORT_WIDTH),
    //     .PORT_NUM(PORT_NUM),
    //     .PD_NUM_WIDTH(PD_NUM_WIDTH),
    //     .CELL_GLOBAL_NUM_WIDTH(CELL_GLOBAL_NUM_WIDTH),
    //     .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
    //     .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
    //     .CELL_ID_WIDTH(CELL_ID_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
    //     .PD_ID_WIDTH(PD_ID_WIDTH),
    //     .GLOBAL_PD_FIFO_DEPTH(GLOBAL_PD_FIFO_DEPTH),
    //     .PREFETCH_PD_FIFO_DEPTH(PREFETCH_PD_FIFO_DEPTH),
    //     .SRAM_READ_DATA_FIFO_DEPTH(SRAM_READ_DATA_FIFO_DEPTH)
    // ) switch_top_sram_i (
    //     .clk(clk_450mhz_bufg),
    //     .rst_n(sys_rst_450_n),
    //     .cell_in(cell_in),
    //     .cell_valid_in(cell_valid_in),
    //     .cell_rd(cell_rd),
    //     .pd_in(pd_in),
    //     .pd_valid_in(pd_valid_in),
    //     .pd_rd(pd_rd),
    //     .cell_valid_out(cell_valid_out),
    //     .port_txmit(port_txmit),
    //     .pd_valid_out(pd_valid_out),
    //     .total_pd(total_pd),
    //     .accepted_pd(accepted_pd),
    //     .buffered_pd(buffered_pd),
    //     .dropped_pd(dropped_pd),
    //     .pd_global_queue_len(pd_global_queue_len),
    //     .start_probe(start_probe),
    //     // debug
    //     .d_free_sram_cells(d_free_sram_cells),
    //     .d_cell_num(d_cell_num),
    //     .d_pd_global_queue_rd_0(d_pd_global_queue_rd_0),
    //     .d_cell_read_en(d_cell_read_en),
    //     .d_cell_read_port(d_cell_read_port),
    //     .d_cell_write_en(d_cell_write_en),
    //     .d_cell_write_port(d_cell_write_port),
    //     .d_cell_write_location(d_cell_write_location)
    // );

    // ila_0 ila_i (
    //     .clk(clk_450mhz_bufg),
    //     .probe0(start_probe),
    //     .probe1(total_pd),
    //     .probe2(accepted_pd),
    //     .probe3(buffered_pd),
    //     .probe4(dropped_pd),
    //     .probe5(cell_valid_out),
    //     .probe6(pd_valid_out),
    //     .probe7(port_txmit),
    //     .probe8(pd_global_queue_len[0]),
    //     .probe9(pd_global_queue_len[1]),
    //     .probe10(pd_global_queue_len[2]),
    //     .probe11(pd_global_queue_len[3])
    //     // ,.probe12(d_free_sram_cells),
    //     // .probe13(d_cell_num),
    //     // .probe14(d_pd_global_queue_rd_0),
    //     // .probe15(d_cell_write_en),
    //     // .probe16(d_cell_write_port),
    //     // .probe17(d_cell_write_location),
    //     // .probe18(d_cell_read_en),
    //     // .probe19(d_cell_read_port)
    // );

    // start
    reg start_traffic = 0;
    reg [7:0] start_cnt = 8'h00;

    reg apb_complete_0_r1 = 0;
    reg apb_complete_0_r2 = 0;
    wire apb_complete_0;

    always @(posedge clk_450mhz_bufg) begin
        apb_complete_0_r1 <= apb_complete_0;
        apb_complete_0_r2 <= apb_complete_0_r1;
    end

    always @(posedge clk_450mhz_bufg) begin
        if (~sys_rst_450_n) begin
            start_cnt <= 0;
            start_traffic <= 0;
        end
        else begin
            if (~apb_complete_0_r2) begin
                start_cnt <= 0;
                start_traffic <= 0;
            end
            else if (start_cnt < 8'd100) begin
                start_cnt <= start_cnt + 1;
                start_traffic <= 0;
            end
            else begin
                start_traffic <= 1;
                start_cnt <= start_cnt;
            end
        end
    end

    // output
    wire [REQ_WIDTH-1:0] req [0:AXI_PORT_NUM-1];
    wire req_valid [0:AXI_PORT_NUM-1];
    wire req_rdy [0:AXI_PORT_NUM-1];
    wire [TXN_DATA_WIDTH-1:0] wdata [0:AXI_PORT_NUM-1];
    wire wdata_valid [0:AXI_PORT_NUM-1];
    wire wdata_rdy [0:AXI_PORT_NUM-1];
    wire [TXN_DATA_WIDTH-1:0] rdata [0:AXI_PORT_NUM-1];
    wire rdata_valid [0:AXI_PORT_NUM-1];
    wire rdata_rdy [0:AXI_PORT_NUM-1];
    // debug
    wire [CELL_HBM_ADDR_WIDTH-1:0] d_addr [0:AXI_PORT_NUM-1];
    wire d_req_type [0:AXI_PORT_NUM-1];
    wire [BURST_LENGTH-1:0] d_burst_len [0:AXI_PORT_NUM-1];
    wire [32:0] d_axi_araddr [0:AXI_PORT_NUM-1];
    wire d_axi_arready [0:AXI_PORT_NUM-1];

    // linear 32B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(256),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_0_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[0]),
        .req_valid(req_valid[0]),
        .req_rdy(req_rdy[0]),
        .wdata(wdata[0]),
        .wdata_valid(wdata_valid[0]),
        .wdata_rdy(wdata_rdy[0]),
        .rdata(rdata[0]),
        .rdata_valid(rdata_valid[0]),
        .rdata_rdy(rdata_rdy[0]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[0]),
        .d_req_type(d_req_type[0]),
        .d_burst_len(d_burst_len[0])
    );

    // linear 64B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(512),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_1_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[1]),
        .req_valid(req_valid[1]),
        .req_rdy(req_rdy[1]),
        .wdata(wdata[1]),
        .wdata_valid(wdata_valid[1]),
        .wdata_rdy(wdata_rdy[1]),
        .rdata(rdata[1]),
        .rdata_valid(rdata_valid[1]),
        .rdata_rdy(rdata_rdy[1]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[1]),
        .d_req_type(d_req_type[1]),
        .d_burst_len(d_burst_len[1])
    );
    
    // linear 128B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(1024),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_2_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[2]),
        .req_valid(req_valid[2]),
        .req_rdy(req_rdy[2]),
        .wdata(wdata[2]),
        .wdata_valid(wdata_valid[2]),
        .wdata_rdy(wdata_rdy[2]),
        .rdata(rdata[2]),
        .rdata_valid(rdata_valid[2]),
        .rdata_rdy(rdata_rdy[2]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[2]),
        .d_req_type(d_req_type[2]),
        .d_burst_len(d_burst_len[2])
    );

    // linear 256B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(2048),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_3_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[3]),
        .req_valid(req_valid[3]),
        .req_rdy(req_rdy[3]),
        .wdata(wdata[3]),
        .wdata_valid(wdata_valid[3]),
        .wdata_rdy(wdata_rdy[3]),
        .rdata(rdata[3]),
        .rdata_valid(rdata_valid[3]),
        .rdata_rdy(rdata_rdy[3]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[3]),
        .d_req_type(d_req_type[3]),
        .d_burst_len(d_burst_len[3])
    );

    // linear 512B
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_4_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[4]),
        .req_valid(req_valid[4]),
        .req_rdy(req_rdy[4]),
        .wdata(wdata[4]),
        .wdata_valid(wdata_valid[4]),
        .wdata_rdy(wdata_rdy[4]),
        .rdata(rdata[4]),
        .rdata_valid(rdata_valid[4]),
        .rdata_rdy(rdata_rdy[4]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[4]),
        .d_req_type(d_req_type[4]),
        .d_burst_len(d_burst_len[4])
    );

    // linear 1KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .BATCH_SIZE(2),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_5_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[5]),
        .req_valid(req_valid[5]),
        .req_rdy(req_rdy[5]),
        .wdata(wdata[5]),
        .wdata_valid(wdata_valid[5]),
        .wdata_rdy(wdata_rdy[5]),
        .rdata(rdata[5]),
        .rdata_valid(rdata_valid[5]),
        .rdata_rdy(rdata_rdy[5]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[5]),
        .d_req_type(d_req_type[5]),
        .d_burst_len(d_burst_len[5])
    );

    // linear 2KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .BATCH_SIZE(4),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_6_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[6]),
        .req_valid(req_valid[6]),
        .req_rdy(req_rdy[6]),
        .wdata(wdata[6]),
        .wdata_valid(wdata_valid[6]),
        .wdata_rdy(wdata_rdy[6]),
        .rdata(rdata[6]),
        .rdata_valid(rdata_valid[6]),
        .rdata_rdy(rdata_rdy[6]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[6]),
        .d_req_type(d_req_type[6]),
        .d_burst_len(d_burst_len[6])
    );

    // linear 4KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("LINEAR"),
        .BATCH_SIZE(8),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_7_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[7]),
        .req_valid(req_valid[7]),
        .req_rdy(req_rdy[7]),
        .wdata(wdata[7]),
        .wdata_valid(wdata_valid[7]),
        .wdata_rdy(wdata_rdy[7]),
        .rdata(rdata[7]),
        .rdata_valid(rdata_valid[7]),
        .rdata_rdy(rdata_rdy[7]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[7]),
        .d_req_type(d_req_type[7]),
        .d_burst_len(d_burst_len[7])
    );

    // random 32B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(256),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_8_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[8]),
        .req_valid(req_valid[8]),
        .req_rdy(req_rdy[8]),
        .wdata(wdata[8]),
        .wdata_valid(wdata_valid[8]),
        .wdata_rdy(wdata_rdy[8]),
        .rdata(rdata[8]),
        .rdata_valid(rdata_valid[8]),
        .rdata_rdy(rdata_rdy[8]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[8]),
        .d_req_type(d_req_type[8]),
        .d_burst_len(d_burst_len[8])
    );

    // random 64B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(512),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_9_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[9]),
        .req_valid(req_valid[9]),
        .req_rdy(req_rdy[9]),
        .wdata(wdata[9]),
        .wdata_valid(wdata_valid[9]),
        .wdata_rdy(wdata_rdy[9]),
        .rdata(rdata[9]),
        .rdata_valid(rdata_valid[9]),
        .rdata_rdy(rdata_rdy[9]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[9]),
        .d_req_type(d_req_type[9]),
        .d_burst_len(d_burst_len[9])
    );
    
    // random 128B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(1024),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_10_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[10]),
        .req_valid(req_valid[10]),
        .req_rdy(req_rdy[10]),
        .wdata(wdata[10]),
        .wdata_valid(wdata_valid[10]),
        .wdata_rdy(wdata_rdy[10]),
        .rdata(rdata[10]),
        .rdata_valid(rdata_valid[10]),
        .rdata_rdy(rdata_rdy[10]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[10]),
        .d_req_type(d_req_type[10]),
        .d_burst_len(d_burst_len[10])
    );

    // random 256B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(2048),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_11_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[11]),
        .req_valid(req_valid[11]),
        .req_rdy(req_rdy[11]),
        .wdata(wdata[11]),
        .wdata_valid(wdata_valid[11]),
        .wdata_rdy(wdata_rdy[11]),
        .rdata(rdata[11]),
        .rdata_valid(rdata_valid[11]),
        .rdata_rdy(rdata_rdy[11]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[11]),
        .d_req_type(d_req_type[11]),
        .d_burst_len(d_burst_len[11])
    );

    // random 512B
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .BATCH_SIZE(1),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_12_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[12]),
        .req_valid(req_valid[12]),
        .req_rdy(req_rdy[12]),
        .wdata(wdata[12]),
        .wdata_valid(wdata_valid[12]),
        .wdata_rdy(wdata_rdy[12]),
        .rdata(rdata[12]),
        .rdata_valid(rdata_valid[12]),
        .rdata_rdy(rdata_rdy[12]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[12]),
        .d_req_type(d_req_type[12]),
        .d_burst_len(d_burst_len[12])
    );

    // random 1KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .BATCH_SIZE(2),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_13_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[13]),
        .req_valid(req_valid[13]),
        .req_rdy(req_rdy[13]),
        .wdata(wdata[13]),
        .wdata_valid(wdata_valid[13]),
        .wdata_rdy(wdata_rdy[13]),
        .rdata(rdata[13]),
        .rdata_valid(rdata_valid[13]),
        .rdata_rdy(rdata_rdy[13]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[13]),
        .d_req_type(d_req_type[13]),
        .d_burst_len(d_burst_len[13])
    );

    // random 2KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .BATCH_SIZE(4),
        .STRIDE(0),
        .TXN_DATA_WIDTH(4096),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_14_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[14]),
        .req_valid(req_valid[14]),
        .req_rdy(req_rdy[14]),
        .wdata(wdata[14]),
        .wdata_valid(wdata_valid[14]),
        .wdata_rdy(wdata_rdy[14]),
        .rdata(rdata[14]),
        .rdata_valid(rdata_valid[14]),
        .rdata_rdy(rdata_rdy[14]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[14]),
        .d_req_type(d_req_type[14]),
        .d_burst_len(d_burst_len[14])
    );

    // random 4KB
    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .BATCH_SIZE(8),
        .STRIDE(15),
        .TXN_DATA_WIDTH(4096),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_15_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req[15]),
        .req_valid(req_valid[15]),
        .req_rdy(req_rdy[15]),
        .wdata(wdata[15]),
        .wdata_valid(wdata_valid[15]),
        .wdata_rdy(wdata_rdy[15]),
        .rdata(rdata[15]),
        .rdata_valid(rdata_valid[15]),
        .rdata_rdy(rdata_rdy[15]),
        .prbs_seed(23'h123456),
        .d_addr(d_addr[15]),
        .d_req_type(d_req_type[15]),
        .d_burst_len(d_burst_len[15])
    );

    hbm_interface #(
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .MAX_AXI_PORT_NUM(MAX_AXI_PORT_NUM),
        .STACK_WIDTH(STACK_WIDTH)
    ) hbm_interface_i (
        .HBM_REF_CLK_0(HBM_REF_CLK_0),
        .APB_0_PCLK(APB_0_PCLK),
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .req_in(req),
        .req_valid(req_valid),
        .req_rdy(req_rdy),
        .wdata_in(wdata),
        .wdata_valid(wdata_valid),
        .wdata_rdy(wdata_rdy),
        .rdata_out(rdata),
        .rdata_valid(rdata_valid),
        .rdata_rdy(rdata_rdy),
        .DRAM_0_STAT_CATTRIP(DRAM_0_STAT_CATTRIP),
        .DRAM_0_STAT_TEMP(DRAM_0_STAT_TEMP),
        .APB_0_PRESET_N(APB_0_PRESET_N),
        .apb_complete_0(apb_complete_0),
        .d_axi_araddr(d_axi_araddr),
        .d_axi_arready(d_axi_arready)
    );

    ila_0 ila_i(
        .clk(clk_450mhz_bufg),
        .probe0(start_traffic),
        .probe1(d_addr[0]),
        .probe2(d_axi_arready[0]),
        .probe3(d_addr[1]),
        .probe4(d_axi_arready[1]),
        .probe5(d_addr[2]),
        .probe6(d_axi_arready[2]),
        .probe7(d_addr[3]),
        .probe8(d_axi_arready[3]),
        .probe9(d_addr[4]),
        .probe10(d_axi_arready[4]),
        .probe11(d_addr[5]),
        .probe12(d_axi_arready[5]),
        .probe13(d_addr[6]),
        .probe14(d_axi_arready[6]),
        .probe15(d_addr[7]),
        .probe16(d_axi_arready[7]),
        .probe17(d_addr[8]),
        .probe18(d_axi_arready[8]),
        .probe19(d_addr[9]),
        .probe20(d_axi_arready[9]),
        .probe21(d_addr[10]),
        .probe22(d_axi_arready[10]),
        .probe23(d_addr[11]),
        .probe24(d_axi_arready[11]),
        .probe25(d_addr[12]),
        .probe26(d_axi_arready[12]),
        .probe27(d_addr[13]),
        .probe28(d_axi_arready[13]),
        .probe29(d_addr[14]),
        .probe30(d_axi_arready[14]),
        .probe31(d_addr[15]),
        .probe32(d_axi_arready[15])
    );

endmodule