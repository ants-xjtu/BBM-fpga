`timescale 1ns / 1ps

module buffer_location_tb;

    localparam CELL_DATA_WIDTH = 32;
    localparam SRAM_ADDR_WIDTH = 4;
    localparam CELL_NUM_WIDTH = 3;
    localparam PORT_WIDTH = 1;
    localparam PORT_NUM = 2;
    localparam RANK_WIDTH = 8;
    localparam WBUFFER_ADDR_WIDTH = 3;
    localparam VOQ_DEPTH_WIDTH = 5;
    localparam TCQ = 1;

    reg clk = 0;
    reg rst_n = 0;
    reg [PORT_WIDTH-1:0] port_in = 0;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in = 2;
    reg pkt_valid = 0;
    wire next_pkt;
    wire pkt_drop;
    reg [CELL_DATA_WIDTH-1:0] cell_in = 0;
    reg cell_valid_in = 0;
    wire cell_rd;
    wire sram_write_en;
    wire sram_enqueue;
    wire [PORT_WIDTH-1:0] sram_enqueue_port;
    wire [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num;
    wire [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;
    reg [SRAM_ADDR_WIDTH-1:0] sram_write_addr = 0;
    wire dram_write_en;
    wire [CELL_DATA_WIDTH-1:0] cell_write;
    wire [PORT_WIDTH-1:0] cell_port;
    reg admission_grant_map [0:PORT_NUM-1];
    reg voq_state [0:PORT_NUM-1];
    reg [VOQ_DEPTH_WIDTH-1:0] voq_len [0:PORT_NUM-1];
    reg [RANK_WIDTH-1:0] step [0:PORT_NUM-1];
    reg [RANK_WIDTH-1:0] min_rank = 0;
    reg [RANK_WIDTH-1:0] median_rank = {RANK_WIDTH{1'b1}};
    wire [RANK_WIDTH-1:0] current_rank;
    reg [WBUFFER_ADDR_WIDTH:0] wbuffer_usage = 0;
    wire running;

    integer i;

    always #5 clk = ~clk;

    buffer_location #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .TCQ(TCQ),
        .RANK_WIDTH(RANK_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PD_CELL_NUM(1),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .port_in(port_in),
        .cell_num_in(cell_num_in),
        .pkt_valid(pkt_valid),
        .next_pkt(next_pkt),
        .pkt_drop(pkt_drop),
        .cell_in(cell_in),
        .cell_valid_in(cell_valid_in),
        .cell_rd(cell_rd),
        .sram_write_en(sram_write_en),
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        .sram_write_addr(sram_write_addr),
        .dram_write_en(dram_write_en),
        .cell_write(cell_write),
        .cell_port(cell_port),
        .admission_grant_map(admission_grant_map),
        .voq_state(voq_state),
        .voq_len(voq_len),
        .step(step),
        .min_rank(min_rank),
        .median_rank(median_rank),
        .current_rank(current_rank),
        .wbuffer_usage(wbuffer_usage),
        .running(running)
    );

    initial begin
        for (i = 0; i < PORT_NUM; i = i + 1) begin
            admission_grant_map[i] = 1'b1;
            voq_state[i] = 1'b1;
            voq_len[i] = 1;
            step[i] = 8'd7;
        end

        repeat (2) @(posedge clk);
        @(negedge clk);
        rst_n = 1;

        @(negedge clk);
        port_in = 1;
        pkt_valid = 1;

        @(negedge clk);
        pkt_valid = 0;

        @(posedge clk);
        #2;
        if (dut.rank[1] !== 8'd7) begin
            $fatal(1, "rank did not increase before VOQ became empty: %0d", dut.rank[1]);
        end

        voq_len[1] = 0;
        @(posedge clk);
        #2;
        if (dut.rank[1] !== 0) begin
            $fatal(1, "rank was not cleared when VOQ became empty: %0d", dut.rank[1]);
        end

        $display("PASS: empty VOQ clears its BBM rank");
        $finish;
    end

endmodule
