`timescale 1ns / 1ps

module integration_N_4_tb(

    );

    parameter N = 4;
    parameter INPUT_DATA_WIDTH = 8;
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
    reg last_in;
    // data output
    wire [OUTPUT_DATA_WIDTH-1:0] data_out;
    wire valid_out;
    reg rdy_out;
    // start signal
    wire running;
    // debug
    wire [1:0] d_cnt;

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
    integer send_pkt_cnt;
    integer send_beat_cnt;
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
        input integer pkt_idx;
        input integer beat_idx;
        begin
            case (pkt_idx)
                0: begin
                    case (beat_idx)
                        0: get_test_data = 8'h11;
                        1: get_test_data = 8'h22;
                        2: get_test_data = 8'h33;
                        default: get_test_data = 8'h44;
                    endcase
                end
                1: begin
                    case (beat_idx)
                        0: get_test_data = 8'h55;
                        1: get_test_data = 8'h66;
                        2: get_test_data = 8'h77;
                        default: get_test_data = 8'h88;
                    endcase
                end
                2: begin
                    case (beat_idx)
                        0: get_test_data = 8'h12;
                        1: get_test_data = 8'h34;
                        2: get_test_data = 8'h56;
                        default: get_test_data = 8'h78;
                    endcase
                end
                3: begin
                    case (beat_idx)
                        0: get_test_data = 8'h22;
                        1: get_test_data = 8'h33;
                        2: get_test_data = 8'h44;
                        default: get_test_data = 8'h55;
                    endcase
                end
                4: begin
                    case (beat_idx)
                        0: get_test_data = 8'h66;
                        1: get_test_data = 8'h77;
                        2: get_test_data = 8'h88;
                        default: get_test_data = 8'h99;
                    endcase
                end
                5: begin
                    case (beat_idx)
                        0: get_test_data = 8'ha0;
                        1: get_test_data = 8'ha1;
                        2: get_test_data = 8'ha2;
                        default: get_test_data = 8'ha3;
                    endcase
                end
                6: begin
                    case (beat_idx)
                        0: get_test_data = 8'hb4;
                        1: get_test_data = 8'hb5;
                        2: get_test_data = 8'hb6;
                        default: get_test_data = 8'hb7;
                    endcase
                end
                default: begin
                    case (beat_idx)
                        0: get_test_data = 8'hc8;
                        1: get_test_data = 8'hc9;
                        2: get_test_data = 8'hca;
                        default: get_test_data = 8'hcb;
                    endcase
                end
            endcase
        end
    endfunction

    integration #(
        .N(N),
        .INPUT_DATA_WIDTH(INPUT_DATA_WIDTH)
    ) UUT (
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
        .SEED(23'h123456)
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
        .SEED(23'h345678)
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
            send_pkt_cnt <= #TCQ 0;
            send_beat_cnt <= #TCQ 0;
        end
        else if (start_send && (send_pkt_cnt < DATA_NUM)) begin
            if (valid_in) begin
                if (send_fire) begin
                    if (send_beat_cnt == N - 1) begin
                        send_pkt_cnt <= #TCQ send_pkt_cnt + 1;
                        send_beat_cnt <= #TCQ 0;
                        if (send_pkt_cnt < DATA_NUM - 1) begin
                            if (src_gap_cycles == 3'd0) begin
                                data_in <= #TCQ get_test_data(send_pkt_cnt + 1, 0);
                                valid_in <= #TCQ 1'b1;
                                last_in <= #TCQ 1'b0;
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
                    else begin
                        send_beat_cnt <= #TCQ send_beat_cnt + 1;
                        if (src_gap_cycles == 3'd0) begin
                            data_in <= #TCQ get_test_data(send_pkt_cnt, send_beat_cnt + 1);
                            valid_in <= #TCQ 1'b1;
                            last_in <= #TCQ ((send_beat_cnt + 1) == (N - 1));
                            src_gap_cnt <= #TCQ 3'd0;
                        end
                        else begin
                            valid_in <= #TCQ 1'b0;
                            last_in <= #TCQ 1'b0;
                            src_gap_cnt <= #TCQ src_gap_cycles;
                        end
                    end
                end
            end
            else if (src_gap_cnt > 3'd1) begin
                src_gap_cnt <= #TCQ src_gap_cnt - 1'b1;
            end
            else begin
                src_gap_cnt <= #TCQ 3'd0;
                data_in <= #TCQ get_test_data(send_pkt_cnt, send_beat_cnt);
                valid_in <= #TCQ 1'b1;
                last_in <= #TCQ (send_beat_cnt == (N - 1));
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
        $dumpfile("integration_N_4_tb.vcd");
        $dumpvars(0, integration_N_4_tb);
    end

    initial begin
        rst_n = 0;
        data_in = 0;
        valid_in = 0;
        last_in = 0;
        rdy_out = 0;
        start_send = 0;
        send_pkt_cnt = 0;
        send_beat_cnt = 0;
        recv_cnt = 0;
        src_gap_prbs_seed = 23'h123456;
        src_gap_prbs_load_seed = 0;
        src_gap_prbs_en = 0;
        sink_stall_prbs_seed = 23'h345678;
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
