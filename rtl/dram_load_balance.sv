`timescale 1ns / 1ps

module dram_load_balance #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter TXN_DATA_WIDTH = 4096,
    parameter HBM_DATA_WIDTH = 256,
    parameter AXI_PORT_WIDTH = 4,
    parameter AXI_PORT_NUM = 8,
    parameter BURST_LENGTH = 4,
    parameter HBM_ADDR_WIDTH_PER_AXI_PORT = 23,
    parameter DRAM_BUCKET_ADDR_WIDTH = 14,
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1,
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + BURST_LENGTH + 1,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // data read from wbuffer
    input [CELL_DATA_WIDTH-1:0] wdata_in,
    input wdata_valid_in,
    output reg wdata_rd_in,
    // data write to dram
    output [HBM_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1],
    output wdata_last_out [0:AXI_PORT_NUM-1],
    output wdata_valid_out [0:AXI_PORT_NUM-1],
    input wdata_rd_out [0:AXI_PORT_NUM-1],
    // req from scheduler
    input [REQ_WIDTH-1:0] req_in,
    input req_valid_in,
    output reg req_rd_in,
    // req to dram
    output [AXI_REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1],
    output req_valid_out [0:AXI_PORT_NUM-1],
    input req_rd_out [0:AXI_PORT_NUM-1],
    // data read to port
    output reg [CELL_DATA_WIDTH-1:0] rdata_out,
    output reg rdata_valid_out,
    input rdata_rd_out,
    // data read from dram
    input [HBM_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1],
    input rdata_last_in [0:AXI_PORT_NUM-1],
    input rdata_valid_in [0:AXI_PORT_NUM-1],
    output rdata_rd_in [0:AXI_PORT_NUM-1],
    // start signal
    output reg running
);

    localparam PORT_SEL_WIDTH = (AXI_PORT_NUM <= 1) ? 1 : $clog2(AXI_PORT_NUM);
    localparam CELL_BEAT_NUM = CELL_DATA_WIDTH / HBM_DATA_WIDTH;
    localparam CELL_BEAT_IDX_WIDTH = (CELL_BEAT_NUM <= 1) ? 1 : $clog2(CELL_BEAT_NUM);
    localparam BEAT_FIFO_WIDTH = HBM_DATA_WIDTH + 1;
    localparam BEAT_FIFO_DEPTH = 32;
    localparam BEAT_FIFO_COUNT_WIDTH = $clog2(BEAT_FIFO_DEPTH + 1);

    wire [BURST_LENGTH-1:0] burst_len = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;
    wire [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] req_dram_addr;
    wire req_type;
    wire [AXI_REQ_WIDTH-1:0] req_local;
    reg [PORT_SEL_WIDTH-1:0] req_cnt;
    reg [PORT_SEL_WIDTH-1:0] wdata_cnt;
    reg [PORT_SEL_WIDTH-1:0] rdata_cnt;
    wire [PORT_SEL_WIDTH-1:0] req_port_sel;
    wire [PORT_SEL_WIDTH-1:0] wdata_port_sel;
    wire [PORT_SEL_WIDTH-1:0] rdata_port_sel;

    wire req_fifo_wr_ready [0:AXI_PORT_NUM-1];

    wire [HBM_DATA_WIDTH-1:0] wbeat_fifo_rdata [0:AXI_PORT_NUM-1];
    wire wbeat_fifo_rlast [0:AXI_PORT_NUM-1];
    wire wbeat_fifo_rvalid [0:AXI_PORT_NUM-1];
    wire wbeat_fifo_wr_ready [0:AXI_PORT_NUM-1];
    wire [HBM_DATA_WIDTH-1:0] rbeat_fifo_rdata [0:AXI_PORT_NUM-1];
    wire rbeat_fifo_rlast [0:AXI_PORT_NUM-1];
    wire rbeat_fifo_rvalid [0:AXI_PORT_NUM-1];

    reg req_wr_en [0:AXI_PORT_NUM-1];
    reg wbeat_wr_en [0:AXI_PORT_NUM-1];
    reg rbeat_rd [0:AXI_PORT_NUM-1];

    reg [HBM_DATA_WIDTH-1:0] write_cell_reg [0:CELL_BEAT_NUM-1];
    reg [HBM_DATA_WIDTH-1:0] read_cell_reg [0:CELL_BEAT_NUM-1];
    reg write_busy;
    reg read_busy;
    reg [CELL_BEAT_IDX_WIDTH-1:0] write_beat_idx;
    reg [CELL_BEAT_IDX_WIDTH-1:0] read_beat_idx;
    reg [PORT_SEL_WIDTH-1:0] write_port_sel_reg;
    reg [BEAT_FIFO_COUNT_WIDTH-1:0] wbeat_fifo_count [0:AXI_PORT_NUM-1];

    wire [BEAT_FIFO_WIDTH-1:0] wbeat_fifo_wdata;
    wire [BEAT_FIFO_WIDTH-1:0] rbeat_fifo_rword [0:AXI_PORT_NUM-1];
    wire [HBM_DATA_WIDTH-1:0] read_beat_data;
    wire read_beat_last;
    wire req_fire;
    wire wdata_fire;
    wire rdata_fire;
    wire write_push_fire;
    wire read_pop_fire;
    wire write_cell_room;

    integer i;
    assign {req_dram_addr, req_type} = req_in;
    assign req_local = {req_dram_addr, burst_len, req_type};
    assign req_port_sel = req_cnt;
    assign wdata_port_sel = wdata_cnt;
    assign rdata_port_sel = rdata_cnt;
    assign write_cell_room = (wbeat_fifo_count[wdata_port_sel] <= (BEAT_FIFO_DEPTH - CELL_BEAT_NUM));
    assign wbeat_fifo_wdata = {write_beat_idx == CELL_BEAT_NUM - 1, write_cell_reg[write_beat_idx]};
    assign write_push_fire = write_busy && wbeat_fifo_wr_ready[write_port_sel_reg];
    assign read_pop_fire = (~rdata_valid_out) && rbeat_fifo_rvalid[rdata_port_sel];
    assign {read_beat_last, read_beat_data} = rbeat_fifo_rword[rdata_port_sel];

    generate
        genvar k;
        for (k = 0; k < AXI_PORT_NUM; k++) begin: per_port_fifos
            fwft_fifo #(
                .DATA_WIDTH(AXI_REQ_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)
            ) req_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .rdata(req_out[k]),
                .rdata_valid(req_valid_out[k]),
                .rdata_rd(req_rd_out[k]),
                .wdata(req_local),
                .wdata_valid(req_wr_en[k]),
                .wdata_rd(req_fifo_wr_ready[k]),
                .current_depth()
            );

            fwft_fifo #(
                .DATA_WIDTH(BEAT_FIFO_WIDTH),
                .DEPTH(BEAT_FIFO_DEPTH),
                .TYPE("block"),
                .TCQ(TCQ)
            ) wbeat_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .rdata({wbeat_fifo_rlast[k], wbeat_fifo_rdata[k]}),
                .rdata_valid(wbeat_fifo_rvalid[k]),
                .rdata_rd(wdata_rd_out[k] && wbeat_fifo_rvalid[k]),
                .wdata(wbeat_fifo_wdata),
                .wdata_valid(wbeat_wr_en[k]),
                .wdata_rd(wbeat_fifo_wr_ready[k]),
                .current_depth()
            );

            fwft_fifo #(
                .DATA_WIDTH(BEAT_FIFO_WIDTH),
                .DEPTH(BEAT_FIFO_DEPTH),
                .TYPE("block"),
                .TCQ(TCQ)
            ) rbeat_fifo_i (
                .clk(clk),
                .rst_n(rst_n),
                .rdata(rbeat_fifo_rword[k]),
                .rdata_valid(rbeat_fifo_rvalid[k]),
                .rdata_rd(rbeat_rd[k]),
                .wdata({rdata_last_in[k], rdata_in[k]}),
                .wdata_valid(rdata_valid_in[k]),
                .wdata_rd(rdata_rd_in[k]),
                .current_depth()
            );

            assign wdata_out[k] = wbeat_fifo_rdata[k];
            assign wdata_last_out[k] = wbeat_fifo_rlast[k];
            assign wdata_valid_out[k] = wbeat_fifo_rvalid[k];
        end
    endgenerate

    always @(*) begin
        req_rd_in = 1'b1;
        if (req_valid_in) begin
            req_rd_in = req_fifo_wr_ready[req_port_sel];
        end
    end

    always @(*) begin
        wdata_rd_in = (~write_busy) && write_cell_room;
    end

    always @(*) begin
        rdata_out = {CELL_DATA_WIDTH{1'b0}};
        for (i = 0; i < CELL_BEAT_NUM; i = i + 1) begin
            rdata_out[i*HBM_DATA_WIDTH +: HBM_DATA_WIDTH] = read_cell_reg[i];
        end
    end

    always @(*) begin
        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            req_wr_en[i] = 1'b0;
            wbeat_wr_en[i] = 1'b0;
            rbeat_rd[i] = 1'b0;
        end

        if (req_fire) begin
            req_wr_en[req_port_sel] = 1'b1;
        end

        if (write_push_fire) begin
            wbeat_wr_en[write_port_sel_reg] = 1'b1;
        end

        if (read_pop_fire) begin
            rbeat_rd[rdata_port_sel] = 1'b1;
        end
    end

    assign req_fire = req_valid_in && req_rd_in;
    assign wdata_fire = wdata_valid_in && wdata_rd_in;
    assign rdata_fire = rdata_valid_out && rdata_rd_out;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 1'b0;
            req_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
            wdata_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
            rdata_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
            write_busy <= #TCQ 1'b0;
            read_busy <= #TCQ 1'b0;
            write_beat_idx <= #TCQ {CELL_BEAT_IDX_WIDTH{1'b0}};
            read_beat_idx <= #TCQ {CELL_BEAT_IDX_WIDTH{1'b0}};
            write_port_sel_reg <= #TCQ {PORT_SEL_WIDTH{1'b0}};
            rdata_valid_out <= #TCQ 1'b0;

            for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
                wbeat_fifo_count[i] <= #TCQ {BEAT_FIFO_COUNT_WIDTH{1'b0}};
            end
        end
        else begin
            running <= #TCQ 1'b1;

            for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
                case ({wbeat_wr_en[i], (wdata_valid_out[i] && wdata_rd_out[i])})
                    2'b10: wbeat_fifo_count[i] <= #TCQ wbeat_fifo_count[i] + 1'b1;
                    2'b01: wbeat_fifo_count[i] <= #TCQ wbeat_fifo_count[i] - 1'b1;
                    default: wbeat_fifo_count[i] <= #TCQ wbeat_fifo_count[i];
                endcase
            end

            if (req_fire) begin
                if (req_cnt == AXI_PORT_NUM - 1) begin
                    req_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
                end
                else begin
                    req_cnt <= #TCQ req_cnt + 1'b1;
                end
            end

            if (wdata_fire) begin
                write_busy <= #TCQ 1'b1;
                write_beat_idx <= #TCQ {CELL_BEAT_IDX_WIDTH{1'b0}};
                write_port_sel_reg <= #TCQ wdata_port_sel;
                for (i = 0; i < CELL_BEAT_NUM; i = i + 1) begin
                    write_cell_reg[i] <= #TCQ wdata_in[i*HBM_DATA_WIDTH +: HBM_DATA_WIDTH];
                end

                if (wdata_cnt == AXI_PORT_NUM - 1) begin
                    wdata_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
                end
                else begin
                    wdata_cnt <= #TCQ wdata_cnt + 1'b1;
                end
            end
            else if (write_push_fire) begin
                if (write_beat_idx == CELL_BEAT_NUM - 1) begin
                    write_busy <= #TCQ 1'b0;
                    write_beat_idx <= #TCQ {CELL_BEAT_IDX_WIDTH{1'b0}};
                end
                else begin
                    write_beat_idx <= #TCQ write_beat_idx + 1'b1;
                end
            end

            if (read_pop_fire) begin
                read_cell_reg[read_beat_idx] <= #TCQ read_beat_data;
                if (read_beat_last) begin
                    read_busy <= #TCQ 1'b0;
                    read_beat_idx <= #TCQ {CELL_BEAT_IDX_WIDTH{1'b0}};
                    rdata_valid_out <= #TCQ 1'b1;
                end
                else begin
                    read_busy <= #TCQ 1'b1;
                    read_beat_idx <= #TCQ read_beat_idx + 1'b1;
                end
            end

            if (rdata_fire) begin
                rdata_valid_out <= #TCQ 1'b0;
                read_busy <= #TCQ 1'b0;
                read_beat_idx <= #TCQ {CELL_BEAT_IDX_WIDTH{1'b0}};
                if (rdata_cnt == AXI_PORT_NUM - 1) begin
                    rdata_cnt <= #TCQ {PORT_SEL_WIDTH{1'b0}};
                end
                else begin
                    rdata_cnt <= #TCQ rdata_cnt + 1'b1;
                end
            end
        end
    end

endmodule
