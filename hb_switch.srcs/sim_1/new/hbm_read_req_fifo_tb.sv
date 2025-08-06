`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 08/06/2025 01:09:25 PM
// Design Name: 
// Module Name: hbm_read_req_fifo_tb
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module hbm_read_req_fifo_tb(

    );

    parameter CELL_PREFETCH_ADDR_WIDTH = 1;
    parameter CELL_ID_WIDTH = 1;
    parameter CELL_WBUFFER_ADDR_WIDTH = 4;
    parameter CELL_HBM_ADDR_WIDTH = 1;
    parameter PD_ID_WIDTH = 1;
    localparam READ_META_WIDTH = CELL_PREFETCH_ADDR_WIDTH + CELL_ID_WIDTH;
    localparam READ_REQ_WIDTH = READ_META_WIDTH + CELL_HBM_ADDR_WIDTH + CELL_WBUFFER_ADDR_WIDTH + PD_ID_WIDTH; 
    localparam DEPTH = 1 << CELL_WBUFFER_ADDR_WIDTH;

    reg clk;
    reg rst_n;
    
    reg wr_en;
    reg [READ_REQ_WIDTH-1:0] din;
    wire full;
    
    reg rd_en;
    wire [READ_REQ_WIDTH-1:0] dout;
    wire empty;

    hbm_read_req_fifo #(
        .CELL_PREFETCH_ADDR_WIDTH(CELL_PREFETCH_ADDR_WIDTH),
        .CELL_ID_WIDTH(CELL_ID_WIDTH),
        .CELL_WBUFFER_ADDR_WIDTH(CELL_WBUFFER_ADDR_WIDTH),
        .CELL_HBM_ADDR_WIDTH(CELL_HBM_ADDR_WIDTH),
        .PD_ID_WIDTH(PD_ID_WIDTH)
    ) hbm_read_req_fifo_i (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wr_en),
        .din(din),
        .full(full),
        .rd_en(rd_en),
        .dout(dout),
        .empty(empty)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        din = 0;
        rst_n = 1'b0;
        wr_en = 0;
        rd_en = 0;

        #11;
        rst_n = 1'b1;
        #10;

        // test fwft
        write_data(8'hA5);
        #10;
        // test read
        read_data();

        // test read after write
        write_data(8'h5A);
        #10;
        read_data();
        
        // test continuous write
        din = 1;
        repeat(DEPTH) begin
            write_data(din);
            din = din + 1;
        end
        attempt_overwrite();

        // test continuous read
        repeat(DEPTH) read_data();
        attempt_overread();

        // test read and write simultanously
        fork
            begin: write_thread
                repeat(10) begin
                    #10;
                    write_data($random);
                end
            end
            begin: read_thread
                #10
                repeat(10) begin
                    #10;
                    read_data();
                end
            end
        join

        // test wrap around
        repeat(DEPTH*2) begin
            write_data($random);
            read_data();
        end
    end

    task write_data(input [READ_REQ_WIDTH-1:0] data);
        if(!full) begin
            din = data;
            wr_en = 1'b1;
            #10;
            wr_en = 1'b0;
            $display("[%t] write data：0x%h", $time, data);
        end else begin
            $display("[%t] ignore full write", $time);
        end
    endtask

    task read_data();
        if(!empty) begin
            rd_en = 1'b1;
            #10;
            rd_en = 1'b0;
            $display("[%t] read data：0x%h", $time, dout);
        end else begin
            $display("[%t] ignore empty read", $time);
        end
    endtask

    task attempt_overwrite();
        begin
            din = 8'hFF;
            wr_en = 1'b1;
            #10;
            wr_en = 1'b0;
        end
    endtask

    task attempt_overread();
        begin
            rd_en = 1'b1;
            #10;
            rd_en = 1'b0;
        end
    endtask

endmodule
