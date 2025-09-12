`timescale 1ns / 1ps

module sram_to_dram_credit_scheduler_tb (

);

    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter PD_WIDTH = 40;
    parameter CELL_NUM_WIDTH = 5;
    parameter WBUFFER_ADDR_WIDTH = 8;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32;
    parameter DRAM_VOQ_FIFO_DEPTH = 65536;
    parameter DRAM_BUCKET_ADDR_WIDTH = 16;
    parameter PACKED_CELL_NUM = 12;

    // clock and reset
    reg clk;
    reg rst_n;
    // pd in
    reg [PD_WIDTH-1:0] pd_in [0:PORT_NUM-1];
    reg pd_valid_in [0:PORT_NUM-1];
    wire pd_rd_in [0:PORT_NUM-1];
    // pd out
    wire [PD_WIDTH-1:0] sram_to_dram_pd;
    wire sram_to_dram_pd_valid;
    reg sram_to_dram_pd_rd;
    // credit
    reg [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit;
    wire decrease_sram_to_dram_credit;
    wire [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_consumed;
    wire decrease_sram_read_to_dram_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_consumed;
    wire increase_dram_voq_balance [0:PORT_NUM-1];
    wire [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_received [0:PORT_NUM-1];
    reg [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets;
    wire alloc_dram_bucket;
    // queue state
    reg [1:0] sram_voq_state [0:PORT_NUM-1];
    // start signal
    wire running;

    sram_to_dram_credit_scheduler #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_WIDTH(PD_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd_in(pd_rd_in),
        // pd out
        .sram_to_dram_pd(sram_to_dram_pd),
        .sram_to_dram_pd_valid(sram_to_dram_pd_valid),
        .sram_to_dram_pd_rd(sram_to_dram_pd_rd),
        // credit
        .sram_to_dram_credit(sram_to_dram_credit),
        .sram_read_to_dram_credit(sram_read_to_dram_credit),
        .decrease_sram_to_dram_credit(decrease_sram_to_dram_credit),
        .sram_to_dram_credit_consumed(sram_to_dram_credit_consumed),
        .decrease_sram_read_to_dram_credit(decrease_sram_read_to_dram_credit),
        .sram_read_to_dram_credit_consumed(sram_read_to_dram_credit_consumed),
        .increase_dram_voq_balance(increase_dram_voq_balance),
        .dram_voq_balance_received(dram_voq_balance_received),
        .free_dram_buckets(free_dram_buckets),
        .alloc_dram_bucket(alloc_dram_bucket),
        // queue state
        .sram_voq_state(sram_voq_state),
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("sram_to_dram_credit_scheduler_tb.vcd");
        $dumpvars(0, sram_to_dram_credit_scheduler_tb);
    end

    localparam SRAM = 2'b00;
    localparam CONGEST = 2'b01;
    localparam DRAM = 2'b10;

    integer i;
    initial begin
        rst_n = 0;
        for (i = 0; i < PORT_NUM; i++) begin
           pd_valid_in[i] = 0;
           sram_voq_state[i] = SRAM; 
        end
        sram_to_dram_pd_rd = 1;
        sram_to_dram_credit = 16;
        sram_read_to_dram_credit = 16;
        free_dram_buckets = 6;

        #11;
        rst_n = 1;

        #10;
        fork
            // pd in
            begin
                pd_valid_in[0] = 1;
                pd_in[0] = 0;
                
                pd_valid_in[1] = 1;
                pd_in[1] = 100;

                pd_valid_in[2] = 1;
                pd_in[2] = 200;

                pd_valid_in[3] = 1;
                pd_in[3] = 300;

                #10;
                pd_valid_in[0] = 0;
                pd_valid_in[2] = 0;
                pd_valid_in[3] = 0;

                pd_valid_in[1] = 1; // 1
                pd_in[1] = 400;

                #10;
                pd_valid_in[1] = 1; // 2
                pd_in[1] = 500;

                pd_valid_in[3] = 1; // 1
                pd_in[3] = 800;

                pd_valid_in[0] = 1; // 1
                pd_in[0] = 1200;

                #10;
                pd_valid_in[0] = 0;

                pd_valid_in[1] = 1; // 3
                pd_in[1] = 600;

                pd_valid_in[2] = 1;
                pd_valid_in[2] = 1500;

                pd_valid_in[3] = 1;
                pd_in[3] = 900;

                #30;
                pd_valid_in[2] = 0;

                pd_valid_in[1] = 1; // 4
                pd_in[1] = 700;

                #30;
                pd_valid_in[1] = 0;

                #130;
                pd_valid_in[3] = 1;
                pd_in[3] = 1000;

                #30;
                pd_valid_in[3] = 1;
                pd_in[3] = 1100;

                #30;
                pd_valid_in[3] = 0;
            end

            // queue state
            begin
                #20;
                sram_voq_state[1] = CONGEST;
                sram_voq_state[3] = CONGEST;

                #120
                sram_voq_state[1] = DRAM;
            
            end

            // credit
            begin
                #60;
                sram_to_dram_credit -= 3; // 13
                sram_read_to_dram_credit -= 3; // 13
                #30;
                sram_to_dram_credit -= 3; // 10
                sram_read_to_dram_credit -= 3; // 10
                #30;
                sram_to_dram_credit -= 3; // 7
                sram_read_to_dram_credit -= 3; // 7
                #30;
                sram_to_dram_credit -= 3; // 4
                sram_read_to_dram_credit -= 3; // 4
                free_dram_buckets -= 1;
                #10;
                sram_read_to_dram_credit += 3; // 7
                #10;
                sram_read_to_dram_credit += 3; // 10
                #10;
                sram_read_to_dram_credit += 2; // 12
                #30;
                sram_to_dram_credit += 8; // 12
                #30;
                sram_read_to_dram_credit -= 3; // 9
                sram_to_dram_credit -= 3; // 9
                #30;
                sram_read_to_dram_credit -= 3; // 6
                sram_to_dram_credit -= 3; // 6
                #30;
                sram_read_to_dram_credit -= 3; // 3
                sram_to_dram_credit -= 3; // 3
                #30;
                sram_read_to_dram_credit -= 3; // 0
                sram_to_dram_credit -= 3; // 0
                free_dram_buckets -= 1;
                #100;
                sram_read_to_dram_credit += 16; // 16
                sram_to_dram_credit += 16; // 16
            end

            // pd rd
            begin
                #30;
                repeat (4) begin
                    sram_to_dram_pd_rd = 0;
                    #20;
                    sram_to_dram_pd_rd = 1;
                    #10;
                end

                #70;
                repeat (4) begin
                    sram_to_dram_pd_rd = 0;
                    #20;
                    sram_to_dram_pd_rd = 1;
                    #10;
                end

            end
        join
    end
    
endmodule