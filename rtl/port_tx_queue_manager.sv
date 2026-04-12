`timescale 1ns / 1ps

module port_tx_queue_manager #(
    parameter PD_WIDTH = 32,
    parameter PORT_WIDTH = 3,
    parameter PORT_NUM = 8,
    parameter PORT_TX_FIFO_DEPTH = 32,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // pd in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    input [PORT_WIDTH-1:0] pd_port_in,
    // pd out
    output [PD_WIDTH-1:0] pd_out [0:PORT_NUM-1],
    output pd_valid_out [0:PORT_NUM-1],
    input pd_rd_out [0:PORT_NUM-1],
    // stat
    output [$clog2(PORT_TX_FIFO_DEPTH):0] prefetch_pd_num [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
);
    
    integer j;
    
    // internal reg
    // need reset
    reg pd_valid_in_reg [0:PORT_NUM-1];
    // do not need reset
    reg [PD_WIDTH-1:0] pd_in_reg [0:PORT_NUM-1] = '{default: 0};
    
    wire pd_rd_in [0:PORT_NUM-1];

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    always @(posedge clk) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if (~rst_n) begin
                pd_valid_in_reg[j] <= #TCQ 0;
            end
            else begin
                if (pd_valid_in) begin
                    if (j == pd_port_in) begin
                        pd_in_reg[j] <= #TCQ pd_in;
                        pd_valid_in_reg[j] <= #TCQ 1;
                    end
                    else begin
                        pd_valid_in_reg[j] <= #TCQ 0;
                        pd_in_reg[j] <= #TCQ 0;
                    end
                end
                else begin
                    pd_valid_in_reg[j] <= #TCQ 0;
                    pd_in_reg[j] <= #TCQ 0;
                end
            end
        end
    end

    wire [PD_WIDTH-1:0] pd [0:PORT_NUM-1];
    wire pd_valid [0:PORT_NUM-1];
    wire pd_rd [0:PORT_NUM-1];

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin: port_tx_queue_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(PORT_TX_FIFO_DEPTH),
                .TCQ(TCQ)
            ) port_tx_queue_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata(pd_in_reg[i]),
                .wdata_valid(pd_valid_in_reg[i]),
                .wdata_rd(pd_rd_in[i]),
                .rdata(pd[i]),
                .rdata_valid(pd_valid[i]),
                .rdata_rd(pd_rd[i]),
                .current_depth(prefetch_pd_num[i])
            );
        end
    endgenerate

    generate
        for (i = 0; i < PORT_NUM; i++) begin: port_tx_pd_skid_buffer_set
            fwft_fifo #(
                .DATA_WIDTH(PD_WIDTH),
                .DEPTH(2),
                .TYPE("distributed"),
                .TCQ(TCQ)
            ) port_tx_pd_skid_buffer_i (
                .clk(clk),
                .rst_n(rst_n),
                .wdata(pd[i]),
                .wdata_valid(pd_valid[i]),
                .wdata_rd(pd_rd[i]),
                .rdata(pd_out[i]),
                .rdata_valid(pd_valid_out[i]),
                .rdata_rd(pd_rd_out[i])
            );
        end
    endgenerate

endmodule
