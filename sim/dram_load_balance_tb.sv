`timescale 1ns / 1ps

module dram_load_balance_tb;

    localparam CELL_DATA_WIDTH = 4096;
    localparam TXN_DATA_WIDTH = 4096;
    localparam HBM_DATA_WIDTH = 256;
    localparam AXI_PORT_NUM = 8;
    localparam AXI_PORT_WIDTH = 4;
    localparam BURST_LENGTH = 4;
    localparam HBM_ADDR_WIDTH_PER_AXI_PORT = 23;
    localparam DRAM_BUCKET_ADDR_WIDTH = 14;
    localparam REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + 1;
    localparam AXI_REQ_WIDTH = HBM_ADDR_WIDTH_PER_AXI_PORT + BURST_LENGTH + 1;
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;
    localparam [BURST_LENGTH-1:0] EXPECTED_BURST_LEN = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;

    reg clk;
    reg rst_n;

    reg [CELL_DATA_WIDTH-1:0] wdata_in;
    reg wdata_valid_in;
    wire wdata_rd_in;
    wire [TXN_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1];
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
    reg [TXN_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1];
    reg rdata_valid_in [0:AXI_PORT_NUM-1];
    wire rdata_rd_in [0:AXI_PORT_NUM-1];

    wire running;

    integer i;

    function automatic [REQ_WIDTH-1:0] make_req;
        input [DRAM_BUCKET_ADDR_WIDTH-1:0] bucket;
        input slot_idx;
        input req_type;
        begin
            make_req = {make_local_addr(bucket, slot_idx), req_type};
        end
    endfunction

    function automatic [HBM_ADDR_WIDTH_PER_AXI_PORT-1:0] make_local_addr;
        input [DRAM_BUCKET_ADDR_WIDTH-1:0] bucket;
        input slot_idx;
        begin
            make_local_addr = {4'b0000, bucket, slot_idx, 4'b0};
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
                rdata_in[i] = {TXN_DATA_WIDTH{1'b0}};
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

    task automatic push_rdata;
        input integer port_idx;
        input [TXN_DATA_WIDTH-1:0] data_value;
        begin : push_rdata_blk
            @(negedge clk);
            rdata_in[port_idx] = data_value;
            rdata_valid_in[port_idx] = 1'b1;
            forever begin
                @(posedge clk);
                if (rdata_rd_in[port_idx]) begin
                    @(negedge clk);
                    rdata_valid_in[port_idx] = 1'b0;
                    rdata_in[port_idx] = {TXN_DATA_WIDTH{1'b0}};
                    disable push_rdata_blk;
                end
            end
        end
    endtask

    dram_load_balance #(
        .CELL_DATA_WIDTH(CELL_DATA_WIDTH),
        .TXN_DATA_WIDTH(TXN_DATA_WIDTH),
        .HBM_DATA_WIDTH(HBM_DATA_WIDTH),
        .AXI_PORT_NUM(AXI_PORT_NUM),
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
        reset_dut();

        // Requests should route by the local req counter, not a separate descriptor FIFO.
        send_req(make_req(14'h0123, 1'b1, READ));
        @(posedge clk);
        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            if (i == 0) begin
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

        // Write data should only depend on the selected port's backpressure.
        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            req_rd_out[i] = 1'b1;
            wdata_rd_out[i] = 1'b1;
        end
        wdata_rd_out[0] = 1'b0;
        send_req(make_req(14'h0456, 1'b0, WRITE));
        @(posedge clk);
        wdata_in = make_cell(32'h1000_0000);
        wdata_valid_in = 1'b1;
        repeat (2) @(posedge clk);
        if (wdata_rd_in) $fatal(1, "wdata should stall when the target port is backpressured");
        wdata_rd_out[0] = 1'b1;
        @(posedge clk);
        if (!wdata_rd_in) $fatal(1, "wdata should advance once the target port is released");
        @(negedge clk);
        wdata_valid_in = 1'b0;
        wdata_in = {CELL_DATA_WIDTH{1'b0}};
        @(posedge clk);
        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            if (i == 0) begin
                if (!wdata_valid_out[i]) $fatal(1, "expected wdata_valid_out[%0d] high", i);
                if (wdata_out[i] !== make_cell(32'h1000_0000)) $fatal(1, "unexpected wdata on port %0d", i);
            end
            else if (wdata_valid_out[i]) begin
                $fatal(1, "unexpected wdata_valid_out[%0d] high", i);
            end
        end

        reset_dut();

        // Read data should return in request order even when ports complete out of order.
        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            req_rd_out[i] = 1'b1;
        end
        send_req(make_req(14'h00aa, 1'b0, READ));
        send_req(make_req(14'h00bb, 1'b0, READ));

        push_rdata(1, make_cell(32'h2222_0000));
        @(posedge clk);
        if (rdata_valid_out) $fatal(1, "read data should not bypass the head-of-line port");

        push_rdata(0, make_cell(32'h1111_0000));
        @(posedge clk);
        if (!rdata_valid_out) $fatal(1, "expected the head read response to become valid");
        if (rdata_out !== make_cell(32'h1111_0000)) $fatal(1, "unexpected first read response");

        @(negedge clk);
        rdata_rd_out = 1'b1;
        @(posedge clk);
        @(negedge clk);
        rdata_rd_out = 1'b0;

        @(posedge clk);
        if (!rdata_valid_out) $fatal(1, "expected the second queued read response to become valid");
        if (rdata_out !== make_cell(32'h2222_0000)) $fatal(1, "unexpected second read response");

        @(negedge clk);
        rdata_rd_out = 1'b1;
        @(posedge clk);
        @(negedge clk);
        rdata_rd_out = 1'b0;

        #20;
        $finish;
    end

endmodule
