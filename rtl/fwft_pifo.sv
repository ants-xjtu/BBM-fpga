module fwft_pifo #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH = 8,
    parameter BATCH = 16,
    parameter RANK_WIDTH = 16
)(
    input clk,
    input rst_n,
    output [DATA_WIDTH - 1 : 0] rdata,
    output reg [RANK_WIDTH - 1 : 0] rrank,
    output rdata_valid,
    input rdata_rd,
    input [DATA_WIDTH - 1 : 0] wdata,
    input [RANK_WIDTH - 1 : 0] wrank,
    input wdata_valid,
    output [RANK_WIDTH - 1 : 0] current_rank_median
    );

    localparam NUMPIFO = (DEPTH + BATCH - 1) / BATCH;
    localparam BITDATA = BATCH * DATA_WIDTH;


    // batch wdata (cells of a packet, with same priority) to fill into PIFO

    // once buffered_rdy = 1, fill (buffered_rank, buffered_wdata) into PIFO

    reg [$clog2(BITDATA) : 0] cnt_in;
    reg buffered_rdy;
    reg [BITDATA - 1 : 0] buffered_wdata;
    reg [RANK_WIDTH - 1 : 0] buffered_rank;

    always @(posedge clk) begin
        if(~rst_n) begin
            cnt_in <= 0;
            buffered_rdy <= 0;
            buffered_rank <= 0;
        end
        else begin
            buffered_rdy <= 0;
            if (wdata_valid) begin
                if (cnt_in == (BATCH - 1) * DATA_WIDTH) begin
                    cnt_in <= 0;
                    buffered_rdy <= 1;
                end
                else begin
                    cnt_in <= cnt_in + DATA_WIDTH;
                end

                buffered_wdata[cnt_in +: DATA_WIDTH] <= wdata;

                if (cnt_in == 0) begin
                    buffered_rank <= wrank;
                end
            end
        end
    end

    // scheduling 1 pop attempt every 4 clks, once out-buffer available 

    wire pop_valid;
    wire [BITDATA - 1 : 0] pop_data;
    wire [RANK_WIDTH - 1 : 0] pop_rank;

    reg [$clog2(BITDATA) + 2 : 0] cnt_head;
    reg [$clog2(BITDATA) + 2 : 0] cnt_tail;
    reg [BITDATA + BITDATA - 1 : 0] prefetch;
    reg [BITDATA + BITDATA - 1 : 0] prefetch_valid;

    reg pop;
    reg [2:0] pop_cnt;

    reg [$clog2(BITDATA) + 2 : 0] cnt_head_next;
    reg [$clog2(BITDATA) + 2 : 0] cnt_tail_next;

    always @(*) begin
        cnt_head_next = cnt_head;
        cnt_tail_next = cnt_tail;
        if (rdata_rd && rdata_valid) begin
            cnt_head_next = cnt_head + DATA_WIDTH;
            if (cnt_head == BITDATA + BITDATA - DATA_WIDTH) begin
                cnt_head_next = 0;
            end
        end

        if (pop_valid) begin
            if (cnt_tail == 0) begin
                cnt_tail_next = BITDATA;
            end
            else begin
                cnt_tail_next = 0;
            end
        end
    end

    assign rdata_valid = prefetch_valid[cnt_head];
    assign rdata = prefetch[cnt_head +: DATA_WIDTH];

    integer i;

    always @(posedge clk) begin
        if (~rst_n) begin
            pop <= 'b0;
            pop_cnt <= 'b0;
            cnt_head <= 'b0;
            cnt_tail <= 'b0;
            prefetch <= 'b0;
            prefetch_valid <= 'b0;
        end
        else begin
            cnt_tail <= cnt_tail_next;
            cnt_head <= cnt_head_next;

            pop <= 0;
            if (pop_cnt == 3) begin
                if (~prefetch_valid[cnt_tail + (BATCH - 1) * DATA_WIDTH]) begin
                    pop <= 1;
                    pop_cnt <= 0;
                end
            end
            else begin
                pop_cnt <= pop_cnt + 1;
            end

            if (pop_valid) begin
                prefetch[cnt_tail +: BITDATA] <= pop_data;
                rrank <= pop_rank;
                for (i = 0; i < BATCH; i++) begin
                    prefetch_valid[cnt_tail + i * DATA_WIDTH] <= 1;
                end
            end

            if (rdata_rd && rdata_valid) begin
                prefetch_valid[cnt_head] <= 0;
            end
        end
    end

    pifo #(.NUMPIFO(NUMPIFO), .BITPORT(1), .BITPRIO(RANK_WIDTH), .BITDATA(BITDATA)) pifo_i (
        .clk(clk),
        .rst(~rst_n),
        .pop_0(pop),
        .oprt_0(0),
        .ovld_0(pop_valid),
        .opri_0(pop_rank),
        .odout_0(pop_data),
        .push_1(buffered_rdy),
        .uprt_1(0),
        .upri_1(buffered_rank),
        .udin_1(buffered_wdata),
        .pf_prio_median(current_rank_median)
    );


endmodule