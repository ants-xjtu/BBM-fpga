`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date: 07/30/2025 01:41:50 PM
// Design Name:
// Module Name: integration_N_1_tb
// Project Name:
// Target Devices:
// Tool Versions:
// Description:
//
// Dependencies:
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////


module integration_N_1_tb(

    );

    parameter N = 1;
    parameter INPUT_DATA_WIDTH = 32;
    parameter OUTPUT_DATA_WIDTH = 32;
    parameter DATA_NUM = 8;
    parameter PRBS_WIDTH = 23;
    parameter TCQ = 1;

    // clock and reset
    reg clk;
    reg rst_n;
    // data input
    reg [INPUT_DATA_WIDTH-1:0] data_in;
    reg valid_in;
    wire rdy_in;
    // data output
    wire [OUTPUT_DATA_WIDTH-1:0] data_out;
    wire valid_out;
    reg last_in;
    reg rdy_out;
    // start signal
    wire running;
    // debug
    wire d_cnt;

    reg start_send;
    reg [PRBS_WIDTH-1:0] src_gap_prbs_seed;
    reg src_gap_prbs_load_seed;
    reg src_gap_prbs_en;
    wire [PRBS_WIDTH-1:0] src_gap_prbs_out;
    reg [PRBS_WIDTH-1:0] sink_stall_prbs_seed;
    reg sink_stall_prbs_load_seed;
    reg sink_stall_prbs_en;
    wire [PRBS_WIDTH-1:0] sink_stall_prbs_out;
    reg [2:0] src_gap_cnt;
    reg [2:0] sink_stall_cnt;
    integer send_cnt;
    integer recv_cnt;

    wire send_fire;
    wire recv_fire;
    wire [2:0] src_gap_cycles;
    wire [2:0] sink_stall_cycles;

    assign send_fire = valid_in && rdy_in;
    assign recv_fire = valid_out && rdy_out;
    assign src_gap_cycles = (src_gap_prbs_out[2:0] < 3'd4) ? src_gap_prbs_out[2:0] : (src_gap_prbs_out[2:0] - 3'd4);
    assign sink_stall_cycles = (sink_stall_prbs_out[2:0] < 3'd4) ? sink_stall_prbs_out[2:0] : (sink_stall_prbs_out[2:0] - 3'd4);

    function [INPUT_DATA_WIDTH-1:0] get_test_data;
        input integer idx;
        begin
            case (idx)
                0: get_test_data = 32'h11223344;
                1: get_test_data = 32'h12345678;
                2: get_test_data = 32'h12478687;
                3: get_test_data = 32'h22334455;
                4: get_test_data = 32'h12564156;
                5: get_test_data = 32'h15342664;
                6: get_test_data = 32'h55667788;
                7: get_test_data = 32'h12341234;
                default: get_test_data = 32'hdeadbeef;
            endcase
        end
    endfunction

    integration #(
        .N(N),
        .INPUT_DATA_WIDTH(INPUT_DATA_WIDTH)
    ) integration_i (
        .d_cnt(d_cnt),
        .clk(clk),
        .rst_n(rst_n),
        .data_in(data_in),
        .valid_in(valid_in),
        .last_in(last_in),
        .rdy_in(rdy_in),
        .data_out(data_out),
        .valid_out(valid_out),
        .rdy_out(rdy_out),
        .running(running)
    );

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .SEED(23'h13579b)
    ) src_gap_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(src_gap_prbs_seed),
        .prbs_load_seed(src_gap_prbs_load_seed),
        .prbs_en(src_gap_prbs_en),
        .prbs_out(src_gap_prbs_out)
    );

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .SEED(23'h2468ac)
    ) sink_stall_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(sink_stall_prbs_seed),
        .prbs_load_seed(sink_stall_prbs_load_seed),
        .prbs_en(sink_stall_prbs_en),
        .prbs_out(sink_stall_prbs_out)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            data_in <= #TCQ 0;
            valid_in <= #TCQ 0;
            last_in <= #TCQ 0;
            src_gap_cnt <= #TCQ 3'd0;
            send_cnt <= #TCQ 0;
        end
        else if (start_send && (send_cnt < DATA_NUM)) begin
            if (valid_in) begin
                if (send_fire) begin
                    send_cnt <= #TCQ send_cnt + 1;
                    if (send_cnt < DATA_NUM - 1) begin
                        if (src_gap_cycles == 3'd0) begin
                            data_in <= #TCQ get_test_data(send_cnt + 1);
                            valid_in <= #TCQ 1'b1;
                            last_in <= #TCQ 1'b1;
                            src_gap_cnt <= #TCQ 3'd0;
                        end
                        else begin
                            valid_in <= #TCQ 1'b0;
                            last_in <= #TCQ 1'b0;
                            src_gap_cnt <= #TCQ src_gap_cycles;
                        end
                    end
                    else begin
                        valid_in <= #TCQ 1'b0;
                        last_in <= #TCQ 1'b0;
                    end
                end
            end
            else if (src_gap_cnt > 3'd1) begin
                src_gap_cnt <= #TCQ src_gap_cnt - 1'b1;
            end
            else begin
                src_gap_cnt <= #TCQ 3'd0;
                data_in <= #TCQ get_test_data(send_cnt);
                valid_in <= #TCQ 1'b1;
                last_in <= #TCQ 1'b1;
            end
        end
        else begin
            valid_in <= #TCQ 1'b0;
            last_in <= #TCQ 1'b0;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            rdy_out <= #TCQ 1'b0;
            sink_stall_cnt <= #TCQ 3'd0;
            recv_cnt <= #TCQ 0;
        end
        else if (~rdy_out) begin
            if (sink_stall_cnt > 3'd1) begin
                rdy_out <= #TCQ 1'b0;
                sink_stall_cnt <= #TCQ sink_stall_cnt - 1'b1;
            end
            else begin
                rdy_out <= #TCQ 1'b1;
                sink_stall_cnt <= #TCQ 3'd0;
            end
        end
        else begin
            rdy_out <= #TCQ 1'b1;
            if (recv_fire) begin
                recv_cnt <= #TCQ recv_cnt + 1;
                if (sink_stall_cycles != 3'd0) begin
                    rdy_out <= #TCQ 1'b0;
                    sink_stall_cnt <= #TCQ sink_stall_cycles;
                end
            end
        end
    end

    initial begin
        rst_n = 0;
        data_in = 0;
        valid_in = 0;
        last_in = 0;
        rdy_out = 0;
        start_send = 0;
        send_cnt = 0;
        recv_cnt = 0;
        src_gap_prbs_seed = 23'h13579b;
        src_gap_prbs_load_seed = 0;
        src_gap_prbs_en = 0;
        sink_stall_prbs_seed = 23'h2468ac;
        sink_stall_prbs_load_seed = 0;
        sink_stall_prbs_en = 0;
        src_gap_cnt = 0;
        sink_stall_cnt = 0;
        #11;
        rst_n = 1;
        src_gap_prbs_load_seed = 1;
        sink_stall_prbs_load_seed = 1;

        #10;
        start_send = 1;
        src_gap_prbs_load_seed = 0;
        sink_stall_prbs_load_seed = 0;
        src_gap_prbs_en = 1;
        sink_stall_prbs_en = 1;

        wait (recv_cnt == DATA_NUM);
        #1000;
        $finish;
    end

endmodule
