`timescale 1ns / 1ps

module sram_to_dram_credit_scheduler #(
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter PD_WIDTH = 40,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter DRAM_BUCKET_ADDR_WIDTH = 18,
    parameter SRAM_VOQ_FIFO_DEPTH = 2048,
    parameter PACKED_PD_NUM = 10,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // pd in
    input [PD_WIDTH-1:0] pd_in [0:PORT_NUM-1],
    input pd_valid_in [0:PORT_NUM-1],
    input [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] pd_num [0:PORT_NUM-1],
    output reg pd_rd_in [0:PORT_NUM-1],
    // pd out
    output [PD_WIDTH-1:0] sram_to_dram_pd,
    output sram_to_dram_pd_valid,
    input sram_to_dram_pd_rd,
    // voq state
    input voq_state [0:PORT_NUM-1],
    // credit
    input increase_dram_voq_credit [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
);

    localparam STABLE = 1'b0;
    localparam CONGEST = 1'b1;

    localparam MAX_DRAM_VOQ_DEPTH = 1 << 14;

    // credit
    reg [$clog2(MAX_DRAM_VOQ_DEPTH):0] dram_voq_balance [0:PORT_NUM-1];

    // credit manager
    reg decrease_dram_voq_credit [0:PORT_NUM-1];
    reg sram_to_dram_credit_grant [0:PORT_NUM-1];
    reg port_can_be_scheduled [0:PORT_NUM-1];

    // internal reg
    // need reset
    reg [3:0] cnt;
    reg pd_valid_in_reg [0:PORT_NUM-1];
    reg [PORT_WIDTH-1:0] last_gnt;
    reg [PORT_WIDTH-1:0] current_turn;
    reg last_pkt_tx_done;
    // do not need reset
    reg [PD_WIDTH-1:0] pd_in_reg [0:PORT_NUM-1] = '{default: 0};

    reg [PORT_WIDTH:0] next_gnt;

    integer i;
    
    // credit manager
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                dram_voq_balance[i] <= #TCQ 0;
            end
        end
        else begin
            if (increase_dram_voq_credit[i] && ~decrease_dram_voq_credit[i]) begin
                dram_voq_balance[i] <= #TCQ dram_voq_balance[i] + 1;
            end
            else if (~increase_dram_voq_credit[i] && decrease_dram_voq_credit[i]) begin
                dram_voq_balance[i] <= #TCQ dram_voq_balance[i] - 1;
            end
        end
    end

    // whether port can be scheduled
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (voq_state[i] == CONGEST) begin
                sram_to_dram_credit_grant[i] = (dram_voq_balance[i] < MAX_DRAM_VOQ_DEPTH);
                port_can_be_scheduled[i] = pd_valid_in[i] & sram_to_dram_credit_grant[i] & (pd_num[i] >= PACKED_PD_NUM);
            end
            else begin
                sram_to_dram_credit_grant[i] = 0;
                port_can_be_scheduled[i] = 0;
            end
        end
    end

    // back pressure
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (voq_state[i] == STABLE) begin
                pd_rd_in[i] = 0;
            end
            else begin
                if (~pd_valid_in_reg[i]) begin
                    pd_rd_in[i] = 1;
                end
                else begin
                    pd_rd_in[i] = sram_to_dram_pd_rd & port_can_be_scheduled[i];
                end
            end
        end
    end

    reg found;
    integer turn;

    assign sram_to_dram_pd = pd_in_reg[next_gnt];
    assign sram_to_dram_pd_valid = found;

    always @(*) begin
        found = 0;
        next_gnt = PORT_NUM;

        if (last_pkt_tx_done) begin
            for (i = 0; i < PORT_NUM; i++) begin
                turn = (last_gnt + i + 1) % PORT_NUM;
                if (pd_valid_in_reg[turn]) begin
                    found = 1;
                    next_gnt = turn;
                end
            end
        end
        else begin
            found = 1;
            next_gnt = turn;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            last_pkt_tx_done <= #TCQ 1;
            cnt <= #TCQ 0;
            for (i = 0; i < PORT_NUM; i++) begin
                pd_valid_in_reg[i] <= #TCQ 0;
            end
            last_gnt <= #TCQ PORT_NUM - 1;
            current_turn <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            if (sram_to_dram_pd_valid && sram_to_dram_pd_rd) begin
                current_turn <= #TCQ next_gnt;
                if (cnt == PACKED_PD_NUM - 1) begin
                    cnt <= #TCQ 0;
                    last_pkt_tx_done <= #TCQ 1;
                    last_gnt <= #TCQ next_gnt;
                end
                else begin
                    cnt <= #TCQ cnt + 1;
                    last_pkt_tx_done <= #TCQ 0;
                end
            end

            for (i = 0; i < PORT_NUM; i++) begin
                if (pd_rd_in[i]) begin
                    if (port_can_be_scheduled[i]) begin
                        pd_valid_in_reg[i] <= #TCQ 1;
                        pd_in_reg[i] <= #TCQ pd_in[i];
                    end
                    else begin
                        pd_valid_in_reg[i] <= #TCQ 0;
                    end
                end
            end
        end
    end

endmodule