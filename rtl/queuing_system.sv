`timescale 1ns / 1ps

module queuing_system #(
    parameter PD_WIDTH = 128,
    parameter GLOBAL_PD_FIFO_DEPTH = 1 << 10,
    parameter PREFETCH_PD_FIFO_DEPTH = 1 << 2,
    parameter PORT_NUM = 4,
    parameter PORT_WIDTH = 4,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    input [PORT_WIDTH-1:0] pd_port,
    output pd_global_queue_rd [0:PORT_NUM-1],
    // PD out
    output [PD_WIDTH-1:0] pd_out,
    output pd_valid_out,
    input pd_rd_out,
    input [$clog2(PREFETCH_PD_FIFO_DEPTH):0] pd_prefetch_queue_free_slots [0:PORT_NUM-1],
    // debug
    output [PD_WIDTH-1:0] d_pd_l1_0,
    output d_pd_l1_valid_0,
    output [PD_WIDTH-1:0] d_pd_l1_1,
    output d_pd_l1_valid_1,
    output d_port_l1_0,
    output d_port_l1_1
    );

    reg [PD_WIDTH-1:0] pd_in_array [0:PORT_NUM-1];
    reg pd_valid_in_array [0:PORT_NUM-1];

    wire [PD_WIDTH-1:0] pd_out_array [0:PORT_NUM-1];
    wire pd_valid_out_array [0:PORT_NUM-1];
    wire pd_rd_array [0:PORT_NUM-1];

    wire [PD_WIDTH-1:0] pd_l1_0;
    wire pd_l1_valid_0;
    wire pd_l1_rd_0;
    wire port_l1_0;
    wire [PD_WIDTH-1:0] pd_l1_1;
    wire pd_l1_valid_1;
    wire pd_l1_rd_1;
    wire port_l1_1;

    // debug
    assign d_pd_l1_0 = pd_l1_0;
    assign d_pd_l1_valid_0 = pd_l1_valid_0;
    assign d_pd_l1_1 = pd_l1_1;
    assign d_pd_l1_valid_1 = pd_l1_valid_1;
    assign d_port_l1_0 = port_l1_0;
    assign d_port_l1_1 = port_l1_1;

    integer j;
    always @(*) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if (j == pd_port) begin
                pd_in_array[j] = pd_in;
                pd_valid_in_array[j] = pd_valid_in;
            end
            else begin
                pd_in_array[j] = 0;
                pd_valid_in_array[j] = 0;
            end
        end
    end

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin: pd_global_queue_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(PREFETCH_PD_FIFO_DEPTH)
            ) fwft_fifo_global_pd_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata_valid(pd_valid_in_array[i]),
                .wdata(pd_in_array[i]),
                .wdata_rd(pd_global_queue_rd[i]),
                .rdata_valid(pd_valid_out_array[i]),
                .rdata(pd_out_array[i]),
                .rdata_rd(pd_rd_array[i])
            );
        end
    endgenerate

    generate
        if (PORT_NUM == 4) begin
            // level 1
            pd_arbitrator #(
                .PD_WIDTH(PD_WIDTH),
                .LEVEL(1),
                .PREFETCH_PD_ADDR_WIDTH($clog2(PREFETCH_PD_FIFO_DEPTH)),
                .TCQ(TCQ)
            ) pd_arbitrator_l1_0_i (
                .clk(clk),
                .rst_n(rst_n),
                .pd_in_0(pd_out_array[0]),
                .pd_valid_in_0(pd_valid_out_array[0]),
                .pd_rd_in_0(pd_rd_array[0]),
                .pd_in_1(pd_out_array[1]),
                .pd_valid_in_1(pd_valid_out_array[1]),
                .pd_rd_in_1(pd_rd_array[1]),
                .pd_out(pd_l1_0),
                .pd_valid_out(pd_l1_valid_0),
                .pd_rd_out(pd_l1_rd_0),
                .port_sched(port_l1_0),
                .pd_prefetch_queue_free_slots_0(pd_prefetch_queue_free_slots[0]),
                .pd_prefetch_queue_free_slots_1(pd_prefetch_queue_free_slots[1])
            );

            pd_arbitrator #(
                .PD_WIDTH(PD_WIDTH),
                .LEVEL(1),
                .PREFETCH_PD_ADDR_WIDTH($clog2(PREFETCH_PD_FIFO_DEPTH)),
                .TCQ(TCQ)
            ) pd_arbitrator_l1_1_i (
                .clk(clk),
                .rst_n(rst_n),
                .pd_in_0(pd_out_array[2]),
                .pd_valid_in_0(pd_valid_out_array[2]),
                .pd_rd_in_0(pd_rd_array[2]),
                .pd_in_1(pd_out_array[3]),
                .pd_valid_in_1(pd_valid_out_array[3]),
                .pd_rd_in_1(pd_rd_array[3]),
                .pd_out(pd_l1_1),
                .pd_valid_out(pd_l1_valid_1),
                .pd_rd_out(pd_l1_rd_1),
                .port_sched(port_l1_1),
                .pd_prefetch_queue_free_slots_0(pd_prefetch_queue_free_slots[2]),
                .pd_prefetch_queue_free_slots_1(pd_prefetch_queue_free_slots[3])
            );

            // level 0
            pd_arbitrator #(
                .PD_WIDTH(PD_WIDTH),
                .LEVEL(0),
                .PREFETCH_PD_ADDR_WIDTH($clog2(PREFETCH_PD_FIFO_DEPTH)),
                .TCQ(TCQ)
            ) pd_arbitrator_l0_0_i (
                .clk(clk),
                .rst_n(rst_n),
                .pd_in_0(pd_l1_0),
                .pd_valid_in_0(pd_l1_valid_0),
                .pd_rd_in_0(pd_l1_rd_0),
                .pd_in_1(pd_l1_1),
                .pd_valid_in_1(pd_l1_valid_1),
                .pd_rd_in_1(pd_l1_rd_1),
                .pd_out(pd_out),
                .pd_valid_out(pd_valid_out),
                .pd_rd_out(pd_rd_out),
                .pd_prefetch_queue_free_slots_0(pd_prefetch_queue_free_slots[port_l1_0]),
                .pd_prefetch_queue_free_slots_1(pd_prefetch_queue_free_slots[port_l1_1 + 2])
            );
        end
    endgenerate

endmodule
