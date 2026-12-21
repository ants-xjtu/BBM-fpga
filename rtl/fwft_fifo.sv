`timescale 1ns / 1ps

module fwft_fifo #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH = 8,
    parameter string TYPE = "block",
    parameter TCQ = 1
)(
    // clock and reset
    input clk,
    input rst_n,
    // read ports
    output [DATA_WIDTH-1:0] rdata,
    output rdata_valid,
    input rdata_rd,
    // write ports
    input [DATA_WIDTH-1:0] wdata,
    input wdata_valid,
    output wdata_rd,
    // stat
    output [$clog2(DEPTH):0] current_depth
    );

    if (TYPE == "block") begin
        // 制定block ram存储，设置深度多一个
        (* ram_style = "block" *) reg [DATA_WIDTH-1:0] ram [0:DEPTH] = '{default: 0};

        reg [$clog2(DEPTH)-1:0] wr_ptr; // 指向队尾数据的下一个
        reg [$clog2(DEPTH)-1:0] rd_ptr; // 指向队首数据
        reg [$clog2(DEPTH):0] cnt; // 维护读写指针之间的距离
        reg [DATA_WIDTH-1:0] rdata_reg;
        reg rdata_valid_reg;
        reg [$clog2(DEPTH):0] depth_reg;
        
        assign current_depth = depth_reg;
        assign wdata_rd = (cnt != DEPTH);
        assign rdata = rdata_reg;
        assign rdata_valid = rdata_valid_reg;

        wire wr_en = wdata_valid && wdata_rd;
        wire pop = rdata_valid && rdata_rd;
        wire prefetch = !rdata_valid && (cnt == 1);
        wire refill = pop && (cnt != 0);

        // Keep reset off the BRAM ports. Resetting the pointers, count and
        // output valid bit discards any in-flight read or write.
        always @(posedge clk) begin
            if (wr_en) begin
                ram[wr_ptr] <= #TCQ wdata;
            end
        end

        always @(posedge clk) begin
            if (prefetch || refill) begin
                rdata_reg <= #TCQ ram[rd_ptr];
            end
        end

        always @(posedge clk) begin
            if (~rst_n) begin
                rdata_valid_reg <= #TCQ 0;
                wr_ptr <= #TCQ 0;
                rd_ptr <= #TCQ 0;
                cnt <= #TCQ 0;
                depth_reg <= #TCQ 0;
            end
            else begin
                // 读逻辑
                if (prefetch) begin
                    // 执行FWFT逻辑，自动输出第一个元素
                    rdata_valid_reg <= #TCQ 1;
                    rd_ptr <= #TCQ rd_ptr + 1;
                    if (wr_en) begin
                        cnt <= #TCQ cnt;
                        depth_reg <= #TCQ 2; // 第一个输出时深度+1
                    end
                    else begin
                        cnt <= #TCQ cnt - 1;
                        depth_reg <= #TCQ 1;
                    end
                end
                else begin
                    if (pop) begin
                        // 前一个读取成功，判断是否可以读取下一个
                        if (refill) begin
                            // 队列中仍有元素，自动读取下一个
                            rd_ptr <= #TCQ rd_ptr + 1;
                            rdata_valid_reg <= #TCQ 1;
                            if (wr_en) begin
                                // 读取的同时写入，cnt不改变
                                cnt <= #TCQ cnt;
                                depth_reg <= #TCQ depth_reg;
                            end
                            else begin
                                // 只进行读取而无写入，cnt减一
                                cnt <= #TCQ cnt - 1;
                                depth_reg <= #TCQ depth_reg - 1;
                            end
                        end
                        else begin
                            // 队列无元素，无法读取下一个，拉低valid信号
                            rdata_valid_reg <= #TCQ 0;
                            if (wr_en) begin
                                // 需要进行写入，cnt加一
                                cnt <= #TCQ cnt + 1;
                                depth_reg <= #TCQ 0;
                            end
                            else begin
                                // 不进行任何操作，cnt不变
                                cnt <= #TCQ cnt;
                                depth_reg <= #TCQ 0;
                            end
                        end
                    end
                end

                // 写逻辑
                if (wr_en) begin
                    // 只要队列不满就往里面写
                    wr_ptr <= #TCQ wr_ptr + 1;
                    if (prefetch) begin
                        // 同时执行写和队首读取，不改变cnt
                        cnt <= #TCQ cnt;
                        depth_reg <= #TCQ 2;
                    end
                    else begin
                        if (pop) begin
                            // 写入的同时，上一个读取完成
                            if (refill) begin
                                // 队列有元素，自动读取下一个，cnt不改变
                                cnt <= #TCQ cnt;
                                depth_reg <= #TCQ depth_reg;
                            end
                            else begin
                                // 队列无元素，只执行写入，cnt加一
                                cnt <= #TCQ cnt + 1;
                                depth_reg <= #TCQ 0;
                            end
                        end
                        else begin
                            // 无读取，cnt加一
                            cnt <= #TCQ cnt + 1;
                            if (~rdata_valid) begin
                                // 队列无元素
                                depth_reg <= #TCQ 0;
                            end
                            else begin
                                depth_reg <= #TCQ depth_reg + 1;
                            end
                        end
                    end
                end
            end
        end
    end
    else if (TYPE == "distributed") begin
        // 声明分布式内存
        (* ram_style = "registers" *) reg [DATA_WIDTH-1:0] ram [0:DEPTH-1] = '{default: 0};
        
        // internal register
        // need reset
        reg [$clog2(DEPTH)-1:0] wr_ptr; // 指向队尾数据的下一个
        reg [$clog2(DEPTH)-1:0] rd_ptr; // 指向队首数据
        reg [$clog2(DEPTH):0] cnt; // 维护读写指针之间的距离

        reg [$clog2(DEPTH):0] next_cnt;
        wire wr_en = wdata_valid && wdata_rd;
        wire rd_en = rdata_valid && rdata_rd;

        // output
        assign rdata = ram[rd_ptr];
        assign rdata_valid = (cnt != 0);
        assign wdata_rd = (cnt != DEPTH);

        // debug
        assign current_depth = cnt;

        always @(*) begin
            case ({wr_en, rd_en})
                2'b00: next_cnt = cnt;
                2'b01: next_cnt = cnt - 1;
                2'b10: next_cnt = cnt + 1;
                2'b11: next_cnt = cnt;
                default: next_cnt = cnt;
            endcase
        end

        always @(posedge clk) begin
            if (~rst_n) begin
                cnt <= #TCQ 0;
            end
            else begin
                cnt <= #TCQ next_cnt;
            end
        end

        // Reset empties the FIFO through cnt and the pointers. Writes during
        // reset cannot become valid entries.
        always @(posedge clk) begin
            if (wr_en) begin
                ram[wr_ptr] <= #TCQ wdata;
            end
        end

        always @(posedge clk) begin
            if (~rst_n) begin
                wr_ptr <= #TCQ 0;
                rd_ptr <= #TCQ 0;
            end
            else begin
                if (wr_en) begin
                    wr_ptr <= #TCQ wr_ptr + 1;
                end

                if (rd_en) begin
                    rd_ptr <= #TCQ rd_ptr + 1;
                end
            end
        end
    end

endmodule
