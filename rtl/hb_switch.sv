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
    localparam AXI_PORT_NUM = 4;
    localparam AXI_PORT_WIDTH = 4;
    localparam TXN_DATA_WIDTH = 2048;
    localparam REQ_TYPE_WIDTH = 1;
    localparam ADDR_WIDTH_PER_AXI_PORT = 23;
    localparam BURST_LENGTH = 4;
    localparam REQ_WIDTH = ADDR_WIDTH_PER_AXI_PORT + REQ_TYPE_WIDTH + BURST_LENGTH;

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
    reg start_traffic;
    // output
    wire [REQ_WIDTH-1:0] req;
    wire req_valid;
    reg req_rdy;
    wire [TXN_DATA_WIDTH-1:0] wdata;
    wire wdata_valid;
    reg wdata_rdy;
    reg [TXN_DATA_WIDTH-1:0] rdata;
    reg rdata_valid;
    wire rdata_rdy;
    // debug
    wire [CELL_HBM_ADDR_WIDTH-1:0] d_addr;
    wire d_req_type;
    wire [BURST_LENGTH-1:0] d_burst_len;

    hbm_traffic_generator #(
        .ACCESS_TYPE("RANDOM"),
        .BATCH_SIZE(16),
        .STRIDE(0),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .ADDR_WIDTH_PER_AXI_PORT(ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_LENGTH(BURST_LENGTH)
    ) hbm_traffic_generator_i (
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n),
        .start_traffic(start_traffic),
        .req(req),
        .req_valid(req_valid),
        .req_rdy(req_rdy),
        .wdata(wdata),
        .wdata_valid(wdata_valid),
        .wdata_rdy(wdata_rdy),
        .rdata(rdata),
        .rdata_valid(rdata_valid),
        .rdata_rdy(rdata_rdy),
        .prbs_seed(23'h123456),
        .d_addr(d_addr),
        .d_req_type(d_req_type),
        .d_burst_len(d_burst_len)
    );

    always @(posedge clk_450mhz_bufg) begin
        if (~sys_rst_450_n) begin
            start_traffic <= 0;
            req_rdy <= 0;
            wdata_rdy <= 0;
            rdata <= 0;
            rdata_valid <= 0;
        end
        else begin
            start_traffic <= 1;
            req_rdy <= 1;
            wdata_rdy <= 1;
        end
    end

    ila_0 ila_i (
        .clk(clk_450mhz_bufg),
        .probe0(start_traffic),
        .probe1(d_addr),
        .probe2(d_burst_len),
        .probe3(d_req_type)
    );

endmodule