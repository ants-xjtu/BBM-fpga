`timescale 1ns / 1ps

module check_cache_tb;

    // 参数定义
    parameter TAG_WIDTH = 23;
    parameter CACHE_ADDR_WIDTH = 6;
    parameter TCQ = 1;
    parameter CLK_PERIOD = 10;

    // 信号声明
    reg clk;
    reg rst_n;
    reg [TAG_WIDTH-1:0] tag_lhs_in;
    reg tag_lhs_valid_in;
    reg [TAG_WIDTH-1:0] tag_rhs_in;
    reg tag_rhs_valid_in;
    reg [CACHE_ADDR_WIDTH-1:0] cache_addr_in;

    wire [CACHE_ADDR_WIDTH-1:0] cache_addr_out;
    wire cache_hit;
    reg check_rd;

    // 例化被测模块 (DUT)
    check_cache #(
        .TAG_WIDTH(TAG_WIDTH),
        .CACHE_ADDR_WIDTH(CACHE_ADDR_WIDTH),
        .TCQ(TCQ)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .tag_lhs_in(tag_lhs_in),
        .tag_lhs_valid_in(tag_lhs_valid_in),
        .tag_rhs_in(tag_rhs_in),
        .tag_rhs_valid_in(tag_rhs_valid_in),
        .cache_addr_in(cache_addr_in),
        .cache_addr_out(cache_addr_out),
        .cache_hit(cache_hit),
        .check_rd(check_rd)
    );

    // 时钟产生
    initial clk = 1;
    always #(CLK_PERIOD/2) clk = ~clk;

    // 测试流程
    initial begin
        // --- 情况 1: 初始化与复位 ---
        rst_n = 0;
        tag_lhs_in = 0;
        tag_lhs_valid_in = 0;
        tag_rhs_in = 0;
        tag_rhs_valid_in = 0;
        cache_addr_in = 0;
        check_rd = 1;
        
        #1;
        #(CLK_PERIOD);
        rst_n = 1;
        #(CLK_PERIOD);

        // --- 情况 2: 标签匹配 (Cache Hit) ---
        // 输入相同标签，且 Valid 均为高
        tag_lhs_in = 23'hABCDE;
        tag_lhs_valid_in = 1;
        tag_rhs_in = 23'hABCDE;
        tag_rhs_valid_in = 1;
        cache_addr_in = 6'h1F;
        #(CLK_PERIOD);

        // --- 情况 3: 标签不匹配 (Cache Miss - Tag Mismatch) ---
        tag_lhs_in = 23'h11111;
        tag_rhs_in = 23'h22222;
        #(CLK_PERIOD);

        // --- 情况 4: LHS 无效 (Cache Miss - LHS Invalid) ---
        tag_lhs_in = 23'hAAAAA;
        tag_rhs_in = 23'hAAAAA;
        tag_lhs_valid_in = 0; // LHS 无效
        tag_rhs_valid_in = 1;
        #(CLK_PERIOD);

        // --- 情况 5: RHS 无效 (Cache Miss - RHS Invalid) ---
        tag_lhs_valid_in = 1;
        tag_rhs_valid_in = 0; // RHS 无效
        #(CLK_PERIOD);

        // --- 情况 6: 地址更新测试 ---
        tag_lhs_in = 23'h55555;
        tag_rhs_in = 23'h55555;
        tag_lhs_valid_in = 1;
        tag_rhs_valid_in = 1;
        cache_addr_in = 6'h3A; // 更换地址
        #(CLK_PERIOD);

        tag_lhs_in = 23'h12345;
        tag_rhs_in = 23'h12345;
        tag_lhs_valid_in = 1;
        tag_rhs_valid_in = 1;
        cache_addr_in = 6'h3A; // 更换地址
        #(CLK_PERIOD);

        check_rd = 0;

        tag_lhs_in = 23'h66666;
        tag_rhs_in = 23'h66666;
        tag_lhs_valid_in = 1;
        tag_rhs_valid_in = 1;
        cache_addr_in = 6'h5A;

        #(CLK_PERIOD); 
        check_rd = 1;

        #(CLK_PERIOD);
        tag_lhs_valid_in = 0;
        tag_rhs_valid_in = 0;

        #1000;
        $finish;
    end

endmodule