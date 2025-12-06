`timescale 1ns / 1ps

module queue_manager #(
    parameter PD_WIDTH = 40,
    parameter PORT_NUM = 8,
    parameter PORT_WIDTH = 3,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter DRAM_BUCKET_ADDR_WIDTH = 18,
    parameter WBUFFER_ADDR_WIDTH = 6,
    parameter PREFETCH_ADDR_WIDTH = 9,
    parameter DRAM_VOQ_FIFO_DEPTH = 65536,
    parameter SRAM_VOQ_FIFO_DEPTH = 2048,
    parameter PACKED_PD_NUM = 10,
    parameter PD_CELL_NUM = 3,
    parameter PACKED_CELL_NUM = 30,
    parameter VOQ_DEPTH_WIDTH = 20,
    parameter MAX_DRAM_VOQ_DEPTH = 1 << 14, // 64K buckets
    parameter TCQ = 1
) (
    // debug 
    output d_decrease_egress_queue_credit [0:PORT_NUM-1],
    output d_decrease_dram_voq_credit [0:PORT_NUM-1],
    output [PREFETCH_ADDR_WIDTH:0] d_egress_queue_balance [0:PORT_NUM-1],
    output [$clog2(MAX_DRAM_VOQ_DEPTH):0] d_dram_voq_balance [0:PORT_NUM-1],
    output [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] d_sram_voq_depth [0:PORT_NUM-1],
    output reg d_sram_to_dram_rd [0:PORT_NUM-1],
    output reg d_port_tx_rd [0:PORT_NUM-1],
    output reg d_sram_voq_rd [0:PORT_NUM-1],
    output reg d_sram_voq_valid [0:PORT_NUM-1],
    // clock and reset
    input clk,
    input rst_n,
    // sram enqueue
    input sram_enqueue,
    input [PORT_WIDTH-1:0] sram_enqueue_port,
    input [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num,
    input [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer,
    // dram enqueue
    input dram_enqueue,
    input [PORT_WIDTH-1:0] dram_enqueue_port,
    input [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    // sram to dram dequeue
    output sram_to_dram_dequeue,
    output [PD_WIDTH-1:0] pd_to_dram,
    input pd_to_dram_rd,
    // port tx dequeue
    output port_tx_dequeue,
    output [PD_WIDTH-1:0] pd_to_tx,
    input pd_to_tx_rd,
    // credit
    input increase_egress_queue_credit [0:PORT_NUM-1],
    input increase_dram_voq_credit [0:PORT_NUM-1],
    // voq state
    input voq_state [0:PORT_NUM-1],
    input [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
);

    // start signal
    wire sram_queue_manager_running;
    wire dram_queue_manager_running;
    wire sram_to_dram_credit_scheduler_running;
    wire port_tx_credit_scheduler_running;

    // sram voq pd out
    wire [PD_WIDTH-1:0] sram_voq_pd [0:PORT_NUM-1];
    wire sram_voq_pd_valid [0:PORT_NUM-1];
    wire sram_voq_pd_to_dram_rd [0:PORT_NUM-1];
    wire sram_voq_pd_to_tx_rd [0:PORT_NUM-1];
    reg sram_voq_pd_rd [0:PORT_NUM-1];

    // dram voq pd out
    wire [PD_WIDTH-1:0] dram_voq_pd [0:PORT_NUM-1];
    wire dram_voq_pd_valid [0:PORT_NUM-1];
    wire dram_voq_pd_rd [0:PORT_NUM-1];

    wire [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] sram_voq_depth [0:PORT_NUM-1];

    // debug
    assign d_sram_voq_depth = sram_voq_depth;

    integer i;

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            d_port_tx_rd[i] = sram_voq_pd_to_tx_rd[i];
            d_sram_to_dram_rd[i] = sram_voq_pd_to_dram_rd[i];
            d_sram_voq_rd[i] = sram_voq_pd_rd[i];
            d_sram_voq_valid[i] = sram_voq_pd_valid[i];
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ sram_queue_manager_running &
                dram_queue_manager_running &
                sram_to_dram_credit_scheduler_running &
                port_tx_credit_scheduler_running;
        end
    end

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            sram_voq_pd_rd[i] = sram_voq_pd_to_dram_rd[i] || sram_voq_pd_to_tx_rd[i];
        end
    end

    sram_queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_queue_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram enqueue
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // sram dequeue
        .sram_voq_pd_valid_out(sram_voq_pd_valid),
        .sram_voq_pd_out(sram_voq_pd),
        .sram_voq_pd_rd_out(sram_voq_pd_rd),
        // voq len
        .sram_voq_depth(sram_voq_depth),
        // start signal
        .running(sram_queue_manager_running)
    );

    dram_queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .TCQ(TCQ)
    ) dram_queue_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        // dram dequeue
        .dram_voq_pd_valid_out(dram_voq_pd_valid),
        .dram_voq_pd_out(dram_voq_pd),
        .dram_voq_pd_rd_out(dram_voq_pd_rd),
        // start signal
        .running(dram_queue_manager_running)
    );

    sram_to_dram_credit_scheduler #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .MAX_DRAM_VOQ_DEPTH(MAX_DRAM_VOQ_DEPTH),
        .TCQ(TCQ)
    ) sram_to_dram_credit_scheduler_i (
        // debug
        .d_decrease_dram_voq_credit(d_decrease_dram_voq_credit),
        .d_dram_voq_balance(d_dram_voq_balance),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(sram_voq_pd),
        .pd_valid_in(sram_voq_pd_valid),
        .sram_voq_depth(sram_voq_depth),
        .pd_rd_in(sram_voq_pd_to_dram_rd),
        // pd out
        .sram_to_dram_pd(pd_to_dram),
        .sram_to_dram_pd_valid(sram_to_dram_dequeue),
        .sram_to_dram_pd_rd(pd_to_dram_rd),
        // credit
        .increase_dram_voq_credit(increase_dram_voq_credit),
        // voq state
        .voq_state(voq_state),
        // start signal
        .running(sram_to_dram_credit_scheduler_running)
    );

    port_tx_credit_scheduler #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) port_tx_credit_scheduler_i (
        // debug
        .d_decrease_egress_queue_credit(d_decrease_egress_queue_credit),
        .d_egress_queue_balance(d_egress_queue_balance),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .sram_voq_pd_in(sram_voq_pd),
        .sram_voq_pd_valid_in(sram_voq_pd_valid),
        .sram_voq_pd_rd_in(sram_voq_pd_to_tx_rd),
        .dram_voq_pd_in(dram_voq_pd),
        .dram_voq_pd_valid_in(dram_voq_pd_valid),
        .dram_voq_pd_rd_in(dram_voq_pd_rd),
        // pd out
        .port_tx_pd(pd_to_tx),
        .port_tx_pd_valid(port_tx_dequeue),
        .port_tx_pd_rd(pd_to_tx_rd),
        // credit
        .increase_egress_queue_credit(increase_egress_queue_credit),
        // queue state
        .voq_state(voq_state),
        .dram_voq_len(dram_voq_len),
        // start signal
        .running(port_tx_credit_scheduler_running)
    );

endmodule