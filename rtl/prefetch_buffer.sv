`timescale 1ns / 1ps

module prefetch_buffer #(
    parameter PD_WIDTH = 128,
    parameter CELL_DATA_WIDTH = 2048,
    parameter CELL_SRAM_ADDR_WIDTH = 12,
    parameter HBM_BUCKET_ADDR_WIDTH = 20,
    parameter CELL_HBM_ADDR_WIDTH = 23,
    parameter CELL_WBUFFER_ADDR_WIDTH = 6,
    parameter CELL_PREFETCH_ADDR_WIDTH = 8,
    parameter PD_ID_WIDTH = 18,
    parameter CELL_ID_WIDTH = 64,
    parameter PREFETCH_PD_FIFO_DEPTH = 1 << 4,
    parameter PORT_NUM = 4,
    parameter PORT_WIDTH = 4,
    parameter AXI_PORT_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 6,
    parameter PKT_LEN_WIDTH = 14,
    localparam INTERLEAVE = 0,
    localparam PARALLEL = 1,
    parameter ADDR_MAP = INTERLEAVE,
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // PD in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output pd_rd,
    // PD out
    output [PD_ID_WIDTH-1:0] pd_id_out,
    output pd_valid_out,
    output reg [PORT_WIDTH-1:0] port_txmit,
    output free_bucket,
    output [HBM_BUCKET_ADDR_WIDTH-1:0] return_hbm_bucket_addr,
    // cell in
    input [CELL_DATA_WIDTH-1:0] cell_sram,
    input [READ_META_WIDTH-1:0] cell_sram_meta,
    input cell_sram_valid,
    output cell_sram_rd,
    input [CELL_DATA_WIDTH-1:0] cell_dram,
    input [READ_META_WIDTH-1:0] cell_dram_meta,
    input cell_dram_valid,
    output cell_dram_rd,
    // cell out from egress pipeline
    output cell_valid_out,
    // read request
    output [CELL_SRAM_ADDR_WIDTH-1:0] cell_read_sram_addr, // cell read addr of sram
    output cell_read_first_addr,
    output [CELL_HBM_ADDR_WIDTH-1:0] cell_read_dram_addr, // cell read addr of hbm
    output [CELL_WBUFFER_ADDR_WIDTH-1:0] cell_read_wbuffer_addr, // cell addr of wbuffer
    output [CELL_ID_WIDTH-1:0] cell_read_id, // cell id from prefetch request
    output [PD_ID_WIDTH-1:0] cell_read_pd_id, // PD id of this cell
    output [PORT_WIDTH-1:0] cell_read_port,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_prefetch_addr, // cell write addr of prefetch buffer
    output read_from_sram, // whether to read from sram
    output read_from_dram, // whther to read from hbm
    input [CELL_SRAM_ADDR_WIDTH-1:0] next_cell_sram_addr, // if read from sram, the next cell read addr
    output [AXI_PORT_WIDTH-1:0] cell_read_dram_axi_port,
    // queue info
    output [$clog2(PREFETCH_PD_FIFO_DEPTH):0] pd_prefetch_queue_free_slots [0:PORT_NUM-1],
    // debug
    output d_cell_write_prefetch_en,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_write_prefetch_addr,
    output [CELL_DATA_WIDTH-1:0] d_cell_write_prefetch_data,
    output d_cell_read_prefetch_en,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_read_prefetch_addr,
    output [CELL_DATA_WIDTH-1:0] d_cell_read_prefetch_data,
    output [PD_WIDTH-1:0] d_pd_prefetch,
    output d_pd_prefetch_valid,
    output [PORT_WIDTH-1:0] d_pd_prefetch_port,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_cell_next_prefetch_addr,
    output d_egp_cell_data_valid [0:PORT_NUM-1],
    output d_egp_cell_next_read_addr_valid [0:PORT_NUM-1],
    output [CELL_DATA_WIDTH-1:0] d_egp_cell_read_data [0:PORT_NUM-1],
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_next_read_addr [0:PORT_NUM-1],
    output [255:0] d_cell_rdy_map,
    output d_alloc_prefetch,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_last_free_addr,
    output d_egp_cell_valid_out [0:PORT_NUM-1],
    output d_egp_pd_valid_out [0:PORT_NUM-1],
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_head [0:PORT_NUM-1],
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_tail [0:PORT_NUM-1],
    output d_egp_addr_valid [0:PORT_NUM-1],
    output [1:0] d_egp_state [0:PORT_NUM-1],
    output [PORT_WIDTH-1:0] d_egp_cnt [0:PORT_NUM-1],
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_egp_cell_read_addr [0:PORT_NUM-1],
    output d_egp_cell_read_en [0:PORT_NUM-1],
    output [PORT_WIDTH-1:0] d_port_en,
    output [PORT_WIDTH-1:0] d_port_enabled,
    output [CELL_PREFETCH_ADDR_WIDTH-1:0] d_next_alloc_prefetch_addr
    );

    localparam PREFETCH_BUFFER_SIZE = 1 << CELL_PREFETCH_ADDR_WIDTH; // number of cells in prefetch buffer

    // prefetch read request
    wire to_dram;
    wire cell_read_en;

    // pd out from prefetch request
    wire [PD_WIDTH-1:0] pd_prefetch;
    wire pd_prefetch_valid;
    wire [PORT_WIDTH-1:0] pd_prefetch_port;

    // prefetch cell memory alloc port
    wire alloc_prefetch;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_alloc_prefetch_addr;
    // prefetch cell memory free port
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_return_prefetch_addr;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_next_prefetch_addr;
    // prefetch cell memory write port
    wire [READ_META_WIDTH-1:0] cell_read_meta;
    wire [CELL_DATA_WIDTH-1:0] cell_write_prefetch_data;
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_write_prefetch_addr;
    wire cell_write_prefetch_en;
    // prefetch cell memory read port
    reg cell_read_prefetch_en;
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr;
    wire [CELL_DATA_WIDTH-1:0] cell_read_prefetch_data;

    // whether read data is valid
    reg read_valid = 0;

    // pd prefetch queue read port
    wire pd_prefetch_queue_rd_en [0:PORT_NUM-1];
    wire [PD_WIDTH-1:0] pd_prefetch_queue_dout [0:PORT_NUM-1];
    wire pd_prefetch_queue_dout_valid [0:PORT_NUM-1];

    // pd prefetch queue write port
    reg pd_prefetch_queue_wr_en [0:PORT_NUM-1];
    reg [PD_WIDTH-1:0] pd_prefetch_queue_din [0:PORT_NUM-1];

    // whether cell data is valid
    reg [PREFETCH_BUFFER_SIZE-1:0] cell_rdy_map = 0;

    // egress pipeline read request port
    wire [CELL_PREFETCH_ADDR_WIDTH-1:0] egp_cell_read_addr [0:PORT_NUM-1];
    wire egp_cell_read_en [0:PORT_NUM-1];

    // egress pipeline read data in port
    reg [CELL_PREFETCH_ADDR_WIDTH-1:0] egp_cell_next_read_addr [0:PORT_NUM-1];
    reg [CELL_DATA_WIDTH-1:0] egp_cell_read_data [0:PORT_NUM-1];
    reg egp_cell_next_read_addr_valid [0:PORT_NUM-1];
    reg egp_cell_data_valid [0:PORT_NUM-1];
    wire [CELL_DATA_WIDTH-1:0] egp_cell_out [0:PORT_NUM-1];
    wire egp_cell_valid_out [0:PORT_NUM-1];
    wire egp_pd_valid_out [0:PORT_NUM-1];
    wire [PD_ID_WIDTH-1:0] egp_pd_id_out [0:PORT_NUM-1];

    // store last port enabled
    reg [PORT_WIDTH-1:0] port_en;
    reg [PORT_WIDTH-1:0] port_enabled = 0;
    reg [PORT_WIDTH-1:0] port_cnt = 0; // port turn cnt

    assign read_from_sram = cell_read_en & (~to_dram);
    assign read_from_dram = cell_read_en & to_dram;

    assign cell_write_prefetch_addr = cell_read_meta[READ_META_WIDTH-1:CELL_ID_WIDTH];

    // debug
    assign d_cell_write_prefetch_en = cell_write_prefetch_en;
    assign d_cell_write_prefetch_addr = cell_write_prefetch_addr;
    assign d_cell_write_prefetch_data = cell_write_prefetch_data;
    assign d_cell_read_prefetch_en = cell_read_prefetch_en;
    assign d_cell_read_prefetch_addr = cell_read_prefetch_addr;
    assign d_cell_read_prefetch_data = cell_read_prefetch_data;
    assign d_pd_prefetch = pd_prefetch;
    assign d_pd_prefetch_valid = pd_prefetch_valid;
    assign d_pd_prefetch_port = pd_prefetch_port;
    assign d_cell_next_prefetch_addr = cell_next_prefetch_addr;
    assign d_egp_cell_data_valid = egp_cell_data_valid;
    assign d_egp_cell_next_read_addr_valid = egp_cell_next_read_addr_valid;
    assign d_egp_cell_read_data = egp_cell_read_data;
    assign d_egp_cell_next_read_addr = egp_cell_next_read_addr;
    assign d_cell_rdy_map = cell_rdy_map;
    assign d_alloc_prefetch = alloc_prefetch;
    assign d_egp_cell_valid_out = egp_cell_valid_out;
    assign d_egp_pd_valid_out = egp_pd_valid_out;
    assign d_egp_cell_read_addr = egp_cell_read_addr;
    assign d_egp_cell_read_en = egp_cell_read_en;
    assign d_port_en = port_en;
    assign d_port_enabled = port_enabled;
    assign d_next_alloc_prefetch_addr = cell_alloc_prefetch_addr;

    (* keep = "true" *) reg rst_req_n = 1'b0;
    (* keep = "true" *) reg rst_int_n = 1'b0;
    (* keep = "true" *) reg rst_arb_n = 1'b0;
    (* keep = "true" *) reg rst_egp_n = 1'b0;
    (* keep = "true" *) reg rst_fifo_n = 1'b0;
    (* keep = "true" *) reg rst_mem_n = 1'b0;

    always @(posedge clk) begin
        if (rst_n) begin
            rst_req_n <= #TCQ 1'b1;
            rst_int_n <= #TCQ 1'b1;
            rst_arb_n <= #TCQ 1'b1;
            rst_egp_n <= #TCQ 1'b1;
            rst_fifo_n <= #TCQ 1'b1;
            rst_mem_n <= #TCQ 1'b1;
        end
    end

    prefetch_request #(
        .PD_WIDTH(PD_WIDTH),
        .CELL_SRAM_ADDR_WIDTH(CELL_SRAM_ADDR_WIDTH),
        .HBM_BUCKET_ADDR_WIDTH(HBM_BUCKET_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .ADDR_MAP(ADDR_MAP),
        .TCQ(TCQ)
    ) prefetch_request_i (
        .clk(clk),
        .rst_n(rst_req_n),
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_rd(pd_rd),
        .pd_out(pd_prefetch),
        .pd_valid_out(pd_prefetch_valid),
        .pd_port(pd_prefetch_port),
        .free_bucket(free_bucket),
        .return_hbm_bucket_addr(return_hbm_bucket_addr),
        .cell_read_sram_addr(cell_read_sram_addr),
        .cell_read_first_addr(cell_read_first_addr),
        .cell_read_dram_addr(cell_read_dram_addr),
        .cell_read_wbuffer_addr(cell_read_wbuffer_addr),
        .cell_read_en(cell_read_en),
        .cell_read_prefetch_addr(cell_prefetch_addr),
        .cell_read_id(cell_read_id),
        .cell_read_location(to_dram),
        .cell_read_pd_id(cell_read_pd_id),
        .cell_read_port(cell_read_port),
        .cell_read_dram_axi_port(cell_read_dram_axi_port),
        .next_cell_prefetch_addr(cell_alloc_prefetch_addr),
        // .next_cell_sram_addr(next_cell_sram_addr),
        .alloc_prefetch(alloc_prefetch)
    );

    reg egp_cell_read_en_r1 [0:PORT_NUM-1] = '{default: 0};

    integer j;
    always @(*) begin
        port_en = 0;
        cell_read_prefetch_en = 0;
        cell_read_prefetch_addr = 0;
        for (j = 0; j < PORT_NUM; j++) begin
            if (egp_cell_read_en_r1[j] == 1) begin
                port_en = j;
                cell_read_prefetch_en = 1;
                cell_read_prefetch_addr = egp_cell_read_addr[j];
                break;
            end
        end
    end

    always @(*) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if (read_valid && (j == port_enabled)) begin
                egp_cell_data_valid[j] = 1;
                egp_cell_next_read_addr_valid[j] = 1;
                egp_cell_read_data[j] = cell_read_prefetch_data;
                egp_cell_next_read_addr[j] = cell_next_prefetch_addr;
            end
            else begin
                egp_cell_data_valid[j] = 0;
                egp_cell_next_read_addr_valid[j] = 0;
                egp_cell_read_data[j] = 0;
                egp_cell_next_read_addr[j] = 0;
            end
        end
    end

    always @(*) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if ((j == pd_prefetch_port) && pd_prefetch_valid) begin
                pd_prefetch_queue_din[j] = pd_prefetch;
                pd_prefetch_queue_wr_en[j] = 1;
            end
            else begin
                pd_prefetch_queue_din[j] = 0;
                pd_prefetch_queue_wr_en[j] = 0;
            end
        end
    end

    always @(posedge clk) begin
        if (rst_int_n) begin
            for (j = 0; j < PORT_NUM; j++) begin
                egp_cell_read_en_r1[j] <= egp_cell_read_en[j];
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_int_n) begin
            
        end
        begin
            if (cell_write_prefetch_en) begin
                cell_rdy_map[cell_write_prefetch_addr] <= #TCQ 1;
            end
            if (cell_read_prefetch_en) begin
                cell_rdy_map[cell_read_prefetch_addr] <= #TCQ 0;
                port_enabled <= #TCQ port_en;
                read_valid <= #TCQ 1;
            end
            else begin
                read_valid <= #TCQ 0;
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_int_n) begin
            port_txmit <= #TCQ 0;
        end
        else begin
            if (port_cnt >= PORT_NUM - 1) begin
                port_cnt <= #TCQ 0;
            end
            else begin
                port_cnt <= #TCQ port_cnt + 1;
            end
            port_txmit <= #TCQ port_cnt;
        end
    end

    assign pd_valid_out = egp_pd_valid_out[port_txmit];
    assign pd_id_out = egp_pd_id_out[port_txmit];
    assign cell_valid_out = egp_cell_read_en[port_txmit];

    cell_arbitrator #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .TCQ(TCQ)
    ) cell_arbitrator_i (
        .clk(clk),
        .rst_n(rst_arb_n),
        .rdata_in_0(cell_sram),
        .read_meta_in_0(cell_sram_meta),
        .rdata_valid_in_0(cell_sram_valid),
        .rdata_rd_in_0(cell_sram_rd),
        .rdata_in_1(cell_dram),
        .read_meta_in_1(cell_dram_meta),
        .rdata_valid_in_1(cell_dram_valid),
        .rdata_rd_in_1(cell_dram_rd),
        .rdata_out(cell_write_prefetch_data),
        .read_meta_out(cell_read_meta),
        .rdata_valid_out(cell_write_prefetch_en),
        .rdata_rd_out(1'b1)
    );

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin: pd_prefetch_queue_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(PREFETCH_PD_FIFO_DEPTH),
                .TCQ(TCQ)
            ) fwft_fifo_prefetch_pd_i (
                .clk(clk),
                .rst_n(rst_fifo_n),
                .wdata_valid(pd_prefetch_queue_wr_en[i]),
                .wdata(pd_prefetch_queue_din[i]),
                .rdata_rd(pd_prefetch_queue_rd_en[i]),
                .rdata(pd_prefetch_queue_dout[i]),
                .rdata_valid(pd_prefetch_queue_dout_valid[i]),
                .free_slots(pd_prefetch_queue_free_slots[i])
            );
        end
    endgenerate

    generate
        for (i = 0; i < PORT_NUM; i++) begin: egress_pipeline_set
            egress_pipeline #(
                .PORT_ID(i),
                .PORT_NUM(PORT_NUM),
                .PORT_WIDTH(PORT_WIDTH),
                .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
                .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
                .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
                .PKT_LEN_WIDTH(PKT_LEN_WIDTH),
                .PD_WIDTH(PD_WIDTH),
                .PD_ID_WIDTH(PD_ID_WIDTH),
                .TCQ(TCQ)
            ) egress_pipeline_i (
                .d_cell_head(d_egp_cell_head[i]),
                .d_cell_tail(d_egp_cell_tail[i]),
                .d_state(d_egp_state[i]),
                .d_addr_valid(d_egp_addr_valid[i]),
                .d_cnt(d_egp_cnt[i]),
                .clk(clk),
                .rst_n(rst_egp_n),
                .pd_in(pd_prefetch_queue_dout[i]),
                .pd_valid_in(pd_prefetch_queue_dout_valid[i]),
                .pd_rd(pd_prefetch_queue_rd_en[i]),
                .pd_valid_out(egp_pd_valid_out[i]),
                .pd_id_out(egp_pd_id_out[i]),
                .cell_in(egp_cell_read_data[i]),
                .cell_valid_in(egp_cell_data_valid[i]),
                .cell_rdy_map(cell_rdy_map),
                .next_cell_read_addr(egp_cell_next_read_addr[i]),
                .next_cell_read_addr_valid(egp_cell_next_read_addr_valid[i]),
                .cell_read_addr(egp_cell_read_addr[i]),
                .cell_read_en(egp_cell_read_en[i]),
                .cell_out(egp_cell_out[i]),
                .cell_valid_out(egp_cell_valid_out[i])
            );
        end
    endgenerate

    prefetch_shared_mem #(
        .DATA_WIDTH(CELL_DATA_WIDTH),
        .ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .TCQ(TCQ)
    ) prefetch_shared_mem_i (
        // debug
        .d_last_free_addr(d_last_free_addr),
        .clk(clk),
        .rst_n(rst_mem_n),
        .rd_en(cell_read_prefetch_en),
        .r_addr(cell_read_prefetch_addr),
        .r_data(cell_read_prefetch_data),
        .wr_en(cell_write_prefetch_en),
        .w_addr(cell_write_prefetch_addr),
        .w_data(cell_write_prefetch_data),
        .next_free_addr(cell_alloc_prefetch_addr),
        .alloc_en(alloc_prefetch),
        .return_addr(cell_read_prefetch_addr),
        .free_en(cell_read_prefetch_en),
        .next_allocated_addr(cell_next_prefetch_addr)
    );

endmodule
