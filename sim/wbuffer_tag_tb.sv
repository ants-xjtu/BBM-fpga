`timescale 1ns / 1ps

module wbuffer_tag_tb;

    // 参数定义（与原模块保持一致，或覆盖测试）
    parameter TAG_WIDTH  = 8; // 修改为 23 以匹配内部 BRAM 宽度
    parameter ADDR_WIDTH = 4;
    parameter TCQ        = 1;
    parameter CLK_PERIOD = 10;

    // 信号声明
    reg                  clk;
    reg                  rst_n;
    // 写端口
    reg [TAG_WIDTH-1:0]  tag_in;
    reg [ADDR_WIDTH-1:0] wr_tag_addr;
    reg                  wr_tag_en;
    // 读端口
    reg [ADDR_WIDTH-1:0] rd_tag_addr;
    wire [TAG_WIDTH-1:0] tag_out;
    reg                  rd_tag_en;

    // 例化被测模块 (DUT)
    wbuffer_tag #(
        .TAG_WIDTH(TAG_WIDTH),
        .ADDR_WIDTH(ADDR_WIDTH),
        .TCQ(TCQ)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .tag_in(tag_in),
        .wr_tag_addr(wr_tag_addr),
        .wr_tag_en(wr_tag_en),
        .rd_tag_addr(rd_tag_addr),
        .tag_out(tag_out),
        .rd_tag_en(rd_tag_en)
    );

    // 时钟产生
    initial clk = 1;
    always #(CLK_PERIOD/2) clk = ~clk;

    // 测试流程
    initial begin
        // --- 1. 初始化 ---
        rst_n       = 0;
        tag_in      = 0;
        wr_tag_addr = 0;
        wr_tag_en   = 0;
        rd_tag_addr = 0;
        rd_tag_en   = 0;
        
        #(CLK_PERIOD * 2);
        rst_n = 1;
        #(CLK_PERIOD * 2);

        // --- 2. 单地址写入并读取 (基本功能验证) ---
        $display("[%0t] Case 1: Simple Write and Read", $time);
        @(posedge clk);
        wr_tag_en   <= #TCQ 1;
        wr_tag_addr <= #TCQ 4'h05;
        tag_in      <= #TCQ 8'h55;
        
        @(posedge clk);
        wr_tag_en   <= #TCQ 0;
        // 开始发起读取
        rd_tag_en   <= #TCQ 1;
        rd_tag_addr <= #TCQ 4'h05;
        
        @(posedge clk);

        // --- 3. 连续流水线读写 (Stress Test) ---
        for (integer i = 0; i < 10; i = i + 1) begin
            @(posedge clk);
            wr_tag_en   <= #TCQ 1;
            wr_tag_addr <= #TCQ i;
            tag_in      <= #TCQ (8'h55 + i);
            
            // 同时读取前一个地址
            if (i > 0) begin
                rd_tag_en   <= #TCQ 1;
                rd_tag_addr <= #TCQ i - 1;
            end
        end

        // --- 4. 写后读 (RAW) 冲突验证 ---
        // 验证在同一拍对同一地址读写时的行为
        $display("[%0t] Case 3: RAW at same address", $time);
        @(posedge clk);
        wr_tag_en   <= #TCQ 1;
        wr_tag_addr <= #TCQ 4'hF;
        tag_in      <= #TCQ 8'hFF;
        
        rd_tag_en   <= #TCQ 1;
        rd_tag_addr <= #TCQ 4'hF;
        
        @(posedge clk);
        wr_tag_en <= #TCQ 0;
        rd_tag_en <= #TCQ 0;

        #1000;
        $finish;
    end

endmodule