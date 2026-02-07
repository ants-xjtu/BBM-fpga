module fwft_pifo #(
    parameter PORT_WIDTH = 3,
    parameter DEPTH = 64,
    parameter DATA_WIDTH = 8,
    parameter RANK_WIDTH = 16
)(
    // clock and reset
    input clk,
    input rst_n,
    // read ports
    output [DATA_WIDTH-1:0] rdata,
    output rdata_ack,
    input rdata_rd,
    // write ports
    input [PORT_WIDTH-1:0] wport,
    input [DATA_WIDTH-1:0] wdata,
    input [RANK_WIDTH-1:0] wrank,
    input wdata_valid,
    output wdata_rd
    );

    localparam PORT_NUM = (1 << PORT_WIDTH);

    wire [PORT_NUM-1:0] req_rd;
    wire [DATA_WIDTH-1:0] req_data [0:PORT_NUM-1];
    wire [RANK_WIDTH-1:0] req_prio [0:PORT_NUM-1];
    wire [PORT_NUM-1:0] req_valid;

    reg [PORT_NUM-1:0] pifo_mp;

    wire [RANK_WIDTH-1:0] pifo_prio;
    wire [PORT_WIDTH-1:0] pifo_port;

    reg [DATA_WIDTH-1:0] pifo_data_in;
    reg [RANK_WIDTH-1:0] pifo_prio_in;
    reg [PORT_WIDTH-1:0] pifo_port_in;

    reg write;

    generate
        genvar i;
        for (i = 0; i < PORT_NUM; i++) begin
            fwft_fifo #(.DATA_WIDTH(DATA_WIDTH + RANK_WIDTH), .DEPTH(DEPTH)) fwft_i(
                .clk(clk),
                .rst_n(rst_n),
                .wdata_valid(wdata_valid && (wport == i)),
                .wdata({wdata, wrank}),
                .wdata_rd(wdata_rd),
                .rdata_rd(req_rd[i]),
                .rdata({req_data[i], req_prio[i]}),
                .rdata_valid(req_valid[i])
            );

            assign req_rd[i] = (i == pifo_port_in) && write;
        end
    endgenerate

    integer j;

    always @(posedge clk) begin
        if (~rst_n) begin
            pifo_mp <= 'b0;
        end
        else begin
            write = 0;

            for (j = 0; j < PORT_NUM; j++) begin
                if (req_valid[j] && (~pifo_mp[j])) begin
                    write = 1;
                    pifo_port_in = j;
                    pifo_prio_in = req_prio[j];
                    pifo_data_in = req_data[j];
                    break;
                end
            end

            if (rdata_ack) begin
                pifo_mp[pifo_port] <= 0;
            end
            if (write) begin
                pifo_mp[pifo_port_in] <= 1;
            end
        end
    end

    pifo #(.NUM_PIFO(PORT_NUM), .BITPORT(1), .BITPRIO(RANK_WIDTH + PORT_WIDTH), .BITDATA(DATA_WIDTH)) pifo_i (
        .clk(clk),
        .rst(rst_n),
        .pop_0(rdata_rd),
        .ovld_0(rdata_ack),
        .oprt_0(0),
        .opri_0({pifo_prio, pifo_port}),
        .odout_0(rdata),
        .push_1(write),
        .uprt_1(0),
        .upri_1({pifo_prio_in, pifo_port_in}),
        .udin_1(pifo_data_in),
        .push_2(0)
    );

endmodule