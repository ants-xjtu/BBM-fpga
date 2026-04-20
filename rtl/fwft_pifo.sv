module fwft_pifo #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH = 8,
    parameter BATCH = 1,
    parameter RANK_WIDTH = 16
)(
    output d_pop,
    output d_pop_valid,
    output [DATA_WIDTH-1:0] d_pop_data,
    output [RANK_WIDTH-1:0] d_pop_rank,
    input clk,
    input rst_n,
    output [DATA_WIDTH - 1 : 0] rdata,
    output [RANK_WIDTH - 1 : 0] rrank,
    output rdata_valid,
    input rdata_rd,
    input [DATA_WIDTH - 1 : 0] wdata,
    input [RANK_WIDTH - 1 : 0] wrank,
    input wdata_valid,
    output [RANK_WIDTH - 1 : 0] current_rank_median
    );

    localparam NUMPIFO = DEPTH / BATCH;
    localparam BITDATA = DATA_WIDTH;

    initial begin
        if (DEPTH % BATCH != 0) begin
            $error("fwft_pifo DEPTH (%0d) must be divisible by BATCH (%0d)", DEPTH, BATCH);
            $fatal;
        end

        if (NUMPIFO == 0) begin
            $error("fwft_pifo requires DEPTH / BATCH to be greater than zero");
            $fatal;
        end
    end

    wire wdata_rd;
    wire pop;
    wire pop_valid;
    wire [BITDATA-1 : 0] pop_data;
    wire [RANK_WIDTH-1 : 0] pop_rank;

    assign d_pop = pop;
    assign d_pop_valid = pop_valid;
    assign d_pop_data = pop_data;
    assign d_pop_rank = pop_rank;

    fwft_fifo #(
        .DATA_WIDTH(DATA_WIDTH + RANK_WIDTH),
        .DEPTH(2),
        .TYPE("distributed")
    ) rdata_skid_buffer (
        .clk(clk),
        .rst_n(rst_n),
        .wdata({pop_data, pop_rank}),
        .wdata_valid(pop_valid),
        .wdata_rd(wdata_rd),
        .rdata({rdata, rrank}),
        .rdata_valid(rdata_valid),
        .rdata_rd(rdata_rd)
    );
    
    reg [2:0] pop_interval_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pop_interval_cnt <= 3'd0;
        end else begin
            if (pop_interval_cnt == 3'd1) begin
                if (wdata_rd) begin
                    pop_interval_cnt <= 3'd0;
                end
            end else begin
                pop_interval_cnt <= pop_interval_cnt + 1;
            end
        end
    end
    
    assign pop = (pop_interval_cnt == 3'd1) && wdata_rd;

    pifo #(
        .NUMPIFO(NUMPIFO),
        .BITPORT(1),
        .BITPRIO(RANK_WIDTH),
        .BITDATA(BITDATA)
    ) pifo_i (
        .clk(clk),
        .rst(~rst_n),
        .pop_0(pop),
        .oprt_0(1'b0),
        .ovld_0(pop_valid),
        .opri_0(pop_rank),
        .odout_0(pop_data),
        .push_1(wdata_valid),
        .uprt_1(1'b0),
        .upri_1(wrank),
        .udin_1(wdata),
        .pf_prio_median(current_rank_median)
    );


endmodule