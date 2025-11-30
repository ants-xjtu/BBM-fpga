`timescale 1ns / 1ps

module sram_dequeue_scheduler #(
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter CELL_ID_WIDTH = 64,
    parameter PACKED_CELL_NUM = 30,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter READ_DATA_FIFO_DEPTH = 64,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // sram to tx dequeue
    input sram_read_to_tx_in,
    input [PORT_WIDTH-1:0] sram_dequeue_tx_port,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer,
    input [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer,
    input [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id,
    input sram_read_to_tx_first,
    input sram_dequeue_tx,
    output reg sram_read_to_tx_rd,
    // sram to dram dequeue
    input sram_read_to_dram_in,
    input [PORT_WIDTH-1:0] sram_dequeue_dram_port,
    input [SRAM_ADDR_WIDTH-1:0] sram_dequeue_dram_start_buffer,
    input sram_read_to_dram_first,
    input sram_dequeue_dram,
    output reg sram_read_to_dram_rd,
    // sram read req out
    output reg sram_dequeue,
    output reg [PORT_WIDTH-1:0] sram_dequeue_port_out,
    output reg [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_prefetch_buffer_out,
    output reg [CELL_ID_WIDTH-1:0] sram_dequeue_cell_id_out,
    output reg sram_read_to_dram_out,
    output reg sram_read_to_tx_out,
    output reg [SRAM_ADDR_WIDTH-1:0] sram_read_addr,
    output reg sram_read_first,
    input sram_read_rd,
    // credit
    input increase_wbuffer_credit,
    input increase_cell_tx_fifo_credit,
    // start signal
    output reg running
);

    localparam PD_CELL_NUM = 3;
    localparam WBUFFER_SIZE = 1 << WBUFFER_ADDR_WIDTH;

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

    // credit
    reg [WBUFFER_ADDR_WIDTH-1:0] wbuffer_balance;
    reg [$clog2(READ_DATA_FIFO_DEPTH)-1:0] cell_tx_fifo_balance;

    // decrease credit
    wire decrease_wbuffer_credit;
    wire decrease_cell_tx_fifo_credit;

    // whether request can be scheduled
    wire sram_read_to_tx_credit_grant;
    wire sram_read_to_dram_credit_grant;

    reg next_gnt;
    always @(*) begin
        if (sram_read_to_tx_reg) begin
            sram_read_to_tx_rd = sram_read_rd && (next_gnt == 0) && sram_read_to_tx_credit_grant;
        end
        else begin
            sram_read_to_tx_rd = sram_read_rd && sram_read_to_tx_credit_grant;
        end

        if (sram_read_to_dram_reg) begin
            sram_read_to_dram_rd = sram_read_rd && (next_gnt == 1) && sram_read_to_dram_credit_grant;
        end
        else begin
            sram_read_to_dram_rd = sram_read_rd && sram_read_to_dram_credit_grant;
        end
    end

    assign sram_read_to_tx_credit_grant = wbuffer_balance > packed_cell_cnt;
    assign sram_read_to_dram_credit_grant = cell_tx_fifo_balance > cell_cnt;

    assign decrease_wbuffer_credit = sram_read_to_dram_rd && sram_read_to_dram_credit_grant && sram_read_to_dram_in;
    assign decrease_cell_tx_fifo_credit = sram_read_to_tx_rd && sram_read_to_tx_credit_grant && sram_read_to_tx_in;

    always @(posedge clk) begin
        if (~rst_n) begin
            wbuffer_balance <= #TCQ WBUFFER_SIZE;
            cell_tx_fifo_balance <= #TCQ READ_DATA_FIFO_DEPTH;
        end
        else begin
            if (increase_wbuffer_credit && ~decrease_wbuffer_credit) begin
                wbuffer_balance <= #TCQ wbuffer_balance + 1;
            end
            else if (decrease_wbuffer_credit && ~increase_wbuffer_credit) begin
                wbuffer_balance <= #TCQ wbuffer_balance - 1;
            end

            if (increase_cell_tx_fifo_credit && ~decrease_cell_tx_fifo_credit) begin
                cell_tx_fifo_balance <= #TCQ cell_tx_fifo_balance + 1;
            end
            else if (decrease_cell_tx_fifo_credit && ~increase_cell_tx_fifo_credit) begin
                cell_tx_fifo_balance <= #TCQ cell_tx_fifo_balance - 1;
            end
        end
    end

    always @(*) begin
        next_gnt = 0;
        sram_read_to_tx_out = 0;
        sram_read_to_dram_out = 0;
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
            cell_cnt <= #TCQ PD_CELL_NUM - 1;
            packed_cell_cnt <= #TCQ PACKED_CELL_NUM - 1;
            last_gnt <= #TCQ 1;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            last_gnt <= #TCQ next_gnt;
            if (sram_read_to_tx_out && sram_read_rd) begin
                cell_cnt <= #TCQ cell_cnt - 1;
                if (cell_cnt == 0) begin
                    cell_cnt <= #TCQ PD_CELL_NUM - 1;
                    last_pkt_tx_done <= #TCQ 1;
                end
                else begin
                    last_pkt_tx_done <= #TCQ 0;
                end
            end

            if (sram_read_to_dram_out && sram_read_rd) begin
                last_gnt <= #TCQ next_gnt;
                packed_cell_cnt <= #TCQ packed_cell_cnt - 1;
                if (packed_cell_cnt == 0) begin
                    packed_cell_cnt <= #TCQ PACKED_CELL_NUM - 1;
                    last_pkt_tx_done <= #TCQ 1;
                end
                else begin
                    last_pkt_tx_done <= #TCQ 0;
                end
            end

            if (sram_read_to_tx_rd) begin
                if (sram_read_to_tx_in && sram_read_to_tx_credit_grant) begin
                    sram_read_to_tx_reg <= #TCQ sram_read_to_tx_in;
                    sram_dequeue_tx_port_reg <= #TCQ sram_dequeue_tx_port;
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
                if (sram_read_to_dram_in && sram_read_to_dram_credit_grant) begin
                    sram_read_to_dram_reg <= #TCQ sram_read_to_dram_in;
                    sram_dequeue_dram_port_reg <= #TCQ sram_dequeue_dram_port;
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