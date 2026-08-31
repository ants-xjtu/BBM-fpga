`timescale 1ns / 1ps

module hb_switch (
    input  wire         clk_100mhz_p,
    input  wire         clk_100mhz_n,
    // input               global_rst_n,
    output              hbm_cattrip_output
);

    // MMCM模块分频参数
    localparam MMCM_DIVCLK_DIVIDE = 1;
    localparam MMCM_CLKFBOUT_MULT_F = 9; // 1000
    localparam MMCM_CLKIN1_PERIOD = 10; // 100

    localparam MMCM_CLKOUT0_DIVIDE_F = 2.25; // 400
    localparam MMCM_CLKOUT1_DIVIDE_F = 6; // 150
    localparam MMCM_CLKOUT2_DIVIDE_F = 5; // 180
    localparam MMCM_CLKOUT3_DIVIDE_F = 4; // 225
    localparam MMCM_CLKOUT4_DIVIDE_F = 3; // 300
    localparam MMCM_CLKOUT5_DIVIDE_F = 2; //450

    (* keep = "TRUE" *) wire clk_100mhz_ibufds; // 100Mhz时钟差分时钟输出单端时钟
    (* keep = "TRUE" *) wire clk_100mhz_bufg; // 100Mhz全局时钟输出，MMCM输入，系统全局复位信号同步于这个时钟

    (* keep = "TRUE" *) wire clk_450mhz; // MMCM输出分频后的信号，将100Mhz -> 450Mhz
    (* keep = "TRUE" *) wire clk_450mhz_bufg; // 经过全局缓冲分配的内部时钟，所有内部系统同步于这个时钟

    (* keep = "TRUE" *) wire clk_400mhz; 
    (* keep = "TRUE" *) wire clk_400mhz_bufg; 

    (* keep = "TRUE" *) wire clk_300mhz; 
    (* keep = "TRUE" *) wire clk_300mhz_bufg; 

    (* keep = "TRUE" *) wire clk_225mhz;
    (* keep = "TRUE" *) wire clk_225mhz_bufg; 

    (* keep = "TRUE" *) wire clk_180mhz; 
    (* keep = "TRUE" *) wire clk_180mhz_bufg; 

    (* keep = "TRUE" *) wire clk_150mhz; 
    (* keep = "TRUE" *) wire clk_150mhz_bufg;

    wire sys_clk;
    assign sys_clk = clk_400mhz_bufg; // 系统时钟400mhz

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

    // 全局复位信号
    wire global_rst_n;
    assign global_rst_n = 1;

    wire mmcm_locked; // MMCM锁定信号

    // 用户控制的异步复位信号，低电平有效，连接外部按键或者通过VIO接入
    // 这个复位信号不能控制MMCM，否则会造成ILA异常
    wire user_rst_n; 

    // 通过VIO控制外部复位信号，初始为0，表示复位状态，需要用户手动解除复位

    wire [31:0] index;

    vio_0 vio_i (
        .clk(clk_100mhz_bufg),
        .probe_out0(user_rst_n),
        .probe_out1(index)
    );

    // 外部复位信号进行同步
    (* ASYNC_REG = "TRUE" *) reg global_rst_r1_n;
    (* ASYNC_REG = "TRUE" *) reg global_rst_r2_n;
    // 全局复位信号计数器，延迟复位
    reg [3:0] cnt_rst;
    // MMCM复位信号
    reg rst_mmcm_n = 0;
    // 双触发器转换外部输入复位信号，100Mhz对齐
    (* ASYNC_REG = "TRUE" *) reg user_rst_r1_n;
    (* ASYNC_REG = "TRUE" *) reg user_rst_r2_n;
    // 双触发器CDC，450Mhz对齐
    (* ASYNC_REG = "TRUE" *) reg sys_rst_r1_n;
    (* ASYNC_REG = "TRUE" *) reg sys_rst_r2_n;

    // apb reset
    wire APB_0_PRESET_N;

    always @(posedge clk_100mhz_bufg or negedge global_rst_n) begin
        if (~global_rst_n) begin
            global_rst_r1_n <= 1'b0;
            global_rst_r2_n <= 1'b0;
        end
        else begin
            global_rst_r1_n <= 1'b1;
            global_rst_r2_n <= global_rst_r1_n;
        end
    end

    // 设置计数器进行延迟复位MMCM
    always @(posedge clk_100mhz_bufg or negedge global_rst_n) begin
        if (~global_rst_n) begin
            cnt_rst <= 0;
        end
        else begin
            if (~global_rst_n) begin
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
    always @(posedge clk_100mhz_bufg or negedge global_rst_n) begin
        if (~global_rst_n) begin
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
    always @(posedge clk_100mhz_bufg or negedge global_rst_n) begin
        if (~global_rst_n) begin
            user_rst_r1_n <= 1'b0;
            user_rst_r2_n <= 1'b0;
        end
        else begin
            user_rst_r1_n <= user_rst_n;
            user_rst_r2_n <= user_rst_r1_n;
        end
    end

    // VIO reset
    wire user_rst_100_n;
    assign user_rst_100_n = user_rst_r2_n;

    // internal reset
    wire internal_rst_n;
    assign internal_rst_n = user_rst_100_n & mmcm_locked;
    
    // hbm reset
    assign APB_0_PRESET_N = global_rst_r2_n;

    // 将系统复位信号同步至450Mhz
    always @(posedge sys_clk or negedge internal_rst_n) begin
        if (~internal_rst_n) begin
            sys_rst_r1_n <= 1'b0;
            sys_rst_r2_n <= 1'b0;
        end
        else begin
            sys_rst_r1_n <= 1'b1;
            sys_rst_r2_n <= sys_rst_r1_n;
        end
    end

    // 生成内部系统可用的复位信号，该信号释放同步于450Mhz
    wire sys_rst_n;
    assign sys_rst_n = sys_rst_r2_n;

    wire sys_rst_n_bufg;
    // 全局分发复位信号
    BUFG sys_rst_bufg (
        .I(sys_rst_n),
        .O(sys_rst_n_bufg)
    );

    // MMCM分频模块
    MMCME4_ADV #(
        .BANDWIDTH            ("OPTIMIZED"), // 抖动优化方式
        .CLKOUT4_CASCADE      ("FALSE"), // 使用标准分频
        .COMPENSATION         ("INTERNAL"), // 内部反馈
        .STARTUP_WAIT         ("FALSE"), // 不等待lock信号
        .DIVCLK_DIVIDE        (MMCM_DIVCLK_DIVIDE), // 1
        .CLKFBOUT_MULT_F      (MMCM_CLKFBOUT_MULT_F), // 10, 100Mhz x 10 / 1 = 900Mhz
        .CLKFBOUT_PHASE       (0.000), // 反馈时钟无相位偏移
        .CLKFBOUT_USE_FINE_PS ("FALSE"), // 反馈时钟无需相位调整
        .CLKOUT0_DIVIDE_F     (MMCM_CLKOUT0_DIVIDE_F), // 400
        .CLKOUT0_PHASE        (0.000), // CLKOUT0 无相位偏移
        .CLKOUT0_DUTY_CYCLE   (0.500), // 占空比 50%
        .CLKOUT0_USE_FINE_PS  ("FALSE"), // CLKOUT0 无需相位调整
        .CLKOUT1_DIVIDE       (MMCM_CLKOUT1_DIVIDE_F), // 150
        .CLKOUT2_DIVIDE       (MMCM_CLKOUT2_DIVIDE_F), // 180
        .CLKOUT3_DIVIDE       (MMCM_CLKOUT3_DIVIDE_F), // 225
        .CLKOUT4_DIVIDE       (MMCM_CLKOUT4_DIVIDE_F), // 300
        .CLKOUT5_DIVIDE       (MMCM_CLKOUT5_DIVIDE_F), // 450
        .CLKOUT6_DIVIDE       (),
        .CLKIN1_PERIOD        (MMCM_CLKIN1_PERIOD), // 10, 10ns = 100Mhz
        .REF_JITTER1          (0.010)) // 1% 抖动
    u_mmcm_0 (
        // Output clock
        .CLKFBOUT            (), // 反馈时钟，不连接说明使用内部反馈
        .CLKFBOUTB           (), // 反馈时钟取反，不使用
        .CLKOUT0             (clk_400mhz), // 时钟输出0

        .CLKOUT0B            (), // 时钟输出0的取反，不使用
        .CLKOUT1             (clk_150mhz),
        .CLKOUT1B            (),
        .CLKOUT2             (clk_180mhz),
        .CLKOUT2B            (),
        .CLKOUT3             (clk_225mhz),
        .CLKOUT3B            (),
        .CLKOUT4             (clk_300mhz),
        .CLKOUT5             (clk_450mhz),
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

    BUFG clk_400mhz_bufg_i (
        .I(clk_400mhz),
        .O(clk_400mhz_bufg)
    );

    BUFG clk_300mhz_bufg_i (
        .I(clk_300mhz),
        .O(clk_300mhz_bufg)
    );

    BUFG clk_225mhz_bufg_i (
        .I(clk_225mhz),
        .O(clk_225mhz_bufg)
    );

    BUFG clk_180mhz_bufg_i (
        .I(clk_180mhz),
        .O(clk_180mhz_bufg)
    );

    BUFG clk_150mhz_bufg_i (
        .I(clk_150mhz),
        .O(clk_150mhz_bufg)
    );

    // user logic
    localparam PD_WIDTH = 32;
    localparam CELL_DATA_WIDTH = 4096;
    localparam SRAM_ADDR_WIDTH = 12;
    localparam CELL_NUM_WIDTH = 6;
    localparam PORT_NUM = 8;
    localparam PORT_WIDTH = 3;
    localparam PD_NUM_WIDTH = 32;
    localparam DRAM_BUCKET_ADDR_WIDTH = 14; // 16K buckets
    localparam WBUFFER_ADDR_WIDTH = 8;
    localparam PREFETCH_ADDR_WIDTH = 9;
    localparam DRAM_VOQ_FIFO_DEPTH = 1 << 11; // 2K PD per dram voq
    localparam SRAM_VOQ_FIFO_DEPTH = 1 << 10; // 1K PD per sram voq
    localparam PORT_TX_FIFO_DEPTH = 16; // prefetch queue depth
    localparam READ_DATA_FIFO_DEPTH = 64;
    localparam PACKED_PD_NUM = 1;
    localparam PD_CELL_NUM = 16;
    localparam VOQ_DEPTH_WIDTH = 15;
    localparam MAX_DRAM_VOQ_DEPTH = 1 << 11;
    localparam AQM_DROP_TH = 1 << 13; // 8k pkts
    // hbm
    localparam HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    localparam AXI_PORT_NUM = 8;
    localparam AXI_PORT_WIDTH = 4;
    localparam MAX_AXI_PORT_NUM = 16;
    localparam STACK_WIDTH = 1;
    localparam BURST_SIZE = 5;
    localparam BURST_LENGTH = 4;
    localparam HBM_DATA_WIDTH = 256;
    localparam string PORT_RATE = "100G";
    localparam integer ROUTE_SRAM_QUOTA = 1;
    localparam integer ROUTE_DRAM_QUOTA = 1;

    // related parameters
    localparam PACKED_CELL_NUM = PD_CELL_NUM * PACKED_PD_NUM;
    localparam SRAM_READ_REQ_FIFO_DEPTH = 1 << PREFETCH_ADDR_WIDTH;
    localparam DRAM_READ_REQ_FIFO_DEPTH = 1 << PREFETCH_ADDR_WIDTH;
    localparam WBUFFER_CREDITS = 1 << WBUFFER_ADDR_WIDTH;
    localparam PORT_BUFFER_CREDITS = 1 << PREFETCH_ADDR_WIDTH >> PORT_WIDTH;
    localparam TXN_DATA_WIDTH = CELL_DATA_WIDTH;

    // start
    wire switch_running;
    reg start_traffic = 0;
    reg stop_traffic = 1;
    reg [7:0] start_cnt = 0;

    always @(posedge sys_clk) begin
        if (~sys_rst_n_bufg) begin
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
            else if (start_cnt < 100) begin
                // pause 100 cycles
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
    wire [PD_NUM_WIDTH-1:0] total_pkt;
    wire [PD_NUM_WIDTH-1:0] accepted_pkt;
    wire [PD_NUM_WIDTH-1:0] dropped_pkt [0:PORT_NUM-1];
    wire [PD_NUM_WIDTH-1:0] total_dropped_pkt;
    // wire [PD_NUM_WIDTH-1:0] sram_buffered_pd;
    // wire [PD_NUM_WIDTH-1:0] dram_buffered_pd;
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;
    wire [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1];
    wire [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1];
    wire [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1];
    wire voq_state [0:PORT_NUM-1];
    // dram temp
    wire DRAM_0_STAT_CATTRIP;
    wire [6:0] DRAM_0_STAT_TEMP;
    // debug
    wire d_cell_prefetch_write_en;
    wire [PREFETCH_ADDR_WIDTH-1:0] d_cell_prefetch_write_addr;
    wire d_cell_prefetch_read_en;
    wire [PREFETCH_ADDR_WIDTH-1:0] d_cell_prefetch_read_addr;
    wire d_cell_rdy_map;
    wire d_update_map;
    wire d_dram_write_en;
    // stat
    wire [$clog2(WBUFFER_CREDITS):0] wbuffer_usage;
    wire [31:0] sram_usage;
    wire [31:0] dram_usage;

    // signal for ila
    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_0;
    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_1;
    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_2;
    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_3;
    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_4;
    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_5;
    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_6;
    reg [SRAM_ADDR_WIDTH-1:0] sram_voq_len_7;

    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_0;
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_1;
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_2;
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_3;
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_4;
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_5;
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_6;
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_7;

    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_0;
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_1;
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_2;
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_3;
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_4;
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_5;
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_6;
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len_7;

    reg [PD_NUM_WIDTH-1:0] dropped_pkt_0;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_1;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_2;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_3;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_4;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_5;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_6;
    reg [PD_NUM_WIDTH-1:0] dropped_pkt_7;

    reg voq_state_0;
    reg voq_state_1;
    reg voq_state_2;
    reg voq_state_3;
    reg voq_state_4;
    reg voq_state_5;
    reg voq_state_6;
    reg voq_state_7;

    always @(posedge sys_clk) begin
        sram_voq_len_0 <= sram_voq_len[0];
        sram_voq_len_1 <= sram_voq_len[1];
        sram_voq_len_2 <= sram_voq_len[2];
        sram_voq_len_3 <= sram_voq_len[3];
        sram_voq_len_4 <= sram_voq_len[4];
        sram_voq_len_5 <= sram_voq_len[5];
        sram_voq_len_6 <= sram_voq_len[6];
        sram_voq_len_7 <= sram_voq_len[7];
    end    

    always @(posedge sys_clk) begin
        dram_voq_len_0 <= dram_voq_len[0];
        dram_voq_len_1 <= dram_voq_len[1];
        dram_voq_len_2 <= dram_voq_len[2];
        dram_voq_len_3 <= dram_voq_len[3];
        dram_voq_len_4 <= dram_voq_len[4];
        dram_voq_len_5 <= dram_voq_len[5];
        dram_voq_len_6 <= dram_voq_len[6];
        dram_voq_len_7 <= dram_voq_len[7];
    end

    always @(posedge sys_clk) begin
        voq_len_0 <= voq_len[0];
        voq_len_1 <= voq_len[1];
        voq_len_2 <= voq_len[2];
        voq_len_3 <= voq_len[3];
        voq_len_4 <= voq_len[4];
        voq_len_5 <= voq_len[5];
        voq_len_6 <= voq_len[6];
        voq_len_7 <= voq_len[7];
    end

    always @(posedge sys_clk) begin
        dropped_pkt_0 <= dropped_pkt[0];
        dropped_pkt_1 <= dropped_pkt[1];
        dropped_pkt_2 <= dropped_pkt[2];
        dropped_pkt_3 <= dropped_pkt[3];
        dropped_pkt_4 <= dropped_pkt[4];
        dropped_pkt_5 <= dropped_pkt[5];
        dropped_pkt_6 <= dropped_pkt[6];
        dropped_pkt_7 <= dropped_pkt[7];
    end

    always @(posedge sys_clk) begin
        voq_state_0 <= voq_state[0];
        voq_state_1 <= voq_state[1];
        voq_state_2 <= voq_state[2];
        voq_state_3 <= voq_state[3];
        voq_state_4 <= voq_state[4];
        voq_state_5 <= voq_state[5];
        voq_state_6 <= voq_state[6];
        voq_state_7 <= voq_state[7];
    end

    reg sys_rst_top_r1_n;
    reg sys_rst_top_r2_n;

    always @(posedge sys_clk) begin
        sys_rst_top_r1_n <= sys_rst_n_bufg;
        sys_rst_top_r2_n <= sys_rst_top_r1_n;
    end

    switch_traffic_generator #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM)
    ) switch_traffic_generator_i (
        // clock and reset
        .clk(sys_clk),
        .rst_n(sys_rst_top_r2_n),
        // start and stop
        .start_traffic(start_traffic),
        // pkt to switch
        .port_out(port_in),
        .cell_num_out(cell_num_in),
        .pkt_valid_out(pkt_valid),
        .next_pkt_out(next_pkt),
        .cell_out(cell_in),
        .cell_valid_out(cell_valid_in),
        .cell_rd(cell_rd)
    );

    wire [31:0] turn;
    wire req_valid_in, req_rdy_in, wdata_valid_in, wdata_rdy_in;
    wire sram_read_en, sram_write_en;

    wire wdata_valid [0:AXI_PORT_NUM-1];
    wire wdata_rdy [0:AXI_PORT_NUM-1];
    wire req_valid [0:AXI_PORT_NUM-1];
    wire req_rdy [0:AXI_PORT_NUM-1];
    wire axi_awvalid [0:MAX_AXI_PORT_NUM-1];
    wire axi_awready [0:MAX_AXI_PORT_NUM-1];
    wire axi_wvalid [0:MAX_AXI_PORT_NUM-1];
    wire axi_wready [0:MAX_AXI_PORT_NUM-1];
    wire axi_arvalid [0:MAX_AXI_PORT_NUM-1];
    wire axi_arready [0:MAX_AXI_PORT_NUM-1];

    wire [AXI_PORT_NUM-1:0] wdata_valid_flat;
    wire [AXI_PORT_NUM-1:0] wdata_rdy_flat;
    wire [AXI_PORT_NUM-1:0] req_valid_flat;
    wire [AXI_PORT_NUM-1:0] req_rdy_flat;
    wire [MAX_AXI_PORT_NUM-1:0] axi_awvalid_flat;
    wire [MAX_AXI_PORT_NUM-1:0] axi_awready_flat;
    wire [MAX_AXI_PORT_NUM-1:0] axi_wvalid_flat;
    wire [MAX_AXI_PORT_NUM-1:0] axi_wready_flat;
    wire [MAX_AXI_PORT_NUM-1:0] axi_arvalid_flat;
    wire [MAX_AXI_PORT_NUM-1:0] axi_arready_flat;

    wire wbuffer_hit;
    // wire req_checked_type;
    // wire req_checked_valid;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] tag_lhs;
    wire tag_lhs_valid;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] tag_rhs;
    wire tag_rhs_valid;
    wire [WBUFFER_ADDR_WIDTH-1:0] sched_wbuffer_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] wr_wbuffer_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] next_wbuffer_addr;
    wire alloc_wbuffer;
    wire [15:0] wbuffer_hit_cnt;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] next_dram_bucket_addr;
    wire [WBUFFER_ADDR_WIDTH:0] wbuffer_read_queue_len;
    wire [WBUFFER_ADDR_WIDTH+1:0] dram_write_queue_len;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_queue_len;
    wire [WBUFFER_ADDR_WIDTH:0] wbuffer_read_meta_queue_len;
    wire [WBUFFER_ADDR_WIDTH:0] wbuffer_read_data_queue_len;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_meta_queue_len;
    wire [WBUFFER_ADDR_WIDTH:0] dram_read_data_queue_len;
    wire [31:0] dram_read_req_cnt;
    wire [31:0] dram_read_data_cnt;
    wire [PREFETCH_ADDR_WIDTH-1:0] prefetch_addr_req;
    wire [PREFETCH_ADDR_WIDTH-1:0] prefetch_addr_return;
    wire [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] sram_voq_depth [0:PORT_NUM-1];
    wire [$clog2(DRAM_VOQ_FIFO_DEPTH)-1:0] dram_voq_depth [0:PORT_NUM-1];
    wire [PORT_WIDTH-1:0] dram_enqueue_port;
    wire [PORT_WIDTH-1:0] dram_dequeue_port;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr;
    wire wbuffer_tag_read_en;
    wire [WBUFFER_ADDR_WIDTH-1:0] wbuffer_tag_read_addr;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] wr_dram_addr_reg;
    wire [WBUFFER_ADDR_WIDTH-1:0] wr_wbuffer_addr_reg;
    wire wr_valid_reg;
    wire wr_en;
    wire dram_read_en;
    wire dram_write_en;
    wire wbuffer_read_data_valid;
    wire wbuffer_read_data_rd;
    wire dram_read_data_valid;
    wire dram_read_data_rd;

    wire req_sched_valid;
    wire req_sched_type;
    wire req_sched_rd;
    wire req_checked_valid;
    wire req_checked_type;
    wire req_checked_rd;
    wire req_splitted_valid;
    wire req_splitted_type;
    wire req_splitted_rd;
    wire req_out_valid;
    wire req_out_type;
    wire req_out_rd;

    wire wbuffer_read_en;
    wire wbuffer_read_rd;
    wire wbuffer_read_en_reg;
    wire increase_wbuffer_credit;
    wire decrease_wbuffer_credit;

    wire [15:0] wr_req_cnt;

    wire d_apb_complete;
    wire d_dlb_running;
    wire d_hbm_running;
    wire d_tm_running;

    generate
        genvar ii;
        for (ii = 0; ii < AXI_PORT_NUM; ii = ii + 1) begin : to_flat_wire_1
            assign wdata_valid_flat[ii] = wdata_valid[ii];
            assign wdata_rdy_flat[ii] = wdata_rdy[ii];
            assign req_valid_flat[ii] = req_valid[ii];
            assign req_rdy_flat[ii] = req_rdy[ii];
        end
        for (ii = 0; ii < MAX_AXI_PORT_NUM; ii = ii + 1) begin : to_flat_wire_2
            assign axi_awvalid_flat[ii] = axi_awvalid[ii];
            assign axi_awready_flat[ii] = axi_awready[ii];
            assign axi_wvalid_flat[ii] = axi_wvalid[ii];
            assign axi_wready_flat[ii] = axi_wready[ii];
            assign axi_arvalid_flat[ii] = axi_arvalid[ii];
            assign axi_arready_flat[ii] = axi_arready[ii];
        end
    endgenerate


    wire [31:0] total_read_bytes;
    wire [31:0] total_write_bytes;


    switch_top_hybrid #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_NUM_WIDTH(PD_NUM_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH),
        .READ_DATA_FIFO_DEPTH(READ_DATA_FIFO_DEPTH),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .MAX_DRAM_VOQ_DEPTH(MAX_DRAM_VOQ_DEPTH),
        .AQM_DROP_TH(AQM_DROP_TH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .MAX_AXI_PORT_NUM(MAX_AXI_PORT_NUM),
        .STACK_WIDTH(STACK_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .BURST_SIZE(BURST_SIZE),
        .BURST_LENGTH(BURST_LENGTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .PORT_RATE(PORT_RATE),
        .WBUFFER_CREDITS(WBUFFER_CREDITS),
        .PORT_BUFFER_CREDITS(PORT_BUFFER_CREDITS),
        .ROUTE_SRAM_QUOTA(ROUTE_SRAM_QUOTA),
        .ROUTE_DRAM_QUOTA(ROUTE_DRAM_QUOTA)
    ) switch_top_hybrid_i (
        // debug
        .d_req_sched_valid(req_sched_valid),
        .d_req_sched_type(req_sched_type),
        .d_req_sched_rd(req_sched_rd),
        .d_req_checked_valid(req_checked_valid),
        .d_req_checked_type(req_checked_type),
        .d_req_checked_rd(req_checked_rd),
        .d_req_splitted_valid(req_splitted_valid),
        .d_req_splitted_type(req_splitted_type),
        .d_req_splitted_rd(req_splitted_rd),
        .d_req_out_valid(req_out_valid),
        .d_req_out_type(req_out_type),
        .d_req_out_rd(req_out_rd),

        .d_wbuffer_read_en(wbuffer_read_en),
        .d_wbuffer_read_rd(wbuffer_read_rd),
        .d_wbuffer_read_en_reg(wbuffer_read_en_reg),
        .d_increase_wbuffer_credit(increase_wbuffer_credit),
        .d_decrease_wbuffer_credit(decrease_wbuffer_credit),

        .d_wr_req_cnt(wr_req_cnt),
        // .d_cell_prefetch_write_en(d_cell_prefetch_write_en),
        // .d_cell_prefetch_write_addr(d_cell_prefetch_write_addr),
        // .d_cell_prefetch_read_en(d_cell_prefetch_read_en),
        // .d_cell_prefetch_read_addr(d_cell_prefetch_read_addr),
        // .d_cell_rdy_map(d_cell_rdy_map),
        // .d_update_map(d_update_map),
        // .d_wbuffer_hit(wbuffer_hit),
        // .d_req_checked_valid(req_checked_valid),
        // .d_req_checked_type(req_checked_type),
        // .d_tag_lhs(tag_lhs),
        // .d_tag_lhs_valid(tag_lhs_valid),
        // .d_tag_rhs(tag_rhs),
        // .d_tag_rhs_valid(tag_rhs_valid),
        // .d_sched_wbuffer_addr(sched_wbuffer_addr),
        // .d_wr_wbuffer_addr(wr_wbuffer_addr),
        // .d_next_wbuffer_addr(next_wbuffer_addr),
        // .d_alloc_wbuffer(alloc_wbuffer),
        .d_wbuffer_hit_cnt(wbuffer_hit_cnt),
        // .d_next_dram_bucket_addr(next_dram_bucket_addr),
        // .d_wbuffer_read_queue_len(wbuffer_read_queue_len),
        // .d_dram_write_queue_len(dram_write_queue_len),
        // .d_dram_read_queue_len(dram_read_queue_len),
        // .d_wbuffer_read_meta_queue_len(wbuffer_read_meta_queue_len),
        // .d_wbuffer_read_data_queue_len(wbuffer_read_data_queue_len),
        // .d_dram_read_meta_queue_len(dram_read_meta_queue_len),
        // .d_dram_read_data_queue_len(dram_read_data_queue_len),
        // .d_dram_read_req_cnt(dram_read_req_cnt),
        // .d_dram_read_data_cnt(dram_read_data_cnt),
        // .d_prefetch_addr_req(prefetch_addr_req),
        // .d_prefetch_addr_return(prefetch_addr_return),
        // .d_sram_voq_depth(sram_voq_depth),
        // .d_dram_voq_depth(dram_voq_depth),
        // .d_dram_enqueue_port(dram_enqueue_port),
        // .d_dram_dequeue_port(dram_dequeue_port),
        // .d_wr_dram_addr(wr_dram_addr),
        // .d_wbuffer_tag_read_en(wbuffer_tag_read_en),
        // .d_wbuffer_tag_read_addr(wbuffer_tag_read_addr),
        // .d_wr_dram_addr_reg(wr_dram_addr_reg),
        // .d_wr_wbuffer_addr_reg(wr_wbuffer_addr_reg),
        // .d_wr_valid_reg(wr_valid_reg),
        // .d_wr_en(wr_en),
        .d_dram_read_en(dram_read_en),
        .d_dram_write_en(dram_write_en),
        .d_wbuffer_read_data_valid(wbuffer_read_data_valid),
        .d_wbuffer_read_data_rd(wbuffer_read_data_rd),
        .d_dram_read_data_valid(dram_read_data_valid),
        .d_dram_read_data_rd(dram_read_data_rd),
        // .d_apb_complete(d_apb_complete),
        // .d_dlb_running(d_dlb_running),
        // .d_tm_running(d_tm_running),
        // .d_hbm_running(d_hbm_running),
        // clock and reset
        .HBM_REF_CLK_0(HBM_REF_CLK_0), // 100mhz
        .APB_0_PCLK(APB_0_PCLK), // 100mhz
        .APB_0_PRESET_N(APB_0_PRESET_N), // 100mhz同步释放
        .clk(sys_clk),
        .rst_n(sys_rst_top_r2_n),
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
        .total_pkt(total_pkt),
        .accepted_pkt(accepted_pkt),
        .dropped_pkt(dropped_pkt),
        .total_dropped_pkt(total_dropped_pkt),
        // .sram_buffered_pd(sram_buffered_pd),
        // .dram_buffered_pd(dram_buffered_pd),
        .free_sram_cells(free_sram_cells),
        .sram_voq_len(sram_voq_len),
        .voq_len(voq_len),
        .dram_voq_len(dram_voq_len),
        .voq_state(voq_state),
        // dram temp
        .DRAM_0_STAT_CATTRIP(DRAM_0_STAT_CATTRIP),
        .DRAM_0_STAT_TEMP(DRAM_0_STAT_TEMP),
        // start signal
        .running(switch_running),
        // for debugging
        .start_traffic(start_traffic),
        .turn(turn),
        .wbuffer_usage(wbuffer_usage),
        .sram_usage(sram_usage),
        .dram_usage(dram_usage),
        .dram_req_valid_out(req_valid_in),
        .dram_req_rd_out(req_rdy_in),
        .dram_write_data_valid_out(wdata_valid_in),
        .dram_write_data_rd_out(wdata_rdy_in),
        .sram_write_en_out(sram_write_en),
        .sram_read_en_out(sram_read_en),

        .wdata_valid(wdata_valid),
        .wdata_rdy(wdata_rdy),
        .req_valid(req_valid),
        .req_rdy(req_rdy),
        .axi_awvalid(axi_awvalid),
        .axi_awready(axi_awready),
        .axi_wvalid(axi_wvalid),
        .axi_wready(axi_wready),
        .axi_arvalid(axi_arvalid),
        .axi_arready(axi_arready)
    );

    // buffer throughput
    wire [3:0] tm_dram_read_done;
    wire [3:0] tm_dram_write_done;
    wire [3:0] dram_read_done;
    wire [3:0] wbuffer_read_done;
    wire [3:0] dram_req_done;
    wire [3:0] dram_write_done;
    wire [3:0] sram_read_done;
    wire [3:0] sram_write_done;

    assign tm_dram_read_done = {2'b11, dram_read_en, 1'b1};
    assign tm_dram_write_done = {2'b11, dram_write_en, 1'b1};
    assign dram_read_done = {2'b11, dram_read_data_valid, dram_read_data_rd};
    assign wbuffer_read_done = {2'b11, wbuffer_read_data_valid, wbuffer_read_data_rd};
    assign dram_req_done = {2'b11, req_valid_in, req_rdy_in};
    assign dram_write_done = {2'b11, wdata_valid_in, wdata_rdy_in};
    assign sram_read_done = {2'b11, sram_read_en, 1'b1};
    assign sram_write_done = {2'b11, sram_write_en, 1'b1};

    wire [31:0] out;
    reg [31:0] out_reg;

    multiplexer mux(
        .clk(sys_clk),
        .rst_n(sys_rst_top_r2_n),
        // start signal
        .probe0(0 + $unsigned({start_traffic})),
        // pkt admin
        .probe1(0 + $unsigned({d_tm_running})),
        .probe2(0 + $unsigned({d_hbm_running})),
        // port tx
        .probe3(0 + $unsigned({pd_tx})),
        .probe4(0 + $unsigned({port_tx})),
        .probe5(0 + $unsigned({cell_tx})),
        // tm stats
        .probe6(0 + $unsigned({sram_usage})),
        .probe7(0 + $unsigned({dram_usage})),
        .probe8(0 + $unsigned({total_dropped_pkt})),
        .probe9(0 + $unsigned({free_sram_cells})),
        .probe10(0 + $unsigned({wbuffer_usage})),
        // voq port 0
        .probe11(0 + $unsigned({sram_voq_len_0})),
        .probe12(0 + $unsigned({dram_voq_len_0})),
        .probe13(0 + $unsigned({voq_len_0})),
        .probe14(0 + $unsigned({dropped_pkt_0})),
        .probe15(0 + $unsigned({voq_state_0})),
        // voq port 1
        .probe16(0 + $unsigned({sram_voq_len_1})),
        .probe17(0 + $unsigned({dram_voq_len_1})),
        .probe18(0 + $unsigned({voq_len_1})),
        .probe19(0 + $unsigned({dropped_pkt_1})),
        .probe20(0 + $unsigned({voq_state_1})),
        // voq port 2
        .probe21(0 + $unsigned({sram_voq_len_2})),
        .probe22(0 + $unsigned({dram_voq_len_2})),
        .probe23(0 + $unsigned({voq_len_2})),
        .probe24(0 + $unsigned({dropped_pkt_2})),
        .probe25(0 + $unsigned({voq_state_2})),
        // voq port 3
        .probe26(0 + $unsigned({sram_voq_len_3})),
        .probe27(0 + $unsigned({dram_voq_len_3})),
        .probe28(0 + $unsigned({voq_len_3})),
        .probe29(0 + $unsigned({dropped_pkt_3})),
        .probe30(0 + $unsigned({voq_state_3})),
        // voq port 4
        .probe31(0 + $unsigned({sram_voq_len_4})),
        .probe32(0 + $unsigned({dram_voq_len_4})),
        .probe33(0 + $unsigned({voq_len_4})),
        .probe34(0 + $unsigned({dropped_pkt_4})),
        .probe35(0 + $unsigned({voq_state_4})),
        // voq port 5
        .probe36(0 + $unsigned({sram_voq_len_5})),
        .probe37(0 + $unsigned({dram_voq_len_5})),
        .probe38(0 + $unsigned({voq_len_5})),
        .probe39(0 + $unsigned({dropped_pkt_5})),
        .probe40(0 + $unsigned({voq_state_5})),
        // voq port 6
        .probe41(0 + $unsigned({sram_voq_len_6})),
        .probe42(0 + $unsigned({dram_voq_len_6})),
        .probe43(0 + $unsigned({voq_len_6})),
        .probe44(0 + $unsigned({dropped_pkt_6})),
        .probe45(0 + $unsigned({voq_state_6})),
        // voq port 7
        .probe46(0 + $unsigned({sram_voq_len_7})),
        .probe47(0 + $unsigned({dram_voq_len_7})),
        .probe48(0 + $unsigned({voq_len_7})),
        .probe49(0 + $unsigned({dropped_pkt_7})),
        .probe50(0 + $unsigned({voq_state_7})),
        // debug
        .probe51(0 + $unsigned({sram_write_done, sram_read_done, dram_write_done, dram_req_done, wbuffer_read_done, dram_read_done, tm_dram_write_done, tm_dram_read_done})),
        // debug
        .probe52(0 + $unsigned({wbuffer_hit_cnt, {wr_req_cnt << 4}})),
        .probe53(0 + $unsigned({axi_awvalid_flat, axi_awready_flat})),
        .probe54(0 + $unsigned({axi_wvalid_flat, axi_wready_flat})),
        .probe55(0 + $unsigned({axi_arvalid_flat, axi_aready_flat})),
        .probe56(0 + $unsigned({2'b00, req_sched_valid, req_sched_type, 3'b000, req_sched_rd, 2'b00, req_checked_valid, req_checked_type, 3'b000, req_checked_rd, 2'b00, req_splitted_valid, req_splitted_type, 3'b000, req_splitted_rd, 2'b00, req_out_valid, req_out_type, 3'b000, req_out_rd})),
        .probe57(0 + $unsigned({wbuffer_usage, 3'b0, decrease_wbuffer_credit, 3'b0, increase_wbuffer_credit, 3'b0, wbuffer_read_en, 3'b0, wbuffer_read_en_reg, 3'b0, wbuffer_read_rd})),
        // .probe58(0 + $unsigned({dram_read_meta_queue_len})),
        // .probe59(0 + $unsigned({dram_read_data_queue_len})),
        // .probe60(0 + $unsigned({dram_read_req_cnt})),
        // .probe61(0 + $unsigned({dram_read_data_cnt})),
        // .probe62(0 + $unsigned({req_checked_type})),
        // .probe63(0 + $unsigned({req_checked_valid})),
        .index(index),
        .out(out)
    );

    always @(posedge sys_clk) begin
        out_reg <= out;
    end

    ila_congest ila_congest_i (
        .clk(sys_clk),
        .probe0(start_traffic),
        .probe1(out_reg)
    );

    // ila_dcu ila_dcu_i (
    //     .clk(sys_clk),
    //     .probe0(start_traffic),
    //     .probe1(req_valid_in),
    //     .probe2(req_rdy_in),
    //     .probe3(wdata_valid_in),
    //     .probe4(wdata_rdy_in),
    //     .probe5(wbuffer_usage),
    //     .probe6(req_checked_valid),
    //     .probe7(req_checked_type),
    //     .probe8(wbuffer_hit),
    //     .probe9(wbuffer_hit_cnt),
    //     .probe10(tag_lhs),
    //     .probe11(tag_lhs_valid),
    //     .probe12(tag_rhs),
    //     .probe13(tag_rhs_valid),
    //     .probe14(sched_wbuffer_addr),
    //     .probe15(wr_wbuffer_addr_reg),
    //     .probe16(wr_dram_addr_reg),
    //     .probe17(wr_valid_reg),
    //     .probe18(wr_wbuffer_addr),
    //     .probe19(wr_dram_addr),
    //     .probe20(wr_en)
    // );

    // ila_hbm_manager ila_hbm_manager_i(
    //     .clk(sys_clk),
    //     .probe0(start_traffic),
    //     .probe1(req_valid_in),
    //     .probe2(req_rdy_in),
    //     .probe3(wdata_valid_in),
    //     .probe4(wdata_rdy_in),
    //     .probe5(wdata_valid_flat),
    //     .probe6(wdata_rdy_flat),
    //     .probe7(req_valid_flat),
    //     .probe8(req_rdy_flat),
    //     .probe9(axi_awvalid_flat),
    //     .probe10(axi_awready_flat),
    //     .probe11(axi_wvalid_flat),
    //     .probe12(axi_wready_flat),
    //     .probe13(axi_arvalid_flat),
    //     .probe14(axi_arready_flat),
    //     .probe15(wbuffer_usage),
    //     .probe16(req_checked_valid),
    //     .probe17(req_checked_type),
    //     .probe18(wbuffer_hit),
    //     .probe19(wbuffer_hit_cnt),
    //     .probe20(tag_lhs),
    //     .probe21(tag_lhs_valid),
    //     .probe22(tag_rhs),
    //     .probe23(tag_rhs_valid),
    //     .probe24(sched_wbuffer_addr),
    //     .probe25(wr_wbuffer_addr_reg),
    //     .probe26(wr_dram_addr_reg),
    //     .probe27(wr_valid_reg),
    //     .probe28(wr_wbuffer_addr),
    //     .probe29(wr_dram_addr),
    //     .probe30(alloc_wbuffer)
    // );

endmodule
