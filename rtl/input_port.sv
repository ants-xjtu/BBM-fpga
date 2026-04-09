`timescale 1ns / 1ps

module input_port #(
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter PD_CELL_NUM = 4,
    parameter string PORT_RATE = "100G",
    parameter string TYPE = "STABLE", // ON-OFF, STABLE, CONGEST
    parameter DEST_PORT = 0,
    parameter ON = 1 << 10, // 1K Pkts
    parameter OFF = 1 << 20 // 2K pkts
) (
    // debug
    output [15:0] d_turn,
    output [15:0] d_pkt_on,
    output [15:0] d_pkt_off,
    // clk and reset
    input clk,
    input rst_n,
    // start
    input start_traffic,
    // pkt out
    output reg pkt_valid,
    output [PORT_WIDTH-1:0] port_out,
    output [CELL_NUM_WIDTH-1:0] cell_num_out
);

    reg [15:0] turn;
    reg [15:0] pkt_on;
    reg [15:0] pkt_off;

    localparam TDM_GAP = (PORT_RATE == "100G") ? 16 :
                         (PORT_RATE == "200G") ? 8 :
                         (PORT_RATE == "400G") ? 4 : 
                         (PORT_RATE == "800G") ? 2 : 0;

    localparam TURN_GAP = TDM_GAP * PD_CELL_NUM;

    assign cell_num_out = PD_CELL_NUM;
    assign port_out = DEST_PORT;

    // debug
    assign d_turn = turn;
    assign d_pkt_on = pkt_on;
    assign d_pkt_off = pkt_off;

    always @(posedge clk) begin
        if (~rst_n) begin
            turn <= 0;
            pkt_on <= 0;
            pkt_off <= 0;
            pkt_valid <= 0;
        end
        else begin
            if (TYPE == "ON-OFF") begin
                if (start_traffic) begin
                    turn <= turn + 1;
                    if (turn == TURN_GAP - 1) begin
                        turn <= 0;
                    end

                    if (turn == 0) begin
                        if (pkt_on < ON) begin
                            pkt_valid <= 1;
                            pkt_on <= pkt_on + 1;
                        end
                        else begin
                            pkt_off <= pkt_off + 1;
                            if (pkt_off == OFF) begin
                                pkt_off <= 0;
                                pkt_on <= 1;
                                pkt_valid <= 1;
                            end
                        end
                    end

                    if (pkt_valid == 1) begin
                        pkt_valid <= 0;
                    end
                end
            end
            else if (TYPE == "STABLE" || TYPE == "CONGEST") begin
                if (start_traffic) begin
                    turn <= turn + 1;
                    if (turn == TURN_GAP - 1) begin
                        turn <= 0;
                    end
                    if (turn == 0) begin
                        pkt_valid <= 1;
                    end
                    if (pkt_valid == 1) begin
                        pkt_valid <= 0;
                    end
                end 
            end
        end
    end

endmodule
