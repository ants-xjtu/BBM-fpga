`timescale 1ns / 1ps

module on_chip_buffer #(
    parameter DATA_WIDTH = 4096,
    parameter ADDR_WIDTH = 12,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // read port
    input rd_en,
    input [ADDR_WIDTH-1:0] r_addr,
    output [DATA_WIDTH-1:0] r_data,
    // write port
    input wr_en,
    input [ADDR_WIDTH-1:0] w_addr,
    input [DATA_WIDTH-1:0] w_data,
    // alloc port
    output [ADDR_WIDTH-1:0] next_free_addr,
    input alloc_en,
    // free port
    input [ADDR_WIDTH-1:0] return_addr,
    input free_en,
    output [ADDR_WIDTH-1:0] next_allocated_addr,
    input cell_read_first,
    // start signal
    output reg running,
    // debug
    output [ADDR_WIDTH-1:0] d_last_free_addr
    );

    localparam BRAM_ADDR_WIDTH = 12;
    localparam BRAM_DATA_WIDTH = 4096;

    // internal reg
    // need reset
    reg [BRAM_ADDR_WIDTH-1:0] b_last_free_addr; // tail of free list
    reg state;
    reg [BRAM_ADDR_WIDTH-1:0] b_rst_addr;
    reg [BRAM_ADDR_WIDTH-1:0] b_rst_data;

    wire [BRAM_ADDR_WIDTH-1:0] b_next_free_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_return_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_next_allocated_addr;

    wire [BRAM_ADDR_WIDTH-1:0] b_free_w_addr;
    wire [BRAM_ADDR_WIDTH-1:0] b_free_w_data;
    wire b_free_w_en;

    wire [BRAM_ADDR_WIDTH-1:0] b_r_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_r_data;
    wire [BRAM_ADDR_WIDTH-1:0] b_w_addr;
    wire [BRAM_DATA_WIDTH-1:0] b_w_data;
    
    localparam RST = 1'b0;
    localparam RUNNING = 1'b1;
    localparam MAX_ADDR = 1 << ADDR_WIDTH;
    
    assign b_r_addr = (cell_read_first) ? r_addr : b_next_allocated_addr;
    assign r_data = b_r_data;
    assign b_w_addr = w_addr;
    assign b_w_data = w_data;
    assign next_free_addr = b_next_free_addr;
    assign b_return_addr = (cell_read_first) ? return_addr : b_next_allocated_addr;
    assign next_allocated_addr = b_next_allocated_addr;
    
    assign b_free_w_addr = (running) ? b_last_free_addr : b_rst_addr;
    assign b_free_w_en = (running) ? free_en : 1'b1;
    assign b_free_w_data = (running) ? b_return_addr : b_rst_data;

    // debug
    assign d_last_free_addr = b_last_free_addr;

    global_cell_mem global_cell_mem_i (
        // read port A
        .addra(b_r_addr),
        .clka(clk),
        .douta(b_r_data),
        .ena(rd_en),
        .wea(1'b0),
        // write port B
        .addrb(b_w_addr),
        .clkb(clk),
        .dinb(b_w_data),
        .enb(wr_en),
        .web(wr_en)
    );

    global_addr_mem global_addr_mem_free_list_i (
        // read port A
        .addra(b_next_free_addr),
        .clka(clk),
        .douta(b_next_free_addr),
        .ena(alloc_en),
        .wea(1'b0),
        // write port B
        .addrb(b_free_w_addr),
        .clkb(clk),
        .dinb(b_free_w_data),
        .enb(b_free_w_en),
        .web(b_free_w_en)
    );

    global_addr_mem global_addr_mem_allocate_list_i (
        // read port A
        .addra(b_return_addr),
        .clka(clk),
        .douta(b_next_allocated_addr),
        .ena(free_en),
        .wea(1'b0),
        // write port B, mirror to free list
        .addrb(b_free_w_addr),
        .clkb(clk),
        .dinb(b_free_w_data),
        .enb(b_free_w_en),
        .web(b_free_w_en)
    );

    // state machine
    always @(posedge clk) begin
        if (~rst_n) begin
            b_last_free_addr <= #TCQ {ADDR_WIDTH{1'b1}};
            running <= #TCQ 1'b0;
            state <= #TCQ RST;
            b_rst_addr <= #TCQ 0;
            b_rst_data <= #TCQ 1;
        end
        else begin
            case (state)
                RST : begin
                    b_rst_addr <= #TCQ b_rst_addr + 1;
                    b_rst_data <= #TCQ b_rst_data + 1;
                    if (b_rst_addr == MAX_ADDR - 1) begin
                        state <= RUNNING;
                    end
                end 
                RUNNING: begin
                    running <= #TCQ 1'b1;
                    if (free_en) begin
                        b_last_free_addr <= #TCQ b_return_addr;
                    end
                end
            endcase
        end
    end

endmodule
