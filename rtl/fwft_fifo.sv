`timescale 1ns / 1ps

module fwft_fifo #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH = 8,
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // read ports
    output reg [DATA_WIDTH-1:0] rdata,
    output reg rdata_valid,
    input rdata_rd,
    // write ports
    input [DATA_WIDTH-1:0] wdata,
    input wdata_valid,
    output wdata_rd,
    // stat
    output [$clog2(DEPTH):0] free_slots,
    // start signal
    output reg running,
    // debug ports
    output [$clog2(DEPTH):0] d_cnt
    );

    // 制定block ram存储，设置深度多一个
    (* ram_style = "block" *) reg [DATA_WIDTH-1:0] ram [0:DEPTH] = '{default: 0};

    reg [$clog2(DEPTH)-1:0] wr_ptr = 0; // 指向队尾数据的下一个
    reg [$clog2(DEPTH)-1:0] rd_ptr = 0; // 指向队首数据
    reg [$clog2(DEPTH):0] cnt = 0; // 维护读写指针之间的距离

    assign d_cnt = cnt;
    assign wdata_rd = (rst_n) && (cnt != DEPTH);
    assign free_slots = DEPTH - cnt;

    always @(posedge clk) begin
        if (~rst_n) begin
            rdata_valid <= #TCQ 0;
            wr_ptr <= #TCQ 0;
            rd_ptr <= #TCQ 0;
            cnt <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            // 读逻辑
            if ((cnt == 1) && (~rdata_valid)) begin
                // 执行FWFT逻辑
                rdata_valid <= #TCQ 1;
                rdata <= #TCQ ram[rd_ptr];
                rd_ptr <= #TCQ rd_ptr + 1;
                if (wdata_rd && wdata_valid) begin
                    cnt <= #TCQ cnt;
                end
                else begin
                    cnt <= #TCQ cnt - 1;
                end
            end
            else begin
                if (rdata_rd && rdata_valid) begin
                    // 前一个读取成功，判断是否可以读取下一个
                    if (cnt != 0) begin
                        // 队列中仍有元素，自动读取下一个
                        rdata <= #TCQ ram[rd_ptr];
                        rd_ptr <= #TCQ rd_ptr + 1;
                        rdata_valid <= #TCQ 1;
                        if (wdata_rd && wdata_valid) begin
                            // 读取的同时写入，cnt不改变
                            cnt <= #TCQ cnt;
                        end
                        else begin
                            // 只进行读取而无写入，cnt减一
                            cnt <= #TCQ cnt - 1;
                        end
                    end
                    else begin
                        // 队列无元素，无法读取下一个，拉低valid信号
                        rdata_valid <= #TCQ 0;
                        if (wdata_rd && wdata_valid) begin
                            // 需要进行写入，cnt加一
                            cnt <= #TCQ cnt + 1;
                        end
                        else begin
                            // 不进行任何操作，cnt不变
                            cnt <= #TCQ cnt;
                        end
                    end
                end
            end

            // 写逻辑
            if (wdata_rd && wdata_valid) begin
                // 只要队列不满就往里面写
                ram[wr_ptr] <= #TCQ wdata;
                wr_ptr <= #TCQ wr_ptr + 1;
                if ((cnt == 1) && (~rdata_valid)) begin
                    // 同时执行写和队首读取，不改变cnt
                    cnt <= #TCQ cnt;
                end
                else begin
                    if (rdata_rd && rdata_valid) begin
                        // 写入的同时，上一个读取完成
                        if (cnt != 0) begin
                            // 队列有元素，自动读取下一个，cnt不改变
                            cnt <= #TCQ cnt;
                        end
                        else begin
                            // 队列无元素，只执行写入，cnt加一
                            cnt <= #TCQ cnt + 1;
                        end
                    end
                    else begin
                        // 无读取，cnt加一
                        cnt <= #TCQ cnt + 1;
                    end
                end
            end
        end
    end

endmodule