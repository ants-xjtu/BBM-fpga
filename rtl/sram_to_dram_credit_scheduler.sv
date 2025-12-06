`timescale 1ns / 1ps

module sram_to_dram_credit_scheduler #(
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter PD_WIDTH = 40,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter DRAM_BUCKET_ADDR_WIDTH = 18,
    parameter SRAM_VOQ_FIFO_DEPTH = 2048,
    parameter PACKED_PD_NUM = 10,
    parameter MAX_DRAM_VOQ_DEPTH = 1 << 14, // 64K buckets
    parameter TCQ = 1
) (
    // debug
    output [$clog2(MAX_DRAM_VOQ_DEPTH):0] d_dram_voq_balance [0:PORT_NUM-1],
    output d_decrease_dram_voq_credit [0:PORT_NUM-1],
    // clock and reset
    input clk,
    input rst_n,
    // pd in
    input [PD_WIDTH-1:0] pd_in [0:PORT_NUM-1],
    input pd_valid_in [0:PORT_NUM-1],
    input [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] sram_voq_depth [0:PORT_NUM-1],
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

    // credit
    reg [$clog2(MAX_DRAM_VOQ_DEPTH):0] dram_voq_balance [0:PORT_NUM-1];

    // credit manager
    reg decrease_dram_voq_credit [0:PORT_NUM-1];
    reg sram_to_dram_credit_grant [0:PORT_NUM-1];
    reg port_can_be_scheduled [0:PORT_NUM-1];

    // internal reg
    // need reset
    reg [3:0] cnt;
    reg [3:0] batch_cnt [0:PORT_NUM-1];
    wire pd_valid_in_reg [0:PORT_NUM-1];
    reg [PORT_WIDTH-1:0] last_gnt;
    reg [PORT_WIDTH-1:0] current_turn;
    reg last_pkt_tx_done;
    // do not need reset
    wire [PD_WIDTH-1:0] pd_in_reg [0:PORT_NUM-1];

    reg [PORT_WIDTH:0] next_gnt;
    reg port_fetch_next_pd [0:PORT_NUM-1];

    integer i;
    
    // debug
    assign d_dram_voq_balance = dram_voq_balance;
    assign d_decrease_dram_voq_credit = decrease_dram_voq_credit;

    wire port_rd [0:PORT_NUM-1];
    genvar j;
    generate
        for (j = 0; j < PORT_NUM; j++) begin: voq_pd_skid_buffer_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(2),
                .TYPE("distributed")
            ) voq_pd_skid_buffer_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata(pd_in[j]),
                .wdata_valid(port_can_be_scheduled[j]),
                .wdata_rd(port_rd[j]),
                .rdata(pd_in_reg[j]),
                .rdata_valid(pd_valid_in_reg[j]),
                .rdata_rd(port_fetch_next_pd[j])
            );
        end
    endgenerate

    // credit manager
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            decrease_dram_voq_credit[i] = port_can_be_scheduled[i] && port_rd[i] && (batch_cnt[i] == PACKED_PD_NUM - 1);
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                dram_voq_balance[i] <= #TCQ MAX_DRAM_VOQ_DEPTH - 1;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (increase_dram_voq_credit[i] && ~decrease_dram_voq_credit[i]) begin
                    dram_voq_balance[i] <= #TCQ dram_voq_balance[i] + 1;
                end
                else if (~increase_dram_voq_credit[i] && decrease_dram_voq_credit[i]) begin
                    dram_voq_balance[i] <= #TCQ dram_voq_balance[i] - 1;
                end
            end
        end
    end

    // whether port can be scheduled
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (voq_state[i] == CONGEST) begin
                sram_to_dram_credit_grant[i] = (dram_voq_balance[i] > 0);
            end
            else begin
                sram_to_dram_credit_grant[i] = 0;
            end
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (batch_cnt[i] == 0) begin
                // start new batch
                if (voq_state[i] == CONGEST) begin
                    port_can_be_scheduled[i] = pd_valid_in[i] & sram_to_dram_credit_grant[i] & (sram_voq_depth[i] >= PACKED_PD_NUM);
                end
                else begin
                    port_can_be_scheduled[i] = 0;
                end
            end
            else begin
                // last batch does not stop
                // voq must have pkts
                port_can_be_scheduled[i] = 1;
            end
        end
    end

    // back pressure
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (batch_cnt[i] == 0) begin
                if (voq_state[i] == STABLE) begin
                    pd_rd_in[i] = 0;
                end
                else begin
                    pd_rd_in[i] = port_rd[i] && port_can_be_scheduled[i];
                end
            end
            else begin
                pd_rd_in[i] = port_rd[i] && port_can_be_scheduled[i];
            end
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (~pd_valid_in_reg[i]) begin
                port_fetch_next_pd[i] = 1;
            end
            else begin
                port_fetch_next_pd[i] = (next_gnt == i) && sram_to_dram_pd_rd;
            end
        end
    end

    reg found;
    integer turn;

    assign sram_to_dram_pd = pd_in_reg[next_gnt];
    assign sram_to_dram_pd_valid = found;

    always @(*) begin
        found = 0;
        next_gnt = 0;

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
            next_gnt = current_turn;
        end
    end

    // fetch next pd
    always @(posedge clk) begin
        if (~rst_n) begin
            last_pkt_tx_done <= #TCQ 1;
            cnt <= #TCQ 0;
            for (i = 0; i < PORT_NUM; i++) begin
                batch_cnt[i] <= #TCQ 0;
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
                if (port_rd[i]) begin
                    if (port_can_be_scheduled[i]) begin
                        batch_cnt[i] <= batch_cnt[i] + 1;
                        if (batch_cnt[i] == PACKED_PD_NUM-1) begin
                            batch_cnt[i] <= 0;
                        end
                    end
                end
            end
        end
    end

endmodule