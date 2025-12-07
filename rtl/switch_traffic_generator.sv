`timescale 1ns / 1ps

module switch_traffic_generator #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter PD_CELL_NUM = 3
)(
    // debug
    output d_pkt_valid [0:15],
    // clock and reset
    input clk,
    input rst_n,
    // start and stop
    input start_traffic,
    // pkt to switch
    output [PORT_WIDTH-1:0] port_out,
    output [CELL_NUM_WIDTH-1:0] cell_num_out,
    output pkt_valid_out,
    input next_pkt_out,
    output reg [CELL_DATA_WIDTH-1:0] cell_out,
    output reg cell_valid_out,
    input cell_rd
    );

    localparam MAX_PORT_NUM = 16;

    wire pkt_valid_in [0:MAX_PORT_NUM-1];
    wire [PORT_WIDTH-1:0] port_in [0:MAX_PORT_NUM-1];
    wire [CELL_NUM_WIDTH-1:0] cell_num_in [0:MAX_PORT_NUM-1];

    wire pkt_valid [0:MAX_PORT_NUM-1];
    wire [PORT_WIDTH-1:0] port [0:MAX_PORT_NUM-1];
    wire [CELL_NUM_WIDTH-1:0] cell_num [0:MAX_PORT_NUM-1];
    reg next_pkt [0:MAX_PORT_NUM-1];

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_out <= 100;
        end
        else begin
            cell_out <= cell_out + 1;
        end
    end

    assign d_pkt_valid = pkt_valid;

    // input port 0
    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE("100G"),
        .TYPE("STABLE"),
        .DEST_PORT(0),
        .ON(),
        .OFF()
    ) input_port_i_0 (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        // pkt out
        .pkt_valid(pkt_valid_in[0]),
        .port_out(port_in[0]),
        .cell_num_out(cell_num_in[0])
    );

    // input port 1
    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE("100G"),
        .TYPE("STABLE"),
        .DEST_PORT(1),
        .ON(),
        .OFF()
    ) input_port_i_1 (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        // pkt out
        .pkt_valid(pkt_valid_in[1]),
        .port_out(port_in[1]),
        .cell_num_out(cell_num_in[1])
    );

    // input port 2
    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE("100G"),
        .TYPE("STABLE"),
        .DEST_PORT(2),
        .ON(),
        .OFF()
    ) input_port_i_2 (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        // pkt out
        .pkt_valid(pkt_valid_in[2]),
        .port_out(port_in[2]),
        .cell_num_out(cell_num_in[2])
    );

    // input port 3
    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE("100G"),
        .TYPE("STABLE"),
        .DEST_PORT(3),
        .ON(),
        .OFF()
    ) input_port_i_3 (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        // pkt out
        .pkt_valid(pkt_valid_in[3]),
        .port_out(port_in[3]),
        .cell_num_out(cell_num_in[3])
    );

    // input port 4
    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE("100G"),
        .TYPE("STABLE"),
        .DEST_PORT(4),
        .ON(),
        .OFF()
    ) input_port_i_4 (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        // pkt out
        .pkt_valid(pkt_valid_in[4]),
        .port_out(port_in[4]),
        .cell_num_out(cell_num_in[4])
    );

    // input port 5
    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE("100G"),
        .TYPE("STABLE"),
        .DEST_PORT(5),
        .ON(),
        .OFF()
    ) input_port_i_5 (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        // pkt out
        .pkt_valid(pkt_valid_in[5]),
        .port_out(port_in[5]),
        .cell_num_out(cell_num_in[5])
    );

    // input port 6
    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE("100G"),
        .TYPE("STABLE"),
        .DEST_PORT(6),
        .ON(),
        .OFF()
    ) input_port_i_6 (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        // pkt out
        .pkt_valid(pkt_valid_in[6]),
        .port_out(port_in[6]),
        .cell_num_out(cell_num_in[6])
    );

    // input port 7
    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE("100G"),
        .TYPE("STABLE"),
        .DEST_PORT(7),
        .ON(),
        .OFF()
    ) input_port_i_7 (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // start
        .start_traffic(start_traffic),
        // pkt out
        .pkt_valid(pkt_valid_in[7]),
        .port_out(port_in[7]),
        .cell_num_out(cell_num_in[7])
    );

    // // input port 8
    // input_port #(
    //     .PORT_WIDTH(PORT_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PD_CELL_NUM(PD_CELL_NUM),
    //     .PORT_RATE("100G"),
    //     .TYPE("STABLE"),
    //     .DEST_PORT(0),
    //     .ON(),
    //     .OFF()
    // ) input_port_i_8 (
    //     // clock and reset
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // start
    //     .start_traffic(start_traffic),
    //     // pkt out
    //     .pkt_valid(pkt_valid_in[8]),
    //     .port_out(port_in[8]),
    //     .cell_num_out(cell_num_in[8])
    // );

    // // input port 9
    // input_port #(
    //     .PORT_WIDTH(PORT_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PD_CELL_NUM(PD_CELL_NUM),
    //     .PORT_RATE("100G"),
    //     .TYPE("STABLE"),
    //     .DEST_PORT(1),
    //     .ON(),
    //     .OFF()
    // ) input_port_i_9 (
    //     // clock and reset
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // start
    //     .start_traffic(start_traffic),
    //     // pkt out
    //     .pkt_valid(pkt_valid_in[9]),
    //     .port_out(port_in[9]),
    //     .cell_num_out(cell_num_in[9])
    // );

    // // input port 10
    // input_port #(
    //     .PORT_WIDTH(PORT_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PD_CELL_NUM(PD_CELL_NUM),
    //     .PORT_RATE("100G"),
    //     .TYPE("STABLE"),
    //     .DEST_PORT(2),
    //     .ON(),
    //     .OFF()
    // ) input_port_i_10 (
    //     // clock and reset
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // start
    //     .start_traffic(start_traffic),
    //     // pkt out
    //     .pkt_valid(pkt_valid_in[10]),
    //     .port_out(port_in[10]),
    //     .cell_num_out(cell_num_in[10])
    // );

    // // input port 11
    // input_port #(
    //     .PORT_WIDTH(PORT_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PD_CELL_NUM(PD_CELL_NUM),
    //     .PORT_RATE("100G"),
    //     .TYPE("STABLE"),
    //     .DEST_PORT(3),
    //     .ON(),
    //     .OFF()
    // ) input_port_i_11 (
    //     // clock and reset
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // start
    //     .start_traffic(start_traffic),
    //     // pkt out
    //     .pkt_valid(pkt_valid_in[11]),
    //     .port_out(port_in[11]),
    //     .cell_num_out(cell_num_in[11])
    // );

    // // input port 12
    // input_port #(
    //     .PORT_WIDTH(PORT_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PD_CELL_NUM(PD_CELL_NUM),
    //     .PORT_RATE("100G"),
    //     .TYPE("STABLE"),
    //     .DEST_PORT(4),
    //     .ON(),
    //     .OFF()
    // ) input_port_i_12 (
    //     // clock and reset
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // start
    //     .start_traffic(start_traffic),
    //     // pkt out
    //     .pkt_valid(pkt_valid_in[12]),
    //     .port_out(port_in[12]),
    //     .cell_num_out(cell_num_in[12])
    // );

    // // input port 5
    // input_port #(
    //     .PORT_WIDTH(PORT_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PD_CELL_NUM(PD_CELL_NUM),
    //     .PORT_RATE("100G"),
    //     .TYPE("STABLE"),
    //     .DEST_PORT(5),
    //     .ON(),
    //     .OFF()
    // ) input_port_i_13 (
    //     // clock and reset
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // start
    //     .start_traffic(start_traffic),
    //     // pkt out
    //     .pkt_valid(pkt_valid_in[13]),
    //     .port_out(port_in[13]),
    //     .cell_num_out(cell_num_in[13])
    // );

    // // input port 6
    // input_port #(
    //     .PORT_WIDTH(PORT_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PD_CELL_NUM(PD_CELL_NUM),
    //     .PORT_RATE("100G"),
    //     .TYPE("STABLE"),
    //     .DEST_PORT(6),
    //     .ON(),
    //     .OFF()
    // ) input_port_i_14 (
    //     // clock and reset
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // start
    //     .start_traffic(start_traffic),
    //     // pkt out
    //     .pkt_valid(pkt_valid_in[14]),
    //     .port_out(port_in[14]),
    //     .cell_num_out(cell_num_in[14])
    // );

    // // input port 15
    // input_port #(
    //     .PORT_WIDTH(PORT_WIDTH),
    //     .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
    //     .PD_CELL_NUM(PD_CELL_NUM),
    //     .PORT_RATE("100G"),
    //     .TYPE("STABLE"),
    //     .DEST_PORT(7),
    //     .ON(),
    //     .OFF()
    // ) input_port_i_15 (
    //     // clock and reset
    //     .clk(clk),
    //     .rst_n(rst_n),
    //     // start
    //     .start_traffic(start_traffic),
    //     // pkt out
    //     .pkt_valid(pkt_valid_in[15]),
    //     .port_out(port_in[15]),
    //     .cell_num_out(cell_num_in[15])
    // );

    genvar i;
    generate
        for (i = 0; i < MAX_PORT_NUM; i++) begin
            fwft_fifo #(
                .DATA_WIDTH(CELL_NUM_WIDTH + PORT_WIDTH),
                .DEPTH(16),
                .TYPE("distributed")
            ) pkt_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata({port_in[i], cell_num_in[i]}),
                .wdata_valid(pkt_valid_in[i]),
                .wdata_rd(),
                .rdata({port[i], cell_num[i]}),
                .rdata_valid(pkt_valid[i]),
                .rdata_rd(next_pkt[i])
            );
        end
    endgenerate

    // sched input pkt
    reg [3:0] next_gnt;
    reg [3:0] current_gnt;
    reg [3:0] last_gnt;
    reg found;
    reg last_tx_done;
    integer turn;

    reg [PORT_WIDTH-1:0] port_out_reg;
    reg [CELL_NUM_WIDTH-1:0] cell_num_out_reg;
    reg pkt_valid_out_reg;
    reg next_pkt_reg;

    assign port_out = port_out_reg;
    assign cell_num_out = cell_num_out_reg;
    assign pkt_valid_out = pkt_valid_out_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            pkt_valid_out_reg <= 0;
        end
        else begin
            if (next_pkt_reg) begin
                if (found) begin
                    pkt_valid_out_reg <= 1;
                    port_out_reg <= port[next_gnt];
                    cell_num_out_reg <= cell_num[next_gnt];
                end
                else begin
                    pkt_valid_out_reg <= 0;
                end
            end
        end
    end

    always @(*) begin
        if (~pkt_valid_out_reg) begin
            next_pkt_reg = 1;
        end
        else begin
            next_pkt_reg = next_pkt_out;
        end
    end

    integer j;
    always @(*) begin
        next_gnt = 0;
        found = 0;

        if (last_tx_done) begin
            for (j = 0; j < MAX_PORT_NUM; j++) begin
                turn = (last_gnt + j + 1) % MAX_PORT_NUM;
                if (pkt_valid[turn]) begin
                    found = 1;
                    next_gnt = turn;
                    break;
                end
            end
        end
        else begin
            found = 1;
            next_gnt = current_gnt;
        end
    end

    always @(*) begin
        for (j = 0; j < MAX_PORT_NUM; j++) begin
            if (~pkt_valid[j]) begin
                next_pkt[j] = 1;
            end
            else begin
                next_pkt[j] = (j == next_gnt) && next_pkt_reg;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            last_gnt <= MAX_PORT_NUM-1;
            current_gnt <= 0;
            last_tx_done <= 1;
            cell_valid_out <= 0;
        end
        else begin
            cell_valid_out <= 1;
            if (found) begin
                current_gnt <= next_gnt;
                last_tx_done <= 0;
                if (next_pkt_reg) begin
                    last_gnt <= next_gnt;
                    last_tx_done <= 1;
                end
            end
        end
    end

endmodule
