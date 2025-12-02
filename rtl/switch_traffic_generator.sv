`timescale 1ns / 1ps

module switch_traffic_generator #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 3,
    parameter PORT_NUM = 8,
    parameter CELL_NUM_WIDTH = 5,
    parameter PD_CELL_NUM,
    parameter PRBS_WIDTH = 23,
    parameter POLY_TAP0 = 18,
    parameter POLY_TAP1 = 23
)(
    // clock and reset
    input clk,
    input rst_n,
    // start and stop
    input start_traffic,
    input stop_traffic,
    // pkt to switch
    output [PORT_WIDTH-1:0] port,
    output [CELL_NUM_WIDTH-1:0] cell_num,
    output reg pkt_valid,
    input next_pkt,
    output [CELL_DATA_WIDTH-1:0] cell_out,
    output reg cell_valid_out,
    input cell_rd
    );

    assign cell_out = {CELL_DATA_WIDTH/2{2'b10}};
    assign cell_num = 3;

    reg prbs_load_seed = 0;
    reg prbs_en = 0;
    wire [PRBS_WIDTH-1:0] prbs_out;

    prbs #(
        .PRBS_WIDTH(PRBS_WIDTH),
        .POLY_TAP0(POLY_TAP0),
        .POLY_TAP1(POLY_TAP1)
    ) prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(prbs_seed),
        .prbs_load_seed(prbs_load_seed),
        .prbs_en(prbs_en),
        .prbs_out(prbs_out)
    );

    // random port
    assign port = prbs_out % PORT_NUM;

    always @(posedge clk) begin
        if (~rst_n) begin
            pkt_valid <= 0;
            cell_valid_out <= 0;
            prbs_load_seed <= 1;
        end
        else begin
            prbs_load_seed <= 0;
            if (stop_traffic) begin
                pkt_valid <= 0;
                cell_valid_out <= 0;
            end
            else if (start_traffic) begin
                pkt_valid <= 1;
                if (next_pkt) begin
                    if (pkt_valid) begin
                        pkt_valid <= 1;
                        prbs_en <= 1;
                    end
                    else begin
                        prbs_en <= 0;
                    end
                end
            end
        end
    end

endmodule
