`timescale 1ns / 1ps

module queue_manager_tb (

);
    
    parameter PD_WIDTH = 32;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 3;
    parameter CELL_NUM_WIDTH = 5;
    parameter SRAM_ADDR_WIDTH = 12;
    parameter DRAM_BUCKET_ADDR_WIDTH = 14;
    parameter WBUFFER_ADDR_WIDTH = 6;
    parameter PREFETCH_ADDR_WIDTH = 5;
    parameter DRAM_VOQ_FIFO_DEPTH = 16;
    parameter SRAM_VOQ_FIFO_DEPTH = 16;
    parameter PACKED_PD_NUM = 2;
    parameter PD_CELL_NUM = 3;
    parameter PACKED_CELL_NUM = 6;
    parameter VOQ_DEPTH_WIDTH = 20;
    parameter MAX_DRAM_VOQ_DEPTH = 6;

    // clock and reset
    reg clk;
    reg rst_n;
    // sram enqueue
    reg sram_enqueue;
    reg [PORT_WIDTH-1:0] sram_enqueue_port;
    reg [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num;
    reg [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;
    // dram enqueue
    reg dram_enqueue;
    reg [PORT_WIDTH-1:0] dram_enqueue_port;
    reg [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer;
    // sram to dram dequeue
    wire sram_to_dram_dequeue;
    wire [PD_WIDTH-1:0] pd_to_dram;
    reg pd_to_dram_rd;
    // port tx dequeue
    wire port_tx_dequeue;
    wire [PD_WIDTH-1:0] pd_to_tx;
    reg pd_to_tx_rd;
    // credit
    reg increase_egress_buffer_credit [0:PORT_NUM-1];
    // voq state
    reg voq_state [0:PORT_NUM-1];
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1];
    // start signal
    wire running;
    // debug
    wire [PREFETCH_ADDR_WIDTH:0] d_egress_buffer_balance [0:PORT_NUM-1];
    wire [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] d_sram_voq_depth [0:PORT_NUM-1];
    wire d_sram_to_dram_rd [0:PORT_NUM-1];
    wire d_port_tx_rd [0:PORT_NUM-1];
    wire d_sram_voq_rd [0:PORT_NUM-1];
    wire d_sram_voq_valid [0:PORT_NUM-1];

    reg [PORT_WIDTH-1:0] pd_to_tx_port;
    reg [PORT_WIDTH-1:0] pd_to_dram_port;

    integer i;
    always @(*) begin
        pd_to_tx_port = pd_to_tx[CELL_NUM_WIDTH + PORT_WIDTH-1:CELL_NUM_WIDTH];
        pd_to_dram_port = pd_to_dram[CELL_NUM_WIDTH + PORT_WIDTH-1:CELL_NUM_WIDTH];   
    end

    // sram to dram
    reg pd_to_dram_valid_reg;
    reg [CELL_NUM_WIDTH-1:0] dram_cell_cnt;

    // pd out
    wire pd_location;
    reg pd_location_reg;
    reg pd_to_tx_valid_reg;
    reg [CELL_NUM_WIDTH-1:0] tx_cell_cnt;
    assign pd_location = pd_to_tx[CELL_NUM_WIDTH + PORT_WIDTH];

    localparam STABLE = 0;
    localparam CONGEST = 1;

    localparam SRAM = 0;
    localparam DRAM = 1;

    // port tx control
    always @(posedge clk) begin
        if (~rst_n) begin
            pd_to_dram_rd <= 1;
            dram_cell_cnt <= 0;
        end
        else begin
            if (pd_to_dram_valid_reg) begin
                dram_cell_cnt <= dram_cell_cnt + 1;
                if (dram_cell_cnt == PD_CELL_NUM - 1) begin
                    dram_cell_cnt <= 0;
                    pd_to_dram_rd <= 1;
                end
            end

            if (pd_to_dram_rd) begin
                if (sram_to_dram_dequeue) begin
                    pd_to_dram_valid_reg <= 1;
                    dram_cell_cnt <= dram_cell_cnt + 1;
                    pd_to_dram_rd <= 0;
                end
                else begin
                    pd_to_dram_valid_reg <= 0;
                    dram_cell_cnt <= 0;
                end
            end
        end
    end

    // port tx control
    always @(posedge clk) begin
        if (~rst_n) begin
            pd_to_tx_rd <= 1;
            tx_cell_cnt <= 0;
        end
        else begin
            if (pd_to_tx_valid_reg) begin
                tx_cell_cnt <= tx_cell_cnt + 1;
                if (pd_location == SRAM && tx_cell_cnt == PD_CELL_NUM - 1) begin
                    tx_cell_cnt <= 0;
                    pd_to_tx_rd <= 1;
                end
                else if (pd_location == DRAM && tx_cell_cnt == PACKED_CELL_NUM - 1) begin
                    tx_cell_cnt <= 0;
                    pd_to_tx_rd <= 1;
                end
            end

            if (pd_to_tx_rd) begin
                if (port_tx_dequeue) begin
                    pd_to_tx_valid_reg <= 1;
                    pd_location_reg <= pd_location;
                    tx_cell_cnt <= tx_cell_cnt + 1;
                    pd_to_tx_rd <= 0;
                end
                else begin
                    pd_to_tx_valid_reg <= 0;
                    tx_cell_cnt <= 0;
                end
            end
        end
    end

    queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .MAX_DRAM_VOQ_DEPTH(MAX_DRAM_VOQ_DEPTH)
    ) UUT (
        // debug
        .d_egress_buffer_balance(d_egress_buffer_balance),
        .d_sram_voq_depth(d_sram_voq_depth),
        .d_sram_to_dram_rd(d_sram_to_dram_rd),
        .d_port_tx_rd(d_port_tx_rd),
        .d_sram_voq_rd(d_sram_voq_rd),
        .d_sram_voq_valid(d_sram_voq_valid),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram enqueue
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // sram to dram dequeue
        .sram_to_dram_dequeue(sram_to_dram_dequeue),
        .pd_to_dram(pd_to_dram),
        .pd_to_dram_rd(pd_to_dram_rd),
        // port tx dequeue
        .port_tx_dequeue(port_tx_dequeue),
        .pd_to_tx(pd_to_tx),
        .pd_to_tx_rd(pd_to_tx_rd),
        // credit
        .increase_egress_buffer_credit(increase_egress_buffer_credit),
        // voq state
        .voq_state(voq_state),
        .dram_voq_len(dram_voq_len),
        // start signal
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("queue_manager_tb.vcd");
        $dumpvars(0, queue_manager_tb);
    end

    initial begin
        rst_n = 0;
        sram_enqueue = 0;
        dram_enqueue = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            increase_egress_buffer_credit[i] = 0;
            voq_state[i] = STABLE;
            dram_voq_len[i] = 0;
        end
       
        #11;
        rst_n = 1;

        #30;
        fork
            // sram enqueue
            begin
                sram_enqueue_start_buffer = 0;
                repeat (6) begin
                    sram_enqueue = 1;
                    sram_enqueue_port = 0;
                    sram_enqueue_start_buffer += 3;
                    sram_enqueue_cell_num = 3;
                    #10;
                    sram_enqueue = 1;
                    sram_enqueue_port = 1;
                    sram_enqueue_start_buffer += 3;
                    sram_enqueue_cell_num = 3;
                    #10;
                    sram_enqueue = 1;
                    sram_enqueue_port = 2;
                    sram_enqueue_start_buffer += 3;
                    sram_enqueue_cell_num = 3;
                    #10;
                    sram_enqueue = 1;
                    sram_enqueue_port = 3;
                    sram_enqueue_start_buffer += 3;
                    sram_enqueue_cell_num = 3;
                    #10;
                end
                sram_enqueue = 0;
            end

            // voq state
            begin
                #100;
                voq_state[1] = CONGEST;
                #170;
                voq_state[3] = CONGEST;
                #250;
                voq_state[1] = STABLE;
                #30;
                voq_state[3] = STABLE;
            end

            begin
                #130;
                dram_voq_len[1] = 6;
                #30;
                dram_voq_len[3] = 6;
            end

            // dram enqueue
            begin
                #260;
                dram_enqueue_bucket = 0;
                dram_enqueue_wbuffer = 0;
                repeat (2) begin
                    dram_enqueue = 1;
                    dram_enqueue_port = 1;
                    dram_enqueue_cell_num = PACKED_CELL_NUM;
                    dram_enqueue_bucket += 1;
                    dram_enqueue_wbuffer += 1;
                    #10;
                    dram_enqueue = 0;
                    #50;
                end
                #40;
                repeat (2) begin
                    dram_enqueue = 1;
                    dram_enqueue_port = 1;
                    dram_enqueue_cell_num = PACKED_CELL_NUM;
                    dram_enqueue_bucket += 1;
                    dram_enqueue_wbuffer += 1;
                    #10;
                    dram_enqueue = 0;
                    #50;
                end
                repeat (4) begin
                    dram_enqueue = 1;
                    dram_enqueue_port = 3;
                    dram_enqueue_cell_num = PACKED_CELL_NUM;
                    dram_enqueue_bucket += 1;
                    dram_enqueue_wbuffer += 1;
                    #10;
                    dram_enqueue = 0;
                    #50;
                end
            end

            // egress credit
            begin
                #200;
                repeat (6) begin
                    increase_egress_buffer_credit[0] = 1;
                    #10;
                    increase_egress_buffer_credit[0] = 0;
                    increase_egress_buffer_credit[1] = 1;
                    #10;
                    increase_egress_buffer_credit[1] = 0;
                    increase_egress_buffer_credit[2] = 1;
                    #10;
                    increase_egress_buffer_credit[2] = 0;
                    increase_egress_buffer_credit[3] = 1;
                    #10;
                    increase_egress_buffer_credit[3] = 0;
                    increase_egress_buffer_credit[0] = 1;
                end
                repeat (3) begin
                    increase_egress_buffer_credit[0] = 1;
                    #10;
                    increase_egress_buffer_credit[0] = 0;
                    increase_egress_buffer_credit[2] = 1;
                    #10;
                    increase_egress_buffer_credit[2] = 0;
                    increase_egress_buffer_credit[0] = 1;
                end
                repeat (9) begin
                    increase_egress_buffer_credit[0] = 1;
                    #10;
                    increase_egress_buffer_credit[0] = 0;
                    increase_egress_buffer_credit[2] = 1;
                    #10;
                    increase_egress_buffer_credit[2] = 0;
                    increase_egress_buffer_credit[0] = 1;
                end
                increase_egress_buffer_credit[0] = 0;
            end
        join
    end

endmodule