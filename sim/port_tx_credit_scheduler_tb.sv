`timescale 1ns / 1ps

module port_tx_credit_scheduler_tb (

);

    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter PD_WIDTH = 40;
    parameter WBUFFER_ADDR_WIDTH = 8;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256;
    parameter PREFETCH_ADDR_WIDTH = 10;
    parameter DRAM_VOQ_FIFO_DEPTH = 65536;
    parameter PACKED_CELL_NUM = 12;

    // clock and reset
    reg clk;
    reg rst_n;
    // pd in
    reg [PD_WIDTH-1:0] sram_voq_pd_in [0:PORT_NUM-1];
    reg sram_voq_pd_valid_in [0:PORT_NUM-1];
    wire sram_voq_pd_rd_in [0:PORT_NUM-1];
    reg [PD_WIDTH-1:0] dram_voq_pd_in [0:PORT_NUM-1];
    reg dram_voq_pd_valid_in [0:PORT_NUM-1];
    wire dram_voq_pd_rd_in [0:PORT_NUM-1];
    // pd out
    wire [PD_WIDTH-1:0] port_tx_pd;
    wire port_tx_pd_valid;
    reg port_tx_pd_rd;
    // credit
    reg [PREFETCH_ADDR_WIDTH:0] port_tx_credit [0:PORT_NUM-1];
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit;
    reg [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit;
    wire decrease_port_tx_credit [0:PORT_NUM-1];
    wire [PREFETCH_ADDR_WIDTH:0] port_tx_credit_consumed [0:PORT_NUM-1]; 
    wire decrease_sram_read_to_tx_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_consumed;
    wire decrease_dram_read_to_tx_credit;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_consumed;
    wire decrease_dram_voq_balance [0:PORT_NUM-1];
    wire [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_consumed [0:PORT_NUM-1];
    // queue state
    reg [1:0] sram_voq_state [0:PORT_NUM-1];
    // start signal
    wire running;
    // debug
    wire [1:0] d_voq;

    port_tx_credit_scheduler #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_WIDTH(PD_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .sram_voq_pd_in(sram_voq_pd_in),
        .sram_voq_pd_valid_in(sram_voq_pd_valid_in),
        .sram_voq_pd_rd_in(sram_voq_pd_rd_in),
        .dram_voq_pd_in(dram_voq_pd_in),
        .dram_voq_pd_valid_in(dram_voq_pd_valid_in),
        .dram_voq_pd_rd_in(dram_voq_pd_rd_in),
        // pd out
        .port_tx_pd(port_tx_pd),
        .port_tx_pd_valid(port_tx_pd_valid),
        .port_tx_pd_rd(port_tx_pd_rd),
        // credit
        .port_tx_credit(port_tx_credit),
        .sram_read_to_tx_credit(sram_read_to_tx_credit),
        .dram_read_to_tx_credit(dram_read_to_tx_credit),
        .decrease_port_tx_credit(decrease_port_tx_credit),
        .port_tx_credit_consumed(port_tx_credit_consumed),
        .decrease_sram_read_to_tx_credit(decrease_sram_read_to_tx_credit),
        .sram_read_to_tx_credit_consumed(sram_read_to_tx_credit_consumed),
        .decrease_dram_read_to_tx_credit(decrease_dram_read_to_tx_credit),
        .dram_read_to_tx_credit_consumed(dram_read_to_tx_credit_consumed),
        .decrease_dram_voq_balance(decrease_dram_voq_balance),
        .dram_voq_balance_consumed(dram_voq_balance_consumed),
        // queue state
        .sram_voq_state(sram_voq_state),
        // start signal
        .running(running),
        // debug
        .d_voq(d_voq)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("port_tx_credit_scheduler_tb.vcd");
        $dumpvars(0, port_tx_credit_scheduler_tb);
    end

    localparam SRAM = 2'b00;
    localparam CONGEST = 2'b01;
    localparam DRAM = 2'b10;

    integer i;
    initial begin
        rst_n = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            sram_voq_pd_valid_in[i] = 0;
            sram_voq_state[i] = SRAM;
            dram_voq_pd_valid_in[i] = 0;
            port_tx_credit[i] = 16;
            sram_voq_pd_in[i] = 0;
            dram_voq_pd_in[i] = 0;
        end
        port_tx_pd_rd = 1;
        sram_read_to_tx_credit = 16;
        dram_read_to_tx_credit = 16;

        #11;
        rst_n = 1;
        
        #10;
        fork
            // pd in
            begin
                sram_voq_pd_valid_in[0] = 1;
                sram_voq_pd_in[0] = 100;
                
                sram_voq_pd_valid_in[1] = 1;
                sram_voq_pd_in[1] = 200;

                sram_voq_pd_valid_in[2] = 1;
                sram_voq_pd_in[2] = 300;

                sram_voq_pd_valid_in[3] = 1;
                sram_voq_pd_in[3] = 400;

                #10;
                sram_voq_pd_valid_in[0] = 1;
                sram_voq_pd_in[0] = 500;

                sram_voq_pd_valid_in[1] = 1;
                sram_voq_pd_in[1] = 600;

                sram_voq_pd_valid_in[2] = 1;
                sram_voq_pd_in[2] = 700;

                sram_voq_pd_valid_in[3] = 1;
                sram_voq_pd_in[3] = 800;

                dram_voq_pd_valid_in[3] = 1;
                dram_voq_pd_in[3] = 1200;

                #30;
                sram_voq_pd_valid_in[0] = 1;
                sram_voq_pd_in[0] = 900;

                dram_voq_pd_valid_in[3] = 0;
                dram_voq_pd_in[3] = 0;

                #30;
                sram_voq_pd_valid_in[1] = 1;
                sram_voq_pd_in[1] = 1000;

                #30;
                sram_voq_pd_valid_in[1] = 1;
                sram_voq_pd_in[1] = 1100;

                sram_voq_pd_valid_in[2] = 0;
                sram_voq_pd_in[2] = 0;

                #30;
                sram_voq_pd_valid_in[1] = 1;
                sram_voq_pd_in[1] = 1300;

                sram_voq_pd_valid_in[3] = 0;
                sram_voq_pd_in[3] = 0;

                #30;
                sram_voq_pd_valid_in[0] = 1;
                sram_voq_pd_in[0] = 1500;

                sram_voq_pd_valid_in[1] = 0;

                #180;
                sram_voq_pd_valid_in[0] = 0;

            end

            // pd rd
            begin
                #10;
                repeat (4) begin
                    port_tx_pd_rd = 0;
                    #20;
                    port_tx_pd_rd = 1;
                    #10;
                end
                
                repeat (2) begin
                    port_tx_pd_rd = 0;
                    #20;
                    port_tx_pd_rd = 1;
                    #10;
                end

                repeat (1) begin
                    port_tx_pd_rd = 0;
                    #110;
                    port_tx_pd_rd = 1;
                    #10;
                end

                #30;
                repeat (1) begin
                    port_tx_pd_rd = 0;
                    #20;
                    port_tx_pd_rd = 1;
                    #10;
                end
            end

            // credit
            begin
                #40;
                port_tx_credit[0] -= 3; // 13
                sram_read_to_tx_credit -= 3; // 13
                #30;
                port_tx_credit[1] -= 3; // 13
                sram_read_to_tx_credit -= 3; // 10
                #30;
                port_tx_credit[2] -= 3; // 13
                sram_read_to_tx_credit -= 3; // 7
                #30;
                port_tx_credit[3] -= 3; // 13
                sram_read_to_tx_credit -= 3; // 4
                #30;
                port_tx_credit[0] -= 3; // 10
                #30;
                port_tx_credit[2] -= 3; // 10
                sram_read_to_tx_credit -= 3; // 1
                #120;
                port_tx_credit[0] -= 12; // 1
                dram_read_to_tx_credit -= 3;  // 13
                #30;
                sram_read_to_tx_credit += 3; // 4
                #30;
                sram_read_to_tx_credit += 3; // 7
                #30;
                sram_read_to_tx_credit += 3; // 10
            end

            // queue state
            begin
                #70;
                sram_voq_state[1] = CONGEST;
                #60;
                sram_voq_state[3] = DRAM;
            end
        join
    end

endmodule