`timescale 1ns / 1ps

module global_pd_fifo #(
    parameter PD_WIDTH = 128,
    parameter PD_NUM_WIDTH = 10,
    parameter TCQ = 1
)(
    // // clock and reset
    // input clk,
    // input rst_n,
    // // read ports
    // input rd_en,
    // output [PD_WIDTH-1:0] dout,
    // output reg empty,
    // // write ports
    // input wr_en,
    // input [PD_WIDTH-1:0] din,
    // output reg full

    // clock and reset
    input clk,
    input rst_n,
    // read ports
    output reg [PD_WIDTH-1:0] rdata,
    output reg rdata_valid,
    input rdata_rd,
    // write ports
    input [PD_WIDTH-1:0] wdata,
    input wdata_valid,
    output wdata_rd,
    // debug ports
    output [PD_NUM_WIDTH:0] d_cnt
    );

    // localparam DEPTH = 1 << PD_NUM_WIDTH;

    // localparam BRAM_ADDR_WIDTH = 10;
    // localparam BRAM_DATA_WIDTH = 128;

    // wire [BRAM_DATA_WIDTH-1:0] b_din;
    // wire [BRAM_ADDR_WIDTH-1:0] b_wr_ptr;
    // wire [BRAM_DATA_WIDTH-1:0] b_dout;
    // wire [BRAM_ADDR_WIDTH-1:0] b_rd_ptr;

    // reg [PD_NUM_WIDTH:0] cnt_nxt;
    // reg [PD_NUM_WIDTH:0] cnt = 0;
    // reg [PD_NUM_WIDTH-1:0] rd_ptr = 0;
    // reg [PD_NUM_WIDTH-1:0] wr_ptr = 0;

    // assign dout = b_dout;
    // assign b_din = din;
    // assign b_rd_ptr = rd_ptr;
    // assign b_wr_ptr = wr_ptr;

    // assign d_cnt = cnt;

    // assign write = ~full & wr_en;
    // assign read = ~empty & rd_en;

    // assign write_ram = write;
    // assign read_ram = (empty) ? write_ram : read;

    // assign head = rd_ptr;
    // assign tail = wr_ptr;

    // always @(*) begin
    //     case ({write, read})
    //         2'b00: cnt_nxt = cnt;
    //         2'b01: cnt_nxt = cnt - 1;
    //         2'b10: cnt_nxt = cnt + 1;
    //         2'b11: cnt_nxt = cnt;
    //         default: cnt_nxt = cnt;
    //     endcase
    // end

    // always @(posedge clk) begin
    //     if (~rst_n) begin
    //         empty <= #TCQ 1;
    //         full <= #TCQ 1;
    //     end
    //     else begin
    //         cnt <= #TCQ cnt_nxt;
    //         full <= #TCQ (cnt_nxt == DEPTH);
    //         empty <= #TCQ (cnt_nxt == 0);
    //         if (write_ram) begin
    //             wr_ptr <= #TCQ wr_ptr + 1;
    //         end
    //         if (read_ram && (cnt_nxt > 0)) begin
    //             rd_ptr <= #TCQ rd_ptr + 1;
    //         end
    //     end
    // end

    // global_pd_mem global_pd_mem_i (
    //     // port A
    //     .clka(clk),
    //     .ena(write_ram),
    //     .wea(write_ram),
    //     .dina(b_din),
    //     .addra(b_wr_ptr),
    //     // port B
    //     .clkb(clk),
    //     .enb(read_ram),
    //     .web(1'b0),
    //     .doutb(b_dout),
    //     .addrb(b_rd_ptr)
    // );

    localparam DEPTH = 1 << PD_NUM_WIDTH;

    // 制定block ram存储，设置深度多一个
    (* ram_style = "block" *) reg [PD_WIDTH-1:0] ram [0:DEPTH] = '{default: 0};

    reg [$clog2(DEPTH)-1:0] wr_ptr = 0; // 指向队尾数据的下一个
    reg [$clog2(DEPTH)-1:0] rd_ptr = 0; // 指向队首数据
    reg [$clog2(DEPTH):0] cnt = 0; // 维护读写指针之间的距离

    assign d_cnt = cnt;
    assign wdata_rd = (rst_n) && (cnt != DEPTH);

    always @(posedge clk) begin
        if (~rst_n) begin
            rdata_valid <= #TCQ 0;
            rdata <= #TCQ 0;
        end
        else begin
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
