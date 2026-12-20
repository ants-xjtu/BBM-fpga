`timescale 1ns / 1ps

module port_tx_credit_scheduler #(
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter PD_WIDTH = 32,
    parameter CELL_NUM_WIDTH = 5,
    parameter VOQ_DEPTH_WIDTH = 15,
    parameter PD_CELL_NUM = 4,
    parameter PACKED_CELL_NUM = 8,
    parameter PORT_BUFFER_CREDITS = 64,
    parameter TCQ = 1
) (
    // debug
    output [$clog2(PORT_BUFFER_CREDITS):0] d_egress_buffer_balance [0:PORT_NUM-1],
    output d_decrease_egress_buffer_credit [0:PORT_NUM-1],
    output d_port_can_be_scheduled [0:PORT_NUM-1],
    output [PORT_WIDTH-1:0] d_next_gnt,
    output [PORT_WIDTH-1:0] d_last_gnt,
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
    output [PD_WIDTH-1:0] port_tx_pd,
    output port_tx_pd_valid,
    input port_tx_pd_rd,
    // voq state
    input voq_state [0:PORT_NUM-1],
    input [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1],
    // credit
    input increase_egress_buffer_credit [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
);

    localparam STABLE = 1'b0;
    localparam CONGEST = 1'b1;

    reg voq_state_reg [0:PORT_NUM-1];
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len_reg [0:PORT_NUM-1];

    // credit
    reg [$clog2(PORT_BUFFER_CREDITS):0] egress_buffer_balance [0:PORT_NUM-1];

    // credit manager
    reg decrease_egress_buffer_credit [0:PORT_NUM-1];

    // credit grant
    reg port_credit_grant [0:PORT_NUM-1];
    reg port_can_be_scheduled [0:PORT_NUM-1]; // whether ready to schedule

    // internal reg
    // need reset
    wire voq_pd_valid_in_reg [0:PORT_NUM-1];
    reg [PORT_WIDTH-1:0] last_gnt;
    reg [PORT_WIDTH-1:0] current_turn;
    reg last_tx_done;
    
    // do not need reset
    wire [PD_WIDTH-1:0] voq_pd_in_reg [0:PORT_NUM-1];
    
    reg [PORT_WIDTH-1:0] next_gnt;
    reg port_fetch_next_pd [0:PORT_NUM-1];

    integer i;

    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                voq_state_reg[i] <= #TCQ STABLE;
                dram_voq_len_reg[i] <= #TCQ 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                voq_state_reg[i] <= #TCQ voq_state[i];
                dram_voq_len_reg[i] <= #TCQ dram_voq_len[i];
            end
        end
    end

    wire port_rdy [0:PORT_NUM-1];
    reg [PD_WIDTH-1:0] port_pd [0:PORT_NUM-1];
    genvar j;
    generate
        for (j = 0; j < PORT_NUM; j++) begin: voq_pd_skid_buffer_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)
            ) voq_pd_skid_buffer_i (
                .clk(clk), 
                .rst_n(rst_n),
                .wdata(port_pd[j]),
                .wdata_valid(port_can_be_scheduled[j]),
                .wdata_rd(port_rdy[j]),
                .rdata(voq_pd_in_reg[j]),
                .rdata_valid(voq_pd_valid_in_reg[j]),
                .rdata_rd(port_fetch_next_pd[j])
            );
        end
    endgenerate
    
    // debug
    assign d_port_can_be_scheduled = port_can_be_scheduled;
    assign d_egress_buffer_balance = egress_buffer_balance;
    assign d_next_gnt = next_gnt;
    assign d_last_gnt = last_gnt;
    assign d_decrease_egress_buffer_credit = decrease_egress_buffer_credit;

    // credit management
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                egress_buffer_balance[i] <= #TCQ PORT_BUFFER_CREDITS;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (increase_egress_buffer_credit[i] && decrease_egress_buffer_credit[i]) begin
                    if (voq_state_reg[i] == STABLE && dram_voq_len_reg[i] == 0) begin
                        egress_buffer_balance[i] <= #TCQ egress_buffer_balance[i] - (PD_CELL_NUM - 1);
                    end
                    else begin
                        egress_buffer_balance[i] <= #TCQ egress_buffer_balance[i] - (PACKED_CELL_NUM - 1);
                    end
                end
                else if (increase_egress_buffer_credit[i]) begin
                    egress_buffer_balance[i] <= #TCQ egress_buffer_balance[i] + 1;
                end
                else if (~increase_egress_buffer_credit[i] && decrease_egress_buffer_credit[i]) begin
                    if (voq_state_reg[i] == STABLE && dram_voq_len_reg[i] == 0) begin
                        egress_buffer_balance[i] <= #TCQ egress_buffer_balance[i] - PD_CELL_NUM;
                    end
                    else begin
                        egress_buffer_balance[i] <= #TCQ egress_buffer_balance[i] - PACKED_CELL_NUM;
                    end
                end
            end
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (voq_state_reg[i] == STABLE && dram_voq_len_reg[i] == 0) begin
                port_credit_grant[i] = (egress_buffer_balance[i] >= PD_CELL_NUM);
                port_can_be_scheduled[i] = sram_voq_pd_valid_in[i] & port_credit_grant[i];
                port_pd[i] = sram_voq_pd_in[i];
            end
            else begin
                port_credit_grant[i] = (egress_buffer_balance[i] >= PACKED_CELL_NUM);
                port_can_be_scheduled[i] = dram_voq_pd_valid_in[i] & port_credit_grant[i];
                port_pd[i] = dram_voq_pd_in[i];
            end
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            decrease_egress_buffer_credit[i] = port_can_be_scheduled[i] && port_rdy[i];
        end
    end

    reg found;
    integer turn;

    // output
    assign port_tx_pd = voq_pd_in_reg[next_gnt];
    assign port_tx_pd_valid = found;

    always @(*) begin
        found = 0;
        next_gnt = 0;
        turn = 0;

        // Round Rubin
        if (last_tx_done) begin
            // sched next
            for (i = 0; i < PORT_NUM; i++) begin
                turn = (last_gnt + 1 + i) % PORT_NUM;
                if (voq_pd_valid_in_reg[turn]) begin
                    found = 1;
                    next_gnt = turn;
                    break;
                end
            end
        end
        else begin
            // keep last pd
            found = 1;
            next_gnt = current_turn;
        end
    end

    // back pressure
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (~voq_pd_valid_in_reg[i]) begin
                port_fetch_next_pd[i] = 1;
            end
            else begin
                port_fetch_next_pd[i] = (next_gnt == i) && port_tx_pd_rd;
            end
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (voq_state_reg[i] == STABLE && dram_voq_len_reg[i] == 0) begin
                sram_voq_pd_rd_in[i] = port_rdy[i] && port_can_be_scheduled[i];
                dram_voq_pd_rd_in[i] = 0;
            end
            else begin
                sram_voq_pd_rd_in[i] = 0;
                dram_voq_pd_rd_in[i] = port_rdy[i] && port_can_be_scheduled[i];
            end
        end
    end

    // fetch next pd
    always @(posedge clk) begin
        if (~rst_n) begin
            last_gnt <= #TCQ PORT_NUM - 1;
            current_turn <= #TCQ 0;
            running <= #TCQ 0;
            last_tx_done <= #TCQ 1;
        end
        else begin
            running <= #TCQ 1;
            if (port_tx_pd_valid) begin
                current_turn <= #TCQ next_gnt;
                if (port_tx_pd_rd) begin
                    last_gnt <= #TCQ next_gnt;
                    last_tx_done <= #TCQ 1;
                end
                else begin
                    last_tx_done <= #TCQ 0;
                end
            end
        end
    end

endmodule
