`timescale 1ns / 1ps

module sram_to_dram_credit_scheduler #(
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter PD_WIDTH = 40,
    parameter CELL_NUM_WIDTH = 5,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32,
    parameter SRAM_VOQ_FIFO_DEPTH = 2048,
    parameter DRAM_VOQ_FIFO_DEPTH = 65536,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter PACKED_CELL_NUM = 30,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // pd in
    input [PD_WIDTH-1:0] pd_in [0:PORT_NUM-1],
    input pd_valid_in [0:PORT_NUM-1],
    output reg pd_rd_in [0:PORT_NUM-1],
    // pd out
    output reg [PD_WIDTH-1:0] sram_to_dram_pd,
    output reg sram_to_dram_pd_valid,
    input sram_to_dram_pd_rd,
    // credit
    input [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit,
    input [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit,
    output decrease_sram_to_dram_credit,
    output [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_consumed,
    output decrease_sram_read_to_dram_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_consumed,
    output reg increase_dram_voq_balance [0:PORT_NUM-1],
    output reg [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_received [0:PORT_NUM-1],
    input [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets,
    output alloc_dram_bucket,
    input [$clog2(SRAM_VOQ_FIFO_DEPTH):0] sram_voq_balance [0:PORT_NUM-1],
    // queue state
    input [1:0] sram_voq_state [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
);

    localparam SRAM = 2'b00;
    localparam CONGEST = 2'b01;
    localparam DRAM = 2'b10;

    // internal reg
    // need reset
    reg [CELL_NUM_WIDTH-1:0] cnt;
    reg pd_valid_in_reg [0:PORT_NUM-1];
    reg [PORT_WIDTH:0] last_gnt;
    reg last_pkt_tx_done;
    reg [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_request;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_request;
    // do not need reset
    reg [PD_WIDTH-1:0] pd_in_reg [0:PORT_NUM-1] = '{default: 0};
    reg [PORT_WIDTH-1:0] last_port_tx = 0;

    reg [PORT_WIDTH:0] next_gnt;

    assign sram_to_dram_credit_consumed = 3;
    assign sram_read_to_dram_credit_consumed = 3;
    assign decrease_sram_read_to_dram_credit = sram_to_dram_pd_valid && sram_to_dram_pd_rd;
    assign decrease_sram_to_dram_credit = sram_to_dram_pd_valid && sram_to_dram_pd_rd;

    integer i;
    always @(*) begin
        if (last_pkt_tx_done) begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (sram_voq_state[i] != CONGEST) begin
                    pd_rd_in[i] = 1;
                end
                else begin
                    if (pd_valid_in_reg[i]) begin
                        pd_rd_in[i] = sram_to_dram_pd_rd && (next_gnt == i);
                    end
                    else begin
                        pd_rd_in[i] = 1;
                    end
                end
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (last_port_tx == i) begin
                    pd_rd_in[i] = sram_to_dram_pd_rd;
                end
                else begin
                    if (sram_voq_state[i] == CONGEST) begin
                        if (pd_valid_in_reg[i]) begin
                            pd_rd_in[i] = 0;
                        end
                        else begin
                            pd_rd_in[i] = 1;
                        end
                    end
                    else begin
                        pd_rd_in[i] = 1;
                    end
                end
            end
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (sram_to_dram_pd_valid && sram_to_dram_pd_rd) begin
                if (i == next_gnt) begin
                    increase_dram_voq_balance[i] = 1;
                    dram_voq_balance_received[i] = 3;
                end
                else begin
                    increase_dram_voq_balance[i] = 0;
                    dram_voq_balance_received[i] = 0;
                end
            end
            else begin
                increase_dram_voq_balance[i] = 0;
                dram_voq_balance_received[i] = 0;
            end
        end
    end

    reg found;
    integer turn;
    always @(*) begin
        found = 0;
        next_gnt = PORT_NUM;
        sram_to_dram_pd_valid = 0;
        sram_to_dram_pd = 0;

        if (last_pkt_tx_done) begin
            for (i = 0; i < PORT_NUM; i++) begin
                turn = (last_gnt + i + 1) % PORT_NUM;
                if (pd_valid_in_reg[turn] &&
                    (sram_voq_balance[turn] >= (PACKED_CELL_NUM / 3) - 2) &&
                    (sram_voq_state[turn] == CONGEST) &&
                    (sram_to_dram_credit >= sram_to_dram_credit_request) &&
                    (sram_read_to_dram_credit >= sram_read_to_dram_credit_request) && 
                    (free_dram_buckets >= 1) &&
                    ~found) begin
                    found = 1;
                    next_gnt = turn;
                    sram_to_dram_pd_valid = 1;
                    sram_to_dram_pd = pd_in_reg[turn];
                end
            end
        end
        else begin
            if (pd_valid_in_reg[last_port_tx] &&
                (sram_to_dram_credit >= sram_to_dram_credit_request) &&
                (sram_read_to_dram_credit >= sram_read_to_dram_credit_request)) begin
                next_gnt = last_port_tx;
                sram_to_dram_pd_valid = 1;
                sram_to_dram_pd = pd_in_reg[last_port_tx];
            end
        end
    end

    assign alloc_dram_bucket = sram_to_dram_pd_valid && sram_to_dram_pd_rd && (cnt == PACKED_CELL_NUM - 3);

    always @(posedge clk) begin
        if (~rst_n) begin
            last_pkt_tx_done <= #TCQ 1;
            cnt <= #TCQ 0;
            for (i = 0; i < PORT_NUM; i++) begin
                pd_valid_in_reg[i] <= #TCQ 0; 
            end
            last_gnt <= #TCQ PORT_NUM - 1;
            sram_read_to_dram_credit_request <= #TCQ PACKED_CELL_NUM;
            sram_to_dram_credit_request <= #TCQ PACKED_CELL_NUM;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            if (sram_to_dram_pd_valid && sram_to_dram_pd_rd) begin
                last_port_tx <= #TCQ next_gnt;
                if (cnt == PACKED_CELL_NUM - 3) begin
                    cnt <= #TCQ 0;
                    last_pkt_tx_done <= #TCQ 1;
                    last_gnt <= #TCQ next_gnt;
                    sram_to_dram_credit_request <= #TCQ PACKED_CELL_NUM;
                    sram_read_to_dram_credit_request <= #TCQ PACKED_CELL_NUM;
                end
                else begin
                    cnt <= #TCQ cnt + 3;
                    last_pkt_tx_done <= #TCQ 0;
                    sram_to_dram_credit_request <= #TCQ sram_to_dram_credit_request - 3;
                    sram_read_to_dram_credit_request <= #TCQ sram_read_to_dram_credit_request - 3;
                end
            end
            for (i = 0; i < PORT_NUM; i++) begin
                if (pd_valid_in[i] && pd_rd_in[i]) begin
                    pd_valid_in_reg[i] <= #TCQ 1;
                    pd_in_reg[i] <= #TCQ pd_in[i];
                end
                else if (~pd_valid_in[i] && pd_rd_in[i]) begin
                    pd_valid_in_reg[i] <= #TCQ 0;
                    pd_in_reg[i] <= #TCQ 0;
                end
            end
        end
    end

endmodule