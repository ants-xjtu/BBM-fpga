`timescale 1ns / 1ps

module sram_to_dram_dequeue #(
    parameter PD_WIDTH = 32,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // pd in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output reg pd_in_rd,
    // sram dequeue
    output reg sram_read_to_dram,
    input sram_read_to_dram_rd,
    output [PORT_WIDTH-1:0] sram_dequeue_dram_port,
    output [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer,
    output reg sram_read_to_dram_first,
    output reg sram_dequeue_dram,
    // start signal
    output reg running // need reset
);

    localparam IDLE = 2'b00;
    localparam PD_FIRST = 2'b01;
    localparam PD_LAST = 2'b10;
    localparam PD_MID = 2'b11;

    localparam SRAM_PD_END = CELL_NUM_WIDTH + PORT_WIDTH + 1 + SRAM_ADDR_WIDTH;

    // internal reg
    // need reset
    reg [1:0] state;
    reg [CELL_NUM_WIDTH-1:0] cell_cnt;
    // do not need reset
    reg [PD_WIDTH-1:0] pd_reg = 0; // registered PD
    
    wire [CELL_NUM_WIDTH-1:0] cell_num;
    wire [PORT_WIDTH-1:0] port;
    wire location;
    wire [SRAM_ADDR_WIDTH-1:0] sram_start_addr;

    assign {sram_start_addr, location, port, cell_num} = pd_reg[SRAM_PD_END-1:0];

    // output logic
    assign sram_dequeue_dram_start_buffer = sram_start_addr;
    assign sram_dequeue_dram_port = port;

    always @(*) begin
        case (state)
            IDLE : begin
                sram_read_to_dram = 0;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram = 0;
                pd_in_rd = 1;
            end
            PD_FIRST: begin
                sram_read_to_dram = 1;
                sram_read_to_dram_first = 1;
                sram_dequeue_dram = 0;
                pd_in_rd = 0;
            end
            PD_MID: begin
                sram_read_to_dram = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram = 0;
                pd_in_rd = 0;
            end
            PD_LAST: begin
                sram_read_to_dram = 1;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram = 1;
                pd_in_rd = sram_read_to_dram_rd;
            end
            default: begin
                sram_read_to_dram = 0;
                sram_read_to_dram_first = 0;
                sram_dequeue_dram = 0;
                pd_in_rd = 0;
            end
        endcase
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
            running <= #TCQ 0;
            cell_cnt <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            case (state)
                IDLE: begin
                    if (pd_valid_in) begin
                        state <= #TCQ PD_FIRST;
                        pd_reg <= #TCQ pd_in;
                        cell_cnt <= #TCQ 1;
                    end
                end
                PD_FIRST: begin
                    if (sram_read_to_dram && sram_read_to_dram_rd) begin
                        cell_cnt <= #TCQ cell_cnt + 1;
                        state <= #TCQ PD_MID;
                    end
                end
                PD_MID: begin
                    if (sram_read_to_dram && sram_read_to_dram_rd) begin
                        cell_cnt <= #TCQ cell_cnt + 1;
                        if (cell_cnt == cell_num - 1) begin
                            state <= #TCQ PD_LAST;
                        end
                    end
                end
                PD_LAST: begin
                    if (sram_read_to_dram_rd) begin
                        if (pd_valid_in) begin
                            state <= #TCQ PD_FIRST;
                            pd_reg <= #TCQ pd_in;
                            cell_cnt <= #TCQ 1;
                        end
                        else begin
                            state <= #TCQ IDLE;
                            cell_cnt <= #TCQ 0;
                        end
                    end
                end
            endcase
        end
    end

endmodule
