`timescale 1ns / 1ps

module sram_dequeue_scheduler #(
    parameter PORT_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    parameter PACKED_CELL_NUM = 30,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // sram to tx dequeue
    input sram_read_to_tx_in,
    input [PORT_WIDTH-1:0] sram_dequeue_tx_port,
    input [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer,
    input [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer,
    input [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id,
    input sram_read_to_tx_first,
    input sram_dequeue_tx,
    output reg sram_read_to_tx_rd,
    // sram to dram dequeue
    input sram_read_to_dram_in,
    input [PORT_WIDTH-1:0] sram_dequeue_dram_port,
    input [CELL_NUM_WIDTH-1:0] sram_dequeue_dram_cell_num,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer,
    input sram_read_to_dram_first,
    input sram_dequeue_dram,
    output reg sram_read_to_dram_rd,
    // sram read req out
    output reg sram_dequeue,
    output reg [PORT_WIDTH-1:0] sram_dequeue_port_out,
    output reg [CELL_NUM_WIDTH-1:0] sram_dequeue_cell_num_out,
    output reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_prefetch_buffer_out,
    output reg [CELL_ID_WIDTH-1:0] sram_dequeue_cell_id_out,
    output reg sram_read_to_dram_out,
    output reg sram_read_to_tx_out,
    output reg [SRAM_ADDR_WIDTH-1:0] sram_read_addr,
    output reg sram_read_first,
    input sram_read_rd,
    // start signal
    output reg running
);

    // sram read to tx
    // need reset
    reg sram_read_to_tx_reg;
    reg sram_read_to_tx_first_reg;
    reg sram_dequeue_tx_reg;
    // do not need reset
    reg [PORT_WIDTH-1:0] sram_dequeue_tx_port_reg = 0;
    reg [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num_reg = 0;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer_reg = 0;
    reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer_reg = 0;
    reg [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id_reg = 0;

    // sram read to dram
    // need reset
    reg sram_read_to_dram_reg;
    reg sram_read_to_dram_first_reg;
    reg sram_dequeue_dram_reg;
    // do not need reset
    reg [PORT_WIDTH-1:0] sram_dequeue_dram_port_reg = 0;
    reg [CELL_NUM_WIDTH-1:0] sram_dequeue_dram_cell_num_reg = 0;
    reg [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer_reg = 0;

    // internal control reg
    // need reset
    reg last_pkt_tx_done;
    reg [CELL_NUM_WIDTH-1:0] cell_cnt;
    reg [CELL_NUM_WIDTH-1:0] packed_cell_cnt;    
    reg last_gnt;

    reg next_gnt;
    always @(*) begin
        if (sram_read_to_tx_reg) begin
            sram_read_to_tx_rd = sram_read_rd && (next_gnt == 0);
        end
        else begin
            sram_read_to_tx_rd = sram_read_rd;
        end

        if (sram_read_to_dram_reg) begin
            sram_read_to_dram_rd = sram_read_rd && (next_gnt == 1);
        end
        else begin
            sram_read_to_dram_rd = sram_read_rd;
        end
    end

    always @(*) begin
        next_gnt = 0;
        sram_read_to_tx_out = 0;
        sram_read_to_dram_out = 0;
        sram_dequeue_cell_num_out = 0;
        sram_dequeue_port_out = 0;
        sram_dequeue_prefetch_buffer_out = 0;
        sram_dequeue_cell_id_out = 0;
        sram_read_addr = 0;
        sram_read_first = 0;
        sram_dequeue = 0;

        if (last_pkt_tx_done) begin
            if (sram_read_to_tx_reg) begin
                sram_read_to_tx_out = 1;
                sram_read_to_dram_out = 0;
                sram_dequeue_cell_num_out = sram_dequeue_tx_cell_num_reg;
                sram_dequeue_port_out = sram_dequeue_tx_port_reg;
                sram_read_addr = sram_dequeue_tx_start_buffer_reg;
                sram_read_first = sram_read_to_tx_first_reg;
                sram_dequeue = sram_dequeue_tx_reg;
                sram_dequeue_prefetch_buffer_out = sram_dequeue_tx_prefetch_buffer_reg;
                sram_dequeue_cell_id_out = sram_dequeue_tx_cell_id_reg;
                next_gnt = 0;
            end
            else if (sram_read_to_dram_reg) begin
                sram_read_to_tx_out = 0;
                sram_read_to_dram_out = 1;
                sram_dequeue_cell_num_out = sram_dequeue_dram_cell_num_reg;
                sram_dequeue_port_out = sram_dequeue_dram_port_reg;
                sram_read_addr = sram_dequeue_dram_start_buffer_reg;
                sram_read_first = sram_read_to_dram_first_reg;
                sram_dequeue = sram_dequeue_dram_reg;
                next_gnt = 1;
            end
        end
        else begin
            if (last_gnt == 0) begin
                if (sram_read_to_tx_reg) begin
                    sram_read_to_tx_out = 1;
                    sram_read_to_dram_out = 0;
                    sram_dequeue_cell_num_out = sram_dequeue_tx_cell_num_reg;
                    sram_dequeue_port_out = sram_dequeue_tx_port_reg;
                    sram_read_addr = sram_dequeue_tx_start_buffer_reg;
                    sram_read_first = sram_read_to_tx_first_reg;
                    sram_dequeue = sram_dequeue_tx_reg;
                    sram_dequeue_prefetch_buffer_out = sram_dequeue_tx_prefetch_buffer_reg;
                    sram_dequeue_cell_id_out = sram_dequeue_tx_cell_id_reg;
                    next_gnt = 0;
                end
            end
            else begin
                if (sram_read_to_dram_reg) begin
                    sram_read_to_tx_out = 0;
                    sram_read_to_dram_out = 1;
                    sram_dequeue_cell_num_out = sram_dequeue_dram_cell_num_reg;
                    sram_dequeue_port_out = sram_dequeue_dram_port_reg;
                    sram_read_addr = sram_dequeue_dram_start_buffer_reg;
                    sram_read_first = sram_read_to_dram_first_reg;
                    sram_dequeue = sram_dequeue_dram_reg;
                    next_gnt = 1;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            last_pkt_tx_done <= #TCQ 1;
            sram_read_to_tx_reg <= #TCQ 0;
            sram_read_to_dram_reg <= #TCQ 0;
            sram_dequeue_dram_reg <= #TCQ 0;
            sram_dequeue_tx_reg <= #TCQ 0;
            sram_read_to_dram_first_reg <= #TCQ 0;
            sram_read_to_tx_first_reg <= #TCQ 0;
            cell_cnt <= #TCQ 0;
            packed_cell_cnt <= #TCQ 0;
            last_gnt <= #TCQ 1;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            if (sram_read_to_tx_out && sram_read_rd) begin
                last_gnt <= #TCQ next_gnt;
                cell_cnt <= #TCQ cell_cnt + 1;
                if (cell_cnt == 2) begin
                    cell_cnt <= #TCQ 0;
                    last_pkt_tx_done <= #TCQ 1;
                end
                else begin
                    last_pkt_tx_done <= #TCQ 0;
                end
            end

            if (sram_read_to_dram_out && sram_read_rd) begin
                last_gnt <= #TCQ next_gnt;
                cell_cnt <= #TCQ cell_cnt + 1;
                if (cell_cnt == 2) begin
                    cell_cnt <= #TCQ 0;
                end

                packed_cell_cnt <= #TCQ packed_cell_cnt + 1;
                if (packed_cell_cnt == PACKED_CELL_NUM - 1) begin
                    packed_cell_cnt <= #TCQ 0;
                    last_pkt_tx_done <= #TCQ 1;
                end
                else begin
                    last_pkt_tx_done <= #TCQ 0;
                end
            end

            if (sram_read_to_tx_rd) begin
                if (sram_read_to_tx_in) begin
                    sram_read_to_tx_reg <= #TCQ sram_read_to_tx_in;
                    sram_dequeue_tx_port_reg <= #TCQ sram_dequeue_tx_port;
                    sram_dequeue_tx_cell_num_reg <= #TCQ sram_dequeue_tx_cell_num;
                    sram_dequeue_tx_start_buffer_reg <= #TCQ sram_dequeue_tx_start_buffer;
                    sram_dequeue_tx_prefetch_buffer_reg <= #TCQ sram_dequeue_tx_prefetch_buffer;
                    sram_dequeue_tx_cell_id_reg <= #TCQ sram_dequeue_tx_cell_id;
                    sram_read_to_tx_first_reg <= #TCQ sram_read_to_tx_first;
                    sram_dequeue_tx_reg <= #TCQ sram_dequeue_tx;
                end
                else begin
                    sram_read_to_tx_reg <= #TCQ 0;
                end
            end

            if (sram_read_to_dram_rd) begin
                if (sram_read_to_dram_in) begin
                    sram_read_to_dram_reg <= #TCQ sram_read_to_dram_in;
                    sram_dequeue_dram_port_reg <= #TCQ sram_dequeue_dram_port;
                    sram_dequeue_dram_cell_num_reg <= #TCQ sram_dequeue_dram_cell_num;
                    sram_dequeue_dram_start_buffer_reg <= #TCQ sram_dequeue_dram_start_buffer;
                    sram_read_to_dram_first_reg <= #TCQ sram_read_to_dram_first;
                    sram_dequeue_dram_reg <= #TCQ sram_dequeue_dram;
                end
                else begin
                    sram_read_to_dram_reg <= #TCQ 0;
                end
            end
        end
    end

endmodule