`timescale 1ns / 1ps

module port_tx_scheduler_tb (

);
    
    parameter PD_WIDTH = 32;
    parameter PORT_WIDTH = 3;
    parameter PORT_NUM = 4;
    parameter PD_CELL_NUM = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter PREFETCH_ADDR_WIDTH = 9;
    parameter string PORT_RATE = "200G";
    localparam PREFETCH_BUFFER_SIZE = 1 << PREFETCH_ADDR_WIDTH;

    // clock and reset
    reg clk;
    reg rst_n;
    // pd in
    reg [PD_WIDTH-1:0] pd_in [0:PORT_NUM-1];
    reg pd_valid_in [0:PORT_NUM-1];
    wire pd_rd_in [0:PORT_NUM-1];
    // cell in
    reg port_tx_in;
    reg [PREFETCH_ADDR_WIDTH-1:0] next_prefetch_addr;
    // cell read
    wire cell_tx_en;
    wire [PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr;
    // pd out
    wire pd_tx;
    wire cell_tx;
    wire [PORT_WIDTH-1:0] port_tx;
    // start signal
    wire running;

    reg [CELL_NUM_WIDTH-1:0] cell_num_in = 3;
    reg [PORT_WIDTH-1:0] port_in [0:PORT_NUM-1];
    reg [PREFETCH_ADDR_WIDTH-1:0] prefetch_addr_in [0:PORT_NUM-1];

    integer i;
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            pd_in[i] = {prefetch_addr_in[i], port_in[i], cell_num_in};
        end
    end

    // debug
    wire [PORT_WIDTH-1:0] d_port_tx_r1;
    wire [PORT_WIDTH-1:0] d_port_tx_r2;
    wire [PORT_WIDTH-1:0] d_port_tx_r3;
    wire [PORT_WIDTH-1:0] d_port_tx_r4;
    wire [PORT_WIDTH-1:0] d_tdm_turn;
    wire [CELL_NUM_WIDTH-1:0] d_cell_cnt [0:PORT_NUM-1];
    wire [CELL_NUM_WIDTH-1:0] d_cell_num [0:PORT_NUM-1];

    port_tx_scheduler #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE(PORT_RATE)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd_in(pd_rd_in),
        // cell in
        .port_tx_in(port_tx_in),
        .next_prefetch_addr(next_prefetch_addr),
        // cell read
        .cell_tx_en(cell_tx_en),
        .cell_read_prefetch_addr(cell_read_prefetch_addr),
        // pd out
        .pd_tx(pd_tx),
        .cell_tx(cell_tx),
        .port_tx(port_tx),
        // start signal
        .running(running),
        // debug
        .d_port_tx_r1(d_port_tx_r1),
        .d_port_tx_r2(d_port_tx_r2),
        .d_port_tx_r3(d_port_tx_r3),
        .d_port_tx_r4(d_port_tx_r4),
        .d_tdm_turn(d_tdm_turn),
        .d_cell_cnt(d_cell_cnt),
        .d_cell_num(d_cell_num)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("port_tx_scheduler_tb.vcd");
        $dumpvars(0, port_tx_scheduler_tb);
    end

    initial begin
        rst_n = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            pd_valid_in[i] = 0;
            port_in[i] = i;
            prefetch_addr_in[i] = 0;
        end
        port_tx_in = 0;

        #11;
        rst_n = 1;

        #10;
        fork
            begin
                prefetch_addr_in[0] = 0;
                pd_valid_in[0] = 1;
                #10;
                pd_valid_in[0] = 0;

                #20;
                prefetch_addr_in[1] = 1;
                pd_valid_in[1] = 1;
                #10;
                pd_valid_in[1] = 0;
                
                #20;
                prefetch_addr_in[2] = 2;
                pd_valid_in[2] = 1;
                #10;
                pd_valid_in[2] = 0;
                
                #20;
                prefetch_addr_in[3] = 3;
                pd_valid_in[3] = 1;
                #10;
                pd_valid_in[3] = 0;
            
                #70;
                prefetch_addr_in[0] = 12;
                pd_valid_in[0] = 1;
                #10;
                prefetch_addr_in[0] = 15;
                pd_valid_in[0] = 1;
                #140;
                prefetch_addr_in[0] = 18;
                pd_valid_in[0] = 1;
                #120;
                prefetch_addr_in[0] = 21;
                pd_valid_in[0] = 1;
                #160;
                prefetch_addr_in[0] = 24;
                pd_valid_in[0] = 1;
                #160;
                pd_valid_in[0] = 0;
            end

            // cell read
            begin
                next_prefetch_addr = 3;
                #110;
                port_tx_in = 1;
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 1;
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
                #60;
                repeat (4) begin
                    port_tx_in = 1;
                    next_prefetch_addr += 1; 
                    #10;
                end
                port_tx_in = 0;
                #40;
                repeat (4) begin
                    port_tx_in = 1;
                    next_prefetch_addr += 1; 
                    #10;
                end
                port_tx_in = 0;
                #40;
                port_tx_in = 1;
                next_prefetch_addr += 1; 
                #10;
                port_tx_in = 0;
                #10;
                port_tx_in = 1;
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 1;
                next_prefetch_addr += 1; 
                #10;
                port_tx_in = 0;

                #40;
                next_prefetch_addr = 21;
                repeat (5) begin
                    port_tx_in = 1;
                    next_prefetch_addr += 1;
                    #10;
                    port_tx_in = 0;
                    #70;
                end

                port_tx_in = 0;
                port_tx_in = 1; // 1
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
                #70;
                port_tx_in = 1; // 2
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
                #70;
                port_tx_in = 1; // 3
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
                #70;
                port_tx_in = 1; // 1
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
                #70;
                port_tx_in = 1; // 2
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
                #30;
                port_tx_in = 1; // 3
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
                #30;
                port_tx_in = 1; // 1
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
                #30;
                port_tx_in = 1; // 2
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
                #70;
                port_tx_in = 1; // 3
                next_prefetch_addr += 1;
                #10;
                port_tx_in = 0;
            end
        join
    end

endmodule