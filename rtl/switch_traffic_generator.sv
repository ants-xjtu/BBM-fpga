`timescale 1ns / 1ps

module switch_traffic_generator #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter PORT_WIDTH = 3,
    parameter PORT_NUM = 8,
    parameter CELL_NUM_WIDTH = 5,
    parameter PD_CELL_NUM = 3
)(
    // debug
    output d_pkt_valid [0:PORT_NUM-1],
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

    wire pkt_valid_in [0:PORT_NUM-1];
    wire [PORT_WIDTH-1:0] port_in [0:PORT_NUM-1];
    wire [CELL_NUM_WIDTH-1:0] cell_num_in [0:PORT_NUM-1];

    wire pkt_valid [0:PORT_NUM-1];
    wire [PORT_WIDTH-1:0] port [0:PORT_NUM-1];
    wire [CELL_NUM_WIDTH-1:0] cell_num [0:PORT_NUM-1];
    reg next_pkt [0:PORT_NUM-1];

    always @(posedge clk) begin
        if (~rst_n) begin
            cell_out <= 100;
        end
        else begin
            cell_out[31:0] <= cell_out[31:0] + 1;
        end
    end

    assign d_pkt_valid = pkt_valid;

    // input port 0
    input_port #(
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PORT_RATE("200G"),
        .TYPE("ON-OFF"),
        .DEST_PORT(0),
        .ON(156),
        .OFF(156)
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
        .PORT_RATE("200G"),
        .TYPE("ON-OFF"),
        .DEST_PORT(1),
        .ON(156),
        .OFF(156)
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
        .PORT_RATE("200G"),
        .TYPE("ON-OFF"),
        .DEST_PORT(2),
        .ON(156),
        .OFF(156)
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
        .PORT_RATE("200G"),
        .TYPE("ON-OFF"),
        .DEST_PORT(3),
        .ON(156),
        .OFF(156)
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

    // input port 4 is disabled for this scenario
    assign pkt_valid_in[4] = 1'b0;
    assign port_in[4] = '0;
    assign cell_num_in[4] = '0;

    // input port 5 is disabled for this scenario
    assign pkt_valid_in[5] = 1'b0;
    assign port_in[5] = '0;
    assign cell_num_in[5] = '0;

    // input port 6 is disabled for this scenario
    assign pkt_valid_in[6] = 1'b0;
    assign port_in[6] = '0;
    assign cell_num_in[6] = '0;

    // input port 7 is disabled for this scenario
    assign pkt_valid_in[7] = 1'b0;
    assign port_in[7] = '0;
    assign cell_num_in[7] = '0;

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin
            fwft_fifo #(
                .DATA_WIDTH(CELL_NUM_WIDTH + PORT_WIDTH),
                .DEPTH(PORT_NUM),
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
    // Match the enabled input_port instances: inputs 0, 1, 2 and 3.
    localparam [PORT_NUM-1:0] RANDOM_PORT_MASK = 8'b0000_1111;
    localparam integer RANDOM_PORT_COUNT = $countones(RANDOM_PORT_MASK);
    localparam [22:0] RANDOM_SEED = 23'h123456;

    reg [PORT_WIDTH-1:0] next_gnt;
    reg [PORT_WIDTH-1:0] current_gnt;
    reg found;
    // A completed descriptor transfer permits a new selection.
    reg last_tx_done;
    integer turn;

    wire next_pkt_reg;
    wire arb_fire = found && next_pkt_reg;
    wire [22:0] random_state;

    // prbs does not use rst_n internally; reload explicitly during reset.
    prbs #(
        .PRBS_WIDTH(23),
        .POLY_TAP0(18),
        .POLY_TAP1(23),
        .SEED(RANDOM_SEED)
    ) input_sched_prbs_i (
        .clk(clk),
        .rst_n(rst_n),
        .prbs_seed(RANDOM_SEED),
        .prbs_load_seed(!rst_n),
        .prbs_en(rst_n && arb_fire),
        .prbs_out(random_state)
    );

    // Select an enabled-port index before mapping to its physical number.
    // Randomizing over all PORT_NUM positions would bias sparse inputs.
    wire [31:0] random_scaled =
        {16'b0, random_state[22:7]} * RANDOM_PORT_COUNT;
    wire [15:0] random_index = random_scaled[31:16];
    reg [PORT_WIDTH-1:0] random_start;
    integer map_port;
    integer active_index;

    always @(*) begin
        random_start = 0;
        active_index = 0;
        for (map_port = 0; map_port < PORT_NUM; map_port = map_port + 1) begin
            if (RANDOM_PORT_MASK[map_port]) begin
                if (active_index == random_index) begin
                    random_start = map_port;
                end
                active_index = active_index + 1;
            end
        end
    end

    fwft_fifo #(
        .DATA_WIDTH(CELL_NUM_WIDTH + PORT_WIDTH),
        .DEPTH(2),
        .TYPE("distributed")
    ) pkt_skid_buffer_i (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({port[next_gnt], cell_num[next_gnt]}),
        .wdata_valid(found),
        .wdata_rd(next_pkt_reg),
        .rdata({port_out, cell_num_out}),
        .rdata_valid(pkt_valid_out),
        .rdata_rd(next_pkt_out)
    );

    integer j;
    always @(*) begin
        next_gnt = 0;
        found = 0;
        turn = 0;

        if (last_tx_done) begin
            for (j = 0; j < PORT_NUM; j++) begin
                turn = (random_start + j) % PORT_NUM;
                if (!found && RANDOM_PORT_MASK[turn] && pkt_valid[turn]) begin
                    found = 1;
                    next_gnt = turn;
                end
            end
        end
        else begin
            // Keep the candidate stable until the skid FIFO accepts it.
            found = 1;
            next_gnt = current_gnt;
        end
    end

    integer pop_port;
    always @(*) begin
        for (pop_port = 0; pop_port < PORT_NUM; pop_port++) begin
            if (~pkt_valid[pop_port]) begin
                next_pkt[pop_port] = 1;
            end
            else begin
                next_pkt[pop_port] = (pop_port == next_gnt) && arb_fire;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            current_gnt <= 0;
            last_tx_done <= 1;
            cell_valid_out <= 0;
        end
        else begin
            cell_valid_out <= 1;
            if (found) begin
                current_gnt <= next_gnt;
                last_tx_done <= next_pkt_reg;
            end
        end
    end

endmodule
