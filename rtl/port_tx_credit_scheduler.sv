`timescale 1ns / 1ps

module port_tx_credit_scheduler #(
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter PD_WIDTH = 40,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter DRAM_VOQ_FIFO_DEPTH = 65536,
    parameter PACKED_CELL_NUM = 30,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // pd in
    input [PD_WIDTH-1:0] sram_voq_pd_in [0:PORT_NUM-1],
    input sram_voq_pd_valid_in [0:PORT_NUM-1],
    output reg sram_voq_pd_rd_in [0:PORT_NUM-1],
    input [PD_WIDTH-1:0] dram_voq_pd_in [0:PORT_NUM-1],
    input dram_voq_pd_valid_in [0:PORT_NUM-1],
    output reg dram_voq_pd_rd_in [0:PORT_NUM-1],
    // pd out
    output reg [PD_WIDTH-1:0] port_tx_pd,
    output reg port_tx_pd_valid,
    input port_tx_pd_rd,
    // credit
    input [PREFETCH_ADDR_WIDTH:0] port_tx_credit [0:PORT_NUM-1],
    input [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit,
    input [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit,
    output reg decrease_port_tx_credit [0:PORT_NUM-1],
    output reg [PREFETCH_ADDR_WIDTH:0] port_tx_credit_consumed [0:PORT_NUM-1], 
    output decrease_sram_read_to_tx_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_consumed,
    output decrease_dram_read_to_tx_credit,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_consumed,
    output reg decrease_dram_voq_balance [0:PORT_NUM-1],
    output reg [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_consumed [0:PORT_NUM-1],
    // queue state
    input [1:0] sram_voq_state [0:PORT_NUM-1],
    // start signal
    output reg running, // need reset
    // debug
    output [1:0] d_voq
);

    localparam SRAM = 2'b00;
    localparam CONGEST = 2'b01;
    localparam DRAM = 2'b10;

    // internal reg
    // need reset
    reg sram_voq_pd_valid_in_reg [0:PORT_NUM-1];
    reg dram_voq_pd_valid_in_reg [0:PORT_NUM-1];
    reg [PORT_WIDTH:0] last_gnt;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_request;
    reg [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_request;
    reg [PREFETCH_ADDR_WIDTH:0] sram_port_tx_credit_request;
    reg [PREFETCH_ADDR_WIDTH:0] dram_port_tx_credit_request;
    // do not need reset
    reg [PD_WIDTH-1:0] sram_voq_pd_in_reg [0:PORT_NUM-1] = '{default: 0};
    reg [PD_WIDTH-1:0] dram_voq_pd_in_reg [0:PORT_NUM-1] = '{default: 0};
    
    reg [PORT_WIDTH:0] next_gnt;
    reg [1:0] voq;

    // debug
    assign d_voq = voq;

    assign sram_read_to_tx_credit_consumed = 3;
    assign dram_read_to_tx_credit_consumed = PACKED_CELL_NUM;
    assign decrease_sram_read_to_tx_credit = port_tx_pd_valid && port_tx_pd_rd && (voq == SRAM);
    assign decrease_dram_read_to_tx_credit = port_tx_pd_valid && port_tx_pd_rd && (voq == DRAM);

    integer i;
    
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (voq == SRAM) begin
                port_tx_credit_consumed[i] = 3;
            end
            else begin
                port_tx_credit_consumed[i] = PACKED_CELL_NUM;
            end
            if (next_gnt == i) begin
                decrease_port_tx_credit[i] = port_tx_pd_valid && port_tx_pd_rd;
            end
            else begin
                decrease_port_tx_credit[i] = 0;
            end
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (next_gnt == i) begin
                if (voq == DRAM) begin
                    decrease_dram_voq_balance[i] = port_tx_pd_valid && port_tx_pd_rd;
                    dram_voq_balance_consumed[i] = PACKED_CELL_NUM;
                end
                else begin
                    decrease_dram_voq_balance[i] = 0;
                    dram_voq_balance_consumed[i] = 0;
                end
            end
            else begin
                decrease_dram_voq_balance[i] = 0;
                dram_voq_balance_consumed[i] = 0;
            end
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (sram_voq_state[i] == CONGEST) begin
                sram_voq_pd_rd_in[i] = 1;
            end
            else begin
                if (sram_voq_pd_valid_in_reg[i]) begin
                    sram_voq_pd_rd_in[i] = port_tx_pd_rd && (next_gnt == i) && (voq == SRAM);
                end
                else begin
                    sram_voq_pd_rd_in[i] = 1;
                end
            end
            
            if (dram_voq_pd_valid_in_reg[i]) begin
                dram_voq_pd_rd_in[i] = port_tx_pd_rd && (next_gnt == i) && (voq == DRAM);
            end
            else begin
                dram_voq_pd_rd_in[i] = 1;
            end
        end
    end

    reg found;
    integer turn;
    always @(*) begin
        found = 0;
        next_gnt = PORT_NUM;
        port_tx_pd_valid = 0;
        port_tx_pd = 0;
        voq = 0;

        for (i = 0; i < PORT_NUM; i++) begin
            turn = (last_gnt + 1 + i) % PORT_NUM;
            if (sram_voq_state[turn] == SRAM) begin
                // sched from sram
                if (sram_voq_pd_valid_in_reg[turn] &&
                    (port_tx_credit[turn] >= sram_port_tx_credit_request) &&
                    (sram_read_to_tx_credit >= sram_read_to_tx_credit_request) &&
                    ~found) begin
                    found = 1;
                    next_gnt = turn;
                    port_tx_pd_valid = 1;
                    port_tx_pd = sram_voq_pd_in_reg[turn];
                    voq = SRAM;
                end
            end
            else begin
                // sched from dram
                if (dram_voq_pd_valid_in_reg[turn] &&
                    (port_tx_credit[turn] >= dram_port_tx_credit_request) &&
                    (dram_read_to_tx_credit >= dram_read_to_tx_credit_request) &&
                    ~found) begin
                    found = 1;
                    next_gnt = turn;
                    port_tx_pd_valid = 1;
                    port_tx_pd = dram_voq_pd_in_reg[turn];
                    voq = DRAM;
                end
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                sram_voq_pd_valid_in_reg[i] <= #TCQ 0;
                dram_voq_pd_valid_in_reg[i] <= #TCQ 0;
            end
            sram_read_to_tx_credit_request <= #TCQ 3;
            dram_read_to_tx_credit_request <= #TCQ PACKED_CELL_NUM;
            sram_port_tx_credit_request <= #TCQ 3;
            dram_port_tx_credit_request <= #TCQ PACKED_CELL_NUM;
            last_gnt <= #TCQ PORT_NUM - 1;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            if (port_tx_pd_valid && port_tx_pd_rd) begin
                last_gnt <= #TCQ next_gnt;
            end
            for (i = 0; i < PORT_NUM; i++) begin
                if (sram_voq_pd_valid_in[i] && sram_voq_pd_rd_in[i]) begin
                    sram_voq_pd_valid_in_reg[i] <= #TCQ 1;
                    sram_voq_pd_in_reg[i] <= #TCQ sram_voq_pd_in[i];
                end
                else if (~sram_voq_pd_valid_in[i] && sram_voq_pd_rd_in[i]) begin
                    sram_voq_pd_valid_in_reg[i] <= #TCQ 0;
                    sram_voq_pd_in_reg[i] <= #TCQ 0;
                end

                if (dram_voq_pd_valid_in[i] && dram_voq_pd_rd_in[i]) begin
                    dram_voq_pd_valid_in_reg[i] <= #TCQ 1;
                    dram_voq_pd_in_reg[i] <= #TCQ dram_voq_pd_in[i];
                end
                else if (~dram_voq_pd_valid_in[i] && dram_voq_pd_rd_in[i]) begin
                    dram_voq_pd_valid_in_reg[i] <= #TCQ 0;
                    dram_voq_pd_in_reg[i] <= #TCQ 0;
                end
            end
        end
    end

endmodule