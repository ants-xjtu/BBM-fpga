`timescale 1ns / 1ps

module hb_switch (
    input  wire         clk_100mhz_p,
    input  wire         clk_100mhz_n,
    // input               sys_rst_n,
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

    // 外部复位信号
    wire sys_rst_n;
    assign sys_rst_n = 1;

    wire mmcm_locked; // MMCM锁定信号

    // 外部异步复位信号，低电平有效，连接外部按键或者通过VIO接入
    // 这个复位信号不能控制MMCM，否则会造成ILA异常
    wire user_rst_n; 

    // 通过VIO控制外部复位信号，初始为0，表示复位状态，需要用户手动解除复位
    vio_0 vio_i (
        .clk(clk_100mhz_bufg),
        .probe_out0(user_rst_n)
    );

    // 外部复位信号进行同步
    (* ASYNC_REG = "TRUE" *) reg sys_rst_r1_100_n;
    (* ASYNC_REG = "TRUE" *) reg sys_rst_r2_100_n;
    // 全局复位信号计数器，延迟复位
    reg [3:0] cnt_rst;
    // MMCM复位信号
    reg rst_mmcm_n = 0;
    // 同步100Mhz时钟的外部复位信号，控制延迟复位计数器
    wire sys_rst_100_n;
    // 双触发器转换外部输入复位信号，100Mhz对齐
    (* ASYNC_REG = "TRUE" *) reg user_rst_r1_100_n;
    (* ASYNC_REG = "TRUE" *) reg user_rst_r2_100_n;
    // 双触发器CDC，450Mhz对齐
    (* ASYNC_REG = "TRUE" *) reg sys_rst_r1_450_n = 0;
    (* ASYNC_REG = "TRUE" *) reg sys_rst_r2_450_n = 0;

    // apb reset
    wire APB_0_PRESET_N;
    assign APB_0_PRESET_N = sys_rst_100_n;

    always @(posedge clk_100mhz_bufg or negedge sys_rst_n) begin
        if (~sys_rst_n) begin
            sys_rst_r1_100_n <= 1'b0;
            sys_rst_r2_100_n <= 1'b0;
        end
        else begin
            sys_rst_r1_100_n <= 1'b1;
            sys_rst_r2_100_n <= sys_rst_r1_100_n;
        end
    end

    // 设置计数器进行延迟复位
    always @(posedge clk_100mhz_bufg or negedge sys_rst_n) begin
        if (~sys_rst_n) begin
            cnt_rst <= 0;
        end
        else begin
            if (~sys_rst_100_n) begin
                cnt_rst <= 0;
            end
            else if (cnt_rst < 4'hA) begin
                cnt_rst <= cnt_rst + 1; // 延迟周期不满足，计数器增加 
            end
            else begin
                cnt_rst <= cnt_rst; // 延迟周期满足，计数器不变
            end
        end
    end

    // 根据计数器进行延迟MMCM复位，等待全局时钟缓冲的时钟稳定
    always @(posedge clk_100mhz_bufg or sys_rst_n) begin
        if (~sys_rst_n) begin
            rst_mmcm_n <= 1'b0;
        end
        else begin
            if (cnt_rst != 4'hA) begin
                rst_mmcm_n <= 1'b0; // 延迟复位状态，保持复位
            end
            else begin
                rst_mmcm_n <= 1'b1; // mmcm解除复位
            end
        end
    end

    // 双触发器同步外部复位信号，100Mhz时钟对齐
    always @(posedge clk_100mhz_bufg or negedge sys_rst_n) begin
        if (~sys_rst_n) begin
            user_rst_r1_100_n <= 1'b0;
            user_rst_r2_100_n <= 1'b0;
        end
        else begin
            user_rst_r1_100_n <= user_rst_n;
            user_rst_r2_100_n <= user_rst_r1_100_n;
        end
    end

    // VIO reset
    wire user_rst_100_n;
    assign user_rst_100_n = user_rst_r2_100_n;

    // internal reset
    wire internal_rst_n;
    assign internal_rst_n = user_rst_100_n & mmcm_locked;

    // 将系统复位信号同步至450Mhz
    always @(posedge clk_450mhz_bufg or negedge internal_rst_n) begin
        if (~internal_rst_n) begin
            sys_rst_r1_450_n <= 1'b0;
            sys_rst_r2_450_n <= 1'b0;
        end
        else begin
            sys_rst_r1_450_n <= 1'b1;
            sys_rst_r2_450_n <= sys_rst_r1_450_n;
        end
    end

    // 生成内部系统可用的复位信号，该信号释放同步于450Mhz
    wire sys_rst_450_n;
    assign sys_rst_450_n = sys_rst_r2_450_n;

    wire sys_rst_450_n_bufg;
    // 全局分发复位信号
    BUFG rst_bufg (
        .I(sys_rst_450_n),
        .O(sys_rst_450_n_bufg)
    );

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

    localparam PD_WIDTH = 40;
    localparam CELL_DATA_WIDTH = 4096;
    localparam SRAM_ADDR_WIDTH = 12;
    localparam CELL_NUM_WIDTH = 5;
    localparam PORT_NUM = 16;
    localparam PORT_WIDTH = 4;
    localparam PD_NUM_WIDTH = 64;
    localparam AXI_PORT_NUM = 8;
    localparam AXI_PORT_WIDTH = 4;
    localparam MAX_AXI_PORT_NUM = 16;
    localparam STACK_WIDTH = 1;
    localparam DRAM_BUCKET_ADDR_WIDTH = 16;
    localparam TXN_DATA_WIDTH = 512;
    localparam WBUFFER_ADDR_WIDTH = 8;
    localparam HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    localparam REQ_TYPE_WIDTH = 1;
    localparam BURST_SIZE = 5;
    localparam BURST_LENGTH = 4;
    localparam PREFETCH_ADDR_WIDTH = 10;
    localparam CELL_ID_WIDTH = 64;
    localparam HBM_DATA_WIDTH =256;
    localparam SRAM_READ_REQ_FIFO_DEPTH = 32;
    localparam RBUFFER_FIFO_DEPTH = 32;
    localparam DRAM_READ_REQ_FIFO_DEPTH = 256;
    localparam DRAM_WRITE_REQ_FIFO_DEPTH = 256;
    localparam WBUFFER_READ_REQ_FIFO_DEPTH = 256;
    localparam DRAM_VOQ_FIFO_DEPTH = 65536;
    localparam SRAM_VOQ_FIFO_DEPTH = 2048;
    localparam PORT_TX_FIFO_DEPTH = 64;
    localparam READ_DATA_FIFO_DEPTH = 32;
    localparam PACKED_CELL_NUM = 30;
    localparam CONGEST_HIGH_TH = 3072;
    localparam CONGEST_LOW_TH = 512;
    localparam string PORT_RATE = "100G";

    // start
    wire switch_running;
    reg start_traffic = 0;
    reg stop_traffic = 1;
    reg [7:0] start_cnt = 16'h00;

    always @(posedge clk_450mhz_bufg) begin
        if (~sys_rst_450_n) begin
            start_cnt <= 0;
            start_traffic <= 0;
            stop_traffic <= 1;
        end
        else begin
            if (~switch_running) begin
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
                stop_traffic <= 0;
                start_traffic <= 1;
                start_cnt <= start_cnt;
            end
        end
    end

    // pkt in
    wire [CELL_DATA_WIDTH-1:0] cell_in;
    wire cell_valid_in;
    wire cell_rd;
    wire [PORT_WIDTH-1:0] port_in;
    wire [CELL_NUM_WIDTH-1:0] cell_num_in;
    wire pkt_valid;
    wire next_pkt;
    // pkt out
    wire pd_tx;
    wire [PORT_WIDTH-1:0] port_tx;
    wire cell_tx;
    // congestion manager
    wire [PD_NUM_WIDTH-1:0] total_pd;
    wire [PD_NUM_WIDTH-1:0] accepted_pd;
    wire [PD_NUM_WIDTH-1:0] dropped_pd;
    wire [PD_NUM_WIDTH-1:0] sram_buffered_pd;
    wire [PD_NUM_WIDTH-1:0] dram_buffered_pd;
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;
    wire [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets;
    wire [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1];
    wire sram_voq_enter_congest_state [0:PORT_NUM-1];
    wire sram_voq_remove_congest_state [0:PORT_NUM-1];
    wire [1:0] sram_voq_state [0:PORT_NUM-1];
    // credit reg
    wire [PREFETCH_ADDR_WIDTH:0] port_tx_credit [0:PORT_NUM-1];
    wire [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit;
    wire [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance [0:PORT_NUM-1];
    wire [$clog2(SRAM_VOQ_FIFO_DEPTH):0] sram_voq_balance [0:PORT_NUM-1];
    // dram temp
    wire DRAM_0_STAT_CATTRIP;
    wire [6:0] DRAM_0_STAT_TEMP;

    switch_traffic_generator #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH)
    ) switch_traffic_generator_i (
        // clock and reset
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n_bufg),
        // start and stop
        .start_traffic(start_traffic),
        .stop_traffic(stop_traffic),
        // pkt to switch
        .port(port_in),
        .cell_num(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        .cell_out(cell_in),
        .cell_valid_out(cell_valid_in),
        .cell_rd(cell_rd)
    );

    switch_top_hybrid #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .MAX_AXI_PORT_NUM(MAX_AXI_PORT_NUM),
        .STACK_WIDTH(STACK_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .REQ_TYPE_WIDTH(REQ_TYPE_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .RBUFFER_FIFO_DEPTH(RBUFFER_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_WRITE_REQ_FIFO_DEPTH(DRAM_WRITE_REQ_FIFO_DEPTH),
        .WBUFFER_READ_REQ_FIFO_DEPTH(WBUFFER_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .CONGEST_HIGH_TH(CONGEST_HIGH_TH),
        .CONGEST_LOW_TH(CONGEST_LOW_TH),
        .PORT_RATE(PORT_RATE)
    ) switch_top_hybrid_i (
        // clock and reset
        .HBM_REF_CLK_0(HBM_REF_CLK_0),
        .APB_0_PCLK(APB_0_PCLK),
        .APB_0_PRESET_N(APB_0_PRESET_N),
        .clk(clk_450mhz_bufg),
        .rst_n(sys_rst_450_n_bufg),
        // pkt in
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        // pkt out
        .pd_tx(pd_tx),
        .port_tx(port_tx),
        .cell_tx(cell_tx),
        // congestion manager
        .total_pd(total_pd),
        .accepted_pd(accepted_pd),
        .dropped_pd(dropped_pd),
        .sram_buffered_pd(sram_buffered_pd),
        .dram_buffered_pd(dram_buffered_pd),
        .free_sram_cells(free_sram_cells),
        .free_dram_buckets(free_dram_buckets),
        .sram_voq_len(sram_voq_len),
        .sram_voq_enter_congest_state(sram_voq_enter_congest_state),
        .sram_voq_remove_congest_state(sram_voq_remove_congest_state),
        .sram_voq_state(sram_voq_state),
        // credit reg
        .port_tx_credit(port_tx_credit),
        .sram_to_dram_credit(sram_to_dram_credit),
        .sram_read_to_tx_credit(sram_read_to_tx_credit),
        .sram_read_to_dram_credit(sram_read_to_dram_credit),
        .dram_read_to_tx_credit(dram_read_to_tx_credit),
        .dram_voq_balance(dram_voq_balance),
        .sram_voq_balance(sram_voq_balance),
        // dram temp
        .DRAM_0_STAT_CATTRIP(DRAM_0_STAT_CATTRIP),
        .DRAM_0_STAT_TEMP(DRAM_0_STAT_TEMP),
        // start signal
        .running(switch_running)
    );

    ila_congest ila_congest_i (
        .clk(clk_450mhz_bufg),
        .probe0(start_traffic),
        .probe1(port_in),
        .probe2(pd_tx),
        .probe3(port_tx),
        .probe4(cell_tx),
        .probe5(total_pd),
        .probe6(accepted_pd),
        .probe7(dropped_pd),
        .probe8(sram_buffered_pd),
        .probe9(dram_buffered_pd),
        .probe10(free_sram_cells),
        .probe11(free_dram_buckets),
        .probe12(sram_to_dram_credit),
        .probe13(sram_read_to_tx_credit),
        .probe14(sram_read_to_dram_credit),
        .probe15(dram_read_to_tx_credit)
    );

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin: ila_sram_voq_len_set
            ila_sram_voq_len ila_sram_voq_len_i (
                .clk(clk_450mhz_bufg),
                .probe0(start_traffic),
                .probe1(sram_voq_len[i])
            );
        end

        for (i = 0; i < PORT_NUM; i++) begin: ila_sram_voq_enter_congest_set
            ila_sram_voq_enter_congest ila_sram_voq_enter_congest_i (
                .clk(clk_450mhz_bufg),
                .probe0(start_traffic),
                .probe1(sram_voq_enter_congest_state[i])
            );
        end

        for (i = 0; i < PORT_NUM; i++) begin: ila_sram_voq_remove_congest_set
            ila_sram_voq_remove_congest ila_sram_voq_remove_congest_i (
                .clk(clk_450mhz_bufg),
                .probe0(start_traffic),
                .probe1(sram_voq_remove_congest_state[i])
            );
        end

        for (i = 0; i < PORT_NUM; i++) begin: ila_sram_voq_state_set
            ila_sram_voq_state ila_sram_voq_state_i (
                .clk(clk_450mhz_bufg),
                .probe0(start_traffic),
                .probe1(sram_voq_state[i])
            );
        end

        for (i = 0; i < PORT_NUM; i++) begin: ila_port_tx_credit_set
            ila_port_tx_credit ila_port_tx_credit_i (
                .clk(clk_450mhz_bufg),
                .probe0(start_traffic),
                .probe1(port_tx_credit[i])
            );
        end

        for (i = 0; i < PORT_NUM; i++) begin: ila_dram_voq_balance_set
            ila_dram_voq_balance ila_dram_voq_balance_i (
                .clk(clk_450mhz_bufg),
                .probe0(start_traffic),
                .probe1(dram_voq_balance[i])
            );
        end

        for (i = 0; i < PORT_NUM; i++) begin: ila_sram_voq_balance_set
            ila_sram_voq_balance ila_sram_voq_balance_i (
                .clk(clk_450mhz_bufg),
                .probe0(start_traffic),
                .probe1(sram_voq_balance[i])
            );
        end
    endgenerate

endmodule