`timescale 1ns / 1ps

module switch_traffic_generator_tb #(
);

    parameter CELL_DATA_WIDTH = 8;
    parameter PORT_NUM = 8;
    parameter PORT_WIDTH = 3;
    parameter CELL_NUM_WIDTH = 5;
    parameter PD_CELL_NUM = 3;

    // clock and reset
    reg clk;
    reg rst_n;
    // start
    reg start_traffic;
    // output
    wire [PORT_WIDTH-1:0] port_out;
    wire [CELL_NUM_WIDTH-1:0] cell_num_out;
    wire pkt_valid_out;
    reg next_pkt_out;
    wire [CELL_DATA_WIDTH-1:0] cell_out;
    wire cell_valid_out;
    reg cell_rd;
    // debug
    wire d_pkt_valid [0:PORT_NUM-1];

    switch_traffic_generator #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM)
    ) UUT (
        // debug
        .d_pkt_valid(d_pkt_valid),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        .port_out(port_out),
        .cell_num_out(cell_num_out),
        .pkt_valid_out(pkt_valid_out),
        .next_pkt_out(next_pkt_out),
        .cell_out(cell_out),
        .cell_valid_out(cell_valid_out),
        .cell_rd(cell_rd)
    );
    
    reg [CELL_NUM_WIDTH-1:0] cell_cnt;
    reg pd_valid_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            next_pkt_out <= 1;
            cell_cnt <= 0;
        end
        else begin
            if (pd_valid_reg) begin
                cell_cnt <= cell_cnt + 1;
                if (cell_cnt == PD_CELL_NUM - 1) begin
                    cell_cnt <= 0;
                    next_pkt_out <= 1;
                end
            end

            if (next_pkt_out) begin
                if (pkt_valid_out) begin
                    pd_valid_reg <= 1;
                    cell_cnt <= cell_cnt + 1;
                    next_pkt_out <= 0;
                end
                else begin
                    pd_valid_reg <= 0;
                    cell_cnt <= 0;
                end
            end
        end
    end

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end
 
    initial begin
        rst_n = 0;
        start_traffic = 0;
        cell_rd = 0;

        #11;
        rst_n = 1;
        cell_rd = 1;
        
        #10;
        start_traffic = 1;
    end

endmodule