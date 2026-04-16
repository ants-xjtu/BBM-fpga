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
    localparam CELL_BEAT_NUM = CELL_DATA_WIDTH / HBM_DATA_WIDTH;
    localparam READ = 1'b0;
    localparam WRITE = 1'b1;
    localparam [BURST_LENGTH-1:0] EXPECTED_BURST_LEN = (TXN_DATA_WIDTH / HBM_DATA_WIDTH) - 1;

    reg clk;
    reg rst_n;

    reg [CELL_DATA_WIDTH-1:0] wdata_in;
    reg wdata_valid_in;
    wire wdata_rd_in;
    wire [HBM_DATA_WIDTH-1:0] wdata_out [0:AXI_PORT_NUM-1];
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
    reg [HBM_DATA_WIDTH-1:0] rdata_in [0:AXI_PORT_NUM-1];
    reg rdata_last_in [0:AXI_PORT_NUM-1];
    reg rdata_valid_in [0:AXI_PORT_NUM-1];
    wire rdata_rd_in [0:AXI_PORT_NUM-1];

    wire running;

    integer i;
    integer beat_idx;
    reg [CELL_DATA_WIDTH-1:0] test_cell_0;
    reg [CELL_DATA_WIDTH-1:0] test_cell_1;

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
                rdata_in[i] = {HBM_DATA_WIDTH{1'b0}};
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

    task automatic push_read_cell;
        input integer port_idx;
        input [CELL_DATA_WIDTH-1:0] cell_value;
        begin
            for (beat_idx = 0; beat_idx < CELL_BEAT_NUM; beat_idx = beat_idx + 1) begin : push_beats
                @(negedge clk);
                rdata_in[port_idx] = cell_value[beat_idx*HBM_DATA_WIDTH +: HBM_DATA_WIDTH];
                rdata_last_in[port_idx] = (beat_idx == CELL_BEAT_NUM - 1);
                rdata_valid_in[port_idx] = 1'b1;
                forever begin
                    @(posedge clk);
                    if (rdata_rd_in[port_idx]) begin
                        @(negedge clk);
                        rdata_valid_in[port_idx] = 1'b0;
                        rdata_last_in[port_idx] = 1'b0;
                        rdata_in[port_idx] = {HBM_DATA_WIDTH{1'b0}};
                        disable push_beats;
                    end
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
        test_cell_0 = make_cell(32'h1000_0000);
        test_cell_1 = make_cell(32'h2000_0000);

        reset_dut();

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

        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            req_rd_out[i] = 1'b1;
            wdata_rd_out[i] = 1'b1;
        end

        send_req(make_req(14'h0456, 1'b0, WRITE));
        send_wcell(test_cell_0);
        @(posedge clk);
        if (wdata_rd_in) $fatal(1, "wdata ready should drop while a cell is being sliced");

        beat_idx = 0;
        while (beat_idx < CELL_BEAT_NUM) begin
            @(posedge clk);
            if (wdata_valid_out[0] && wdata_rd_out[0]) begin
                if (wdata_out[0] !== test_cell_0[beat_idx*HBM_DATA_WIDTH +: HBM_DATA_WIDTH]) begin
                    $fatal(1, "unexpected sliced beat %0d on port 0", beat_idx);
                end
                if (wdata_last_out[0] !== (beat_idx == CELL_BEAT_NUM - 1)) begin
                    $fatal(1, "unexpected last flag on beat %0d", beat_idx);
                end
                beat_idx = beat_idx + 1;
            end
        end

        @(posedge clk);
        if (!wdata_rd_in) $fatal(1, "wdata ready should return high after the last beat is queued");

        reset_dut();

        for (i = 0; i < AXI_PORT_NUM; i = i + 1) begin
            req_rd_out[i] = 1'b1;
        end

        send_req(make_req(14'h00aa, 1'b0, READ));
        send_req(make_req(14'h00bb, 1'b0, READ));

        push_read_cell(1, test_cell_1);
        repeat (4) @(posedge clk);
        if (rdata_valid_out) $fatal(1, "read data should not bypass the head-of-line port");

        push_read_cell(0, test_cell_0);
        begin : wait_first_read
            forever begin
                @(posedge clk);
                if (rdata_valid_out) begin
                    if (rdata_out !== test_cell_0) $fatal(1, "unexpected first assembled read cell");
                    disable wait_first_read;
                end
            end
        end

        @(negedge clk);
        rdata_rd_out = 1'b1;
        @(posedge clk);
        @(negedge clk);
        rdata_rd_out = 1'b0;

        begin : wait_second_read
            forever begin
                @(posedge clk);
                if (rdata_valid_out) begin
                    if (rdata_out !== test_cell_1) $fatal(1, "unexpected second assembled read cell");
                    disable wait_second_read;
                end
            end
        end

        @(negedge clk);
        rdata_rd_out = 1'b1;
        @(posedge clk);
        @(negedge clk);
        rdata_rd_out = 1'b0;

        #20;
        $finish;
    end

endmodule
