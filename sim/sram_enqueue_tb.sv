`timescale 1ns / 1ps

module sram_enqueue_tb #(

);

    parameter CELL_DATA_WIDTH = 8;
    parameter SRAM_ADDR_WIDTH = 4;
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
    reg admission_grant_map [0:PORT_NUM-1];
    // start signal
    wire running;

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
        .admission_grant_map(admission_grant_map),
        // start signal
        .running(running)
    );
    
    reg sram_read_en;
    reg sram_dequeue;
    reg [PORT_WIDTH-1:0] sram_dequeue_port;
    reg sram_dequeue_to_dram;

    wire [SRAM_ADDR_WIDTH-1:0] sram_voq_len [0:PORT_NUM-1];
    wire [SRAM_ADDR_WIDTH:0] free_sram_cells;

    congestion_manager #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH)
    ) congestion_manager_i (
        .clk(clk),
        .rst_n(rst_n),
        // sram enqueue
        .sram_enqueue(sram_dequeue),
        .sram_write_en(sram_write_en),
        .sram_enqueue_port(sram_enqueue_port),
        // sram dequeue
        .sram_dequeue(sram_dequeue),
        .sram_read_en(sram_read_en),
        .sram_dequeue_port(sram_dequeue_port),
        .sram_dequeue_to_dram(sram_dequeue_to_dram),
        // congestion control
        .sram_voq_len(sram_voq_len),
        .free_sram_cells(free_sram_cells),
        // admission control
        .admission_request(pkt_valid && next_pkt),
        .admission_cell_num(cell_num_in),
        .admission_port(port_in),
        .admission_grant_map(admission_grant_map)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    // memory sim
    always @(posedge clk) begin
        if (~rst_n) begin
            sram_write_addr <= 0;
        end
        else begin
            if (sram_write_en) begin
                sram_write_addr <= sram_write_addr + 1;
            end
        end
    end
 
    always @(posedge clk) begin
        if (~rst_n) begin
            cell_in <= {CELL_DATA_WIDTH/2{2'b01}};
        end
        else begin
            if (cell_valid_in && cell_rd) begin
                cell_in <= cell_in + 1;
            end
        end
    end
    
    initial begin
        $dumpfile("sram_enqueue_tb.vcd");
        $dumpvars(0, sram_enqueue_tb);
    end

    integer i = 0;
    initial begin
        rst_n = 0;
        pkt_valid = 0;
        cell_valid_in = 0;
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
                #30
                port_in = 1;
            end

            // sram read
            begin
                #80;
                sram_read_en = 1;
                sram_dequeue_port = 0;
                sram_dequeue_to_dram = 0;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 3;
                sram_dequeue_to_dram = 0;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 2;
                sram_dequeue_to_dram = 0;
                #30;
                sram_read_en = 1;
                sram_dequeue_port = 1;
                sram_dequeue_to_dram = 1;
                #30;

                repeat (5) begin
                    sram_read_en = 1;
                    sram_dequeue_port = 1;
                    sram_dequeue_to_dram = 1;
                    #30;
                    sram_read_en = 0;
                    #30;
                end

                #150;
                sram_read_en = 1;
                sram_dequeue_to_dram = 0;
                sram_dequeue_port = 1;
                #30;
                sram_read_en = 0;
            end

            // sram dequeue
            begin
                #100;
                repeat (4) begin
                    sram_dequeue = 1;
                    #10;
                    sram_dequeue = 0;
                    #20;
                end
                repeat (5) begin
                    sram_dequeue = 1;
                    #10;
                    sram_dequeue = 0;
                    #50;
                end

                #150
                sram_dequeue = 1;
                #10;
                sram_dequeue = 0;
            end
        join
    end

endmodule