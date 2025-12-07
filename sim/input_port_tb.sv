`timescale 1ns / 1ps

module input_port_tb (
);
    
    parameter PORT_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 3;
    parameter PD_CELL_NUM = 3;
    parameter string PORT_RATE = "800G";
    parameter string TYPE = "ON-OFF";
    parameter DEST_PORT = 2;
    parameter ON = 2; // 1K Pkts
    parameter OFF = 3; // 2K pkts

    // clock and reset
    reg clk;
    reg rst_n;
    // start
    reg start_traffic;
    // output 
    wire pkt_valid;
    wire [PORT_WIDTH-1:0] port_out;
    wire [CELL_NUM_WIDTH-1:0] cell_num_out;
    // debug
    wire [5:0] d_turn;
    wire [15:0] d_pkt_on;
    wire [15:0] d_pkt_off;

    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE(PORT_RATE),
        .TYPE(TYPE),
        .DEST_PORT(DEST_PORT),
        .ON(ON),
        .OFF(OFF)
    ) UUT (
        // debug
        .d_turn(d_turn),
        .d_pkt_on(d_pkt_on),
        .d_pkt_off(d_pkt_off),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        // pkt out
        .pkt_valid(pkt_valid),
        .port_out(port_out),
        .cell_num_out(cell_num_out)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end
 
    initial begin
        rst_n = 0;
        start_traffic = 0;

        #11;
        rst_n = 1;
        
        #10;
        start_traffic = 1;
    end

endmodule