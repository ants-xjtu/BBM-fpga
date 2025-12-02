`timescale 1ns / 1ps

module sram_enqueue_tb #(

);

    parameter CELL_DATA_WIDTH = 4096;
    parameter SRAM_ADDR_WIDTH = 12;
    parameter CELL_NUM_WIDTH = 5;
    parameter PORT_WIDTH = 4;
    parameter PORT_NUM = 4;

    // clock and reset
    reg clk;
    reg rst_n;
    // pkt in
    reg [PORT_WIDTH-1:0] port_in;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in;
    reg pkt_valid;
    wire next_pkt;
    // sram enqueue
    wire pkt_drop;
    wire sram_enqueue;
    wire [PORT_WIDTH-1:0] sram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;
    // cell in
    reg [CELL_DATA_WIDTH-1:0] cell_in;
    reg cell_valid_in;
    wire cell_rd;
    // cell out
    wire [CELL_DATA_WIDTH-1:0] cell_write_to_sram;
    wire sram_write_en;
    reg [SRAM_ADDR_WIDTH-1:0] sram_write_addr;
    // congestion manager
    reg [SRAM_ADDR_WIDTH:0] free_sram_cells;
    reg [SRAM_ADDR_WIDTH:0] sram_voq_len [0:PORT_NUM-1];
    // start signal

    sram_enqueue #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pkt in
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        // sram enqueue
        .pkt_drop(pkt_drop),
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // cell in
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        // cell out
        .cell_write_to_sram(cell_write_to_sram),
        .sram_write_en(sram_write_en),
        .sram_write_addr(sram_write_addr),
        // congestion manager
        .free_sram_cells(free_sram_cells),
        .sram_voq_len(sram_voq_len),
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
        $dumpfile("sram_enqueue_tb.vcd");
        $dumpvars(0, sram_enqueue_tb);
    end

    integer i = 0;
    initial begin
        rst_n = 0;
        cell_in = {CELL_DATA_WIDTH/2{2'b01}};
        pkt_valid = 0;
        cell_valid_in = 0;
        free_sram_cells = 12;
        for (i = 0; i < PORT_NUM; i++) begin
            sram_voq_len[i] = 0;
        end
        sram_write_addr = 0;

        #11
        rst_n = 1;

        #10
        fork
            // pkt in
            begin
                pkt_valid = 1;
                cell_valid_in = 1;
                port_in = 0;
                cell_num_in = 3;
                #10;
                port_in = 1;
                #30;
                port_in = 2;
                #30;
                port_in = 3;
                #30;
                port_in = 0;
                #30
                port_in = 1;
                #30
                port_in = 2;
                #30
                port_in = 3;
                #30
                pkt_valid = 0;
                cell_valid_in = 0;
            end

            // sram write
            begin
                #20;
                sram_write_addr += 1; // 1
                free_sram_cells -= 1; // 11
                #10
                sram_write_addr += 1; // 2
                free_sram_cells -= 1; // 10
                #10
                sram_write_addr += 1; // 3
                free_sram_cells -= 1; // 9
                #10
                sram_write_addr += 1; // 4
                free_sram_cells -= 1; // 8
                #10
                sram_write_addr += 1; // 5
                free_sram_cells -= 1; // 7
                #10
                sram_write_addr += 1; // 6
                free_sram_cells -= 1; // 6
                #10
                sram_write_addr += 1; // 7
                free_sram_cells -= 1; // 5
                #10
                sram_write_addr += 1; // 8
                free_sram_cells -= 1; // 4
                #10
                sram_write_addr += 1; // 9
                free_sram_cells -= 1; // 3
                #10
                sram_write_addr += 1; // 10
                free_sram_cells -= 1; // 2
                #10
                sram_write_addr += 1; // 11
                free_sram_cells -= 1; // 1
                #10
                sram_write_addr += 1; // 12
                free_sram_cells -= 1; // 0
                #10
                free_sram_cells += 1; // 1
                #10
                free_sram_cells += 1; // 2
                #10
                free_sram_cells += 1; // 3
                #10
                sram_write_addr += 1; // 12
                free_sram_cells -= 1; // 2
                #10
                sram_write_addr += 1; // 13
                free_sram_cells -= 1; // 1
                #10
                sram_write_addr += 1; // 14
                free_sram_cells -= 1; // 0
            end
        join
    end

endmodule