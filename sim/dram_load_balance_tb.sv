`timescale 1ns / 1ps

module dram_load_balance_tb;

    localparam CELL_DATA_WIDTH = 4096;
    localparam AXI_PORT_NUM = 8;
    localparam CHUNK_DATA_WIDTH = CELL_DATA_WIDTH / AXI_PORT_NUM;
    localparam TXN_DATA_WIDTH = 4096;
    localparam HBM_DATA_WIDTH = 256;
    localparam AXI_PORT_WIDTH = 4;
    localparam BURST_LENGTH = 4;
    localparam HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    localparam DRAM_BUCKET_ADDR_WIDTH = 14;
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1;
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + BURST_LENGTH + 1;
    localparam PORT_SEL_WIDTH = $clog2(AXI_PORT_NUM);
    localparam CHUNKS_PER_TXN = TXN_DATA_WIDTH / CHUNK_DATA_WIDTH;
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;
    localparam [BURST_LENGTH-1:0] EXPECTED_BURST_LEN = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;

    reg clk;
    reg rst_n;

    reg [CELL_DATA_WIDTH-1:0] wdata_in;
    reg wdata_valid_in;
    wire wdata_rd_in;
    wire [CHUNK_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1];
    wire wdata_last_out [0:AXI_PORT_NUM-1];
    wire wdata_valid_out [0:AXI_PORT_NUM-1];
    reg wdata_rd_out [0:AXI_PORT_NUM-1];

    reg [REQ_WIDTH-1:0] req_in;
    reg req_valid_in;
    wire req_rd_in;
    wire [AXI_REQ_WIDTH-1:0] req_out [0:AXI_PORT_NUM-1];
    wire req_valid_out [0:AXI_PORT_NUM-1];
    reg req_rd_out [0:AXI_PORT_NUM-1];

    wire [CELL_DATA_WIDTH-1:0] rdata_out;
    wire rdata_valid_out;
    reg rdata_rd_out;
    reg [CHUNK_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1];
    reg rdata_last_in [0:AXI_PORT_NUM-1];
    reg rdata_valid_in [0:AXI_PORT_NUM-1];
    wire rdata_rd_in [0:AXI_PORT_NUM-1];

    wire running;

    integer i;
    integer chunk_idx;
    reg [CELL_DATA_WIDTH-1:0] test_cells [0:CHUNKS_PER_TXN-1];

    function automatic [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] make_encoded_addr;
        input [DRAM_BUCKET_ADDR_WIDTH-1:0] bucket;
        input slot_idx;
        input [PORT_SEL_WIDTH-1:0] port_sel;
        begin
            make_encoded_addr = {port_sel, 1'b0, bucket, slot_idx, 4'b0};
        end
    endfunction

    function automatic [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] make_local_addr;
        input [DRAM_BUCKET_ADDR_WIDTH-1:0] bucket;
        input slot_idx;
        begin
            make_local_addr = {4'b0000, bucket, slot_idx, 4'b0};
        end
    endfunction

    function automatic [REQ_WIDTH-1:0] make_req;
        input [DRAM_BUCKET_ADDR_WIDTH-1:0] bucket;
        input slot_idx;
        input [PORT_SEL_WIDTH-1:0] port_sel;
        input req_type;
        begin
            make_req = {make_encoded_addr(bucket, slot_idx, port_sel), req_type};
        end
    endfunction

    function automatic [CELL_DATA_WIDTH-1:0] make_cell;
        input [31:0] base;
        integer word_idx;
        begin
            for (word_idx = 0; word_idx < CELL_DATA_WIDTH / 32; word_idx = word_idx + 1) begin
                make_cell[word_idx*32 +: 32] = base + word_idx;
            end
        end
    endfunction

    function automatic [CHUNK_DATA_WIDTH-1:0] get_chunk;
        input [CELL_DATA_WIDTH-1:0] cell_value;
        input integer port_idx;
        begin
            get_chunk = cell_value[port_idx*CHUNK_DATA_WIDTH +: CHUNK_DATA_WIDTH];
        end
    endfunction

    task automatic clear_inputs;
        begin
            req_in = {REQ_WIDTH{1'b0}};
            req_valid_in = 1'b0;
            wdata_in = {CELL_DATA_WIDTH{1'b0}};
            wdata_valid_in = 1'b0;
            rdata_rd_out = 1'b0;
            for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
                req_rd_out[i] = 1'b0;
                wdata_rd_out[i] = 1'b1;
                rdata_in[i] = {CHUNK_DATA_WIDTH{1'b0}};
                rdata_last_in[i] = 1'b0;
                rdata_valid_in[i] = 1'b0;
            end
        end
    endtask

    task automatic reset_dut;
        begin
            clear_inputs();
            rst_n = 1'b0;
            repeat (3) @(posedge clk);
            rst_n = 1'b1;
            repeat (2) @(posedge clk);
        end
    endtask

    task automatic send_req;
        input [REQ_WIDTH-1:0] req_value;
        begin : send_req_blk
            @(negedge clk);
            req_in = req_value;
            req_valid_in = 1'b1;
            forever begin
                @(posedge clk);
                if (req_rd_in) begin
                    @(negedge clk);
                    req_valid_in = 1'b0;
                    req_in = {REQ_WIDTH{1'b0}};
                    disable send_req_blk;
                end
            end
        end
    endtask

    task automatic send_wcell;
        input [CELL_DATA_WIDTH-1:0] cell_value;
        begin : send_wcell_blk
            @(negedge clk);
            wdata_in = cell_value;
            wdata_valid_in = 1'b1;
            forever begin
                @(posedge clk);
                if (wdata_rd_in) begin
                    @(negedge clk);
                    wdata_valid_in = 1'b0;
                    wdata_in = {CELL_DATA_WIDTH{1'b0}};
                    disable send_wcell_blk;
                end
            end
        end
    endtask

    task automatic push_read_chunk;
        input integer port_idx;
        input [CHUNK_DATA_WIDTH-1:0] chunk_value;
        input chunk_last;
        begin : push_read_chunk_blk
            @(negedge clk);
            rdata_in[port_idx] = chunk_value;
            rdata_last_in[port_idx] = chunk_last;
            rdata_valid_in[port_idx] = 1'b1;
            forever begin
                @(posedge clk);
                if (rdata_rd_in[port_idx]) begin
                    @(negedge clk);
                    rdata_valid_in[port_idx] = 1'b0;
                    rdata_last_in[port_idx] = 1'b0;
                    rdata_in[port_idx] = {CHUNK_DATA_WIDTH{1'b0}};
                    disable push_read_chunk_blk;
                end
            end
        end
    endtask

    dram_load_balance #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
        .CHUNK_DATA_WIDTH(CHUNK_DATA_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .AXI_PORT_WIDTH(AXI_PORT_WIDTH),
        .BURST_LENGTH(BURST_LENGTH),
        .HBM_ADDR_WIDTH_PER_AXI_PORT(HBM_ADDR_WIDTH_PER_AXI_PORT),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH)
    ) UUT (
        .clk(clk),
        .rst_n(rst_n),
        .wdata_in(wdata_in),
        .wdata_valid_in(wdata_valid_in),
        .wdata_rd_in(wdata_rd_in),
        .wdata_out(wdata_out),
        .wdata_last_out(wdata_last_out),
        .wdata_valid_out(wdata_valid_out),
        .wdata_rd_out(wdata_rd_out),
        .req_in(req_in),
        .req_valid_in(req_valid_in),
        .req_rd_in(req_rd_in),
        .req_out(req_out),
        .req_valid_out(req_valid_out),
        .req_rd_out(req_rd_out),
        .rdata_out(rdata_out),
        .rdata_valid_out(rdata_valid_out),
        .rdata_rd_out(rdata_rd_out),
        .rdata_in(rdata_in),
        .rdata_last_in(rdata_last_in),
        .rdata_valid_in(rdata_valid_in),
        .rdata_rd_in(rdata_rd_in),
        .running(running)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        $dumpfile("dram_load_balance_tb.vcd");
        $dumpvars(0, dram_load_balance_tb);
    end

    initial begin
        for (i = 0; i < CHUNKS_PER_TXN; i = i + 1) begin
            test_cells[i] = make_cell(32'h1000_0000 + i * 32'h0100_0000);
        end

        reset_dut();

        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            req_rd_out[i] = 1'b1;
        end

        send_req(make_req(14'h0123, 1'b1, 3, READ));
        @(posedge clk);
        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            if (i == 3) begin
                if (!req_valid_out[i]) $fatal(1, "expected req_valid_out[%0d] high", i);
                if (req_out[i] !== {make_local_addr(14'h0123, 1'b1), EXPECTED_BURST_LEN, READ}) begin
                    $fatal(1, "unexpected local request encoding on port %0d", i);
                end
            end
            else if (req_valid_out[i]) begin
                $fatal(1, "unexpected req_valid_out[%0d] high", i);
            end
        end

        reset_dut();

        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            wdata_rd_out[i] = 1'b1;
            req_rd_out[i] = 1'b1;
        end

        send_wcell(test_cells[0]);
        send_wcell(test_cells[1]);
        repeat (2) @(posedge clk);
        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            if (wdata_valid_out[i]) $fatal(1, "write data should wait for request credit on port %0d", i);
        end

        send_req(make_req(14'h0200, 1'b0, 0, WRITE));
        @(posedge clk);
        if (!wdata_valid_out[0]) $fatal(1, "port 0 should start draining after request arrives");
        if (wdata_out[0] !== get_chunk(test_cells[0], 0)) $fatal(1, "unexpected first chunk on port 0");
        if (wdata_last_out[0]) $fatal(1, "first chunk should not assert last");

        for (chunk_idx = 2; chunk_idx < CHUNKS_PER_TXN; chunk_idx = chunk_idx + 1) begin
            send_wcell(test_cells[chunk_idx]);
        end

        for (chunk_idx = 1; chunk_idx < CHUNKS_PER_TXN; chunk_idx = chunk_idx + 1) begin
            @(posedge clk);
            if (!wdata_valid_out[0]) $fatal(1, "expected port 0 chunk %0d", chunk_idx);
            if (wdata_out[0] !== get_chunk(test_cells[chunk_idx], 0)) begin
                $fatal(1, "unexpected chunk %0d on port 0", chunk_idx);
            end
            if (wdata_last_out[0] !== (chunk_idx == CHUNKS_PER_TXN - 1)) begin
                $fatal(1, "unexpected last flag on chunk %0d", chunk_idx);
            end
        end

        send_req(make_req(14'h0200, 1'b0, 1, WRITE));
        @(posedge clk);
        if (!wdata_valid_out[1]) $fatal(1, "port 1 should drain stored chunks after request arrives");
        if (wdata_out[1] !== get_chunk(test_cells[0], 1)) $fatal(1, "unexpected first stored chunk on port 1");

        reset_dut();

        push_read_chunk(1, get_chunk(test_cells[0], 1), 1'b0);
        push_read_chunk(2, get_chunk(test_cells[0], 2), 1'b0);
        push_read_chunk(3, get_chunk(test_cells[0], 3), 1'b0);
        push_read_chunk(4, get_chunk(test_cells[0], 4), 1'b0);
        push_read_chunk(5, get_chunk(test_cells[0], 5), 1'b0);
        push_read_chunk(6, get_chunk(test_cells[0], 6), 1'b0);
        push_read_chunk(7, get_chunk(test_cells[0], 7), 1'b0);
        repeat (3) @(posedge clk);
        if (rdata_valid_out) $fatal(1, "read output should wait for all ports");

        push_read_chunk(0, get_chunk(test_cells[0], 0), 1'b0);
        @(posedge clk);
        if (!rdata_valid_out) $fatal(1, "read output should assert when all port chunks are present");
        if (rdata_out !== test_cells[0]) $fatal(1, "unexpected assembled read cell");

        @(negedge clk);
        rdata_rd_out = 1'b1;
        @(posedge clk);
        @(negedge clk);
        rdata_rd_out = 1'b0;

        #20;
        $finish;
    end

endmodule
