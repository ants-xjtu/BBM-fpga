module tb_fwft_pifo();

    // 参数定义
    parameter DATA_WIDTH = 8;
    parameter DEPTH = 64;
    parameter BATCH = 16;
    parameter RANK_WIDTH = 16;
    parameter CLK_PERIOD = 10;
    
    // 信号声明
    reg clk;
    reg rst_n;
    wire [DATA_WIDTH-1:0] rdata;
    wire rdata_valid;
    reg rdata_rd;
    reg [DATA_WIDTH-1:0] wdata;
    reg [RANK_WIDTH-1:0] wrank;
    reg wdata_valid;
    
    // 时钟生成
    always #(CLK_PERIOD/2) clk = ~clk;
    
    // 实例化被测模块
    fwft_pifo #(
        .DATA_WIDTH(DATA_WIDTH),
        .DEPTH(DEPTH),
        .BATCH(BATCH),
        .RANK_WIDTH(RANK_WIDTH)
    ) uut (
        .clk(clk),
        .rst_n(rst_n),
        .rdata(rdata),
        .rdata_valid(rdata_valid),
        .rdata_rd(rdata_rd),
        .wdata(wdata),
        .wrank(wrank),
        .wdata_valid(wdata_valid)
    );
    
    // 测试过程
    integer i, j;
    integer error_count;
    
    initial begin
        // 初始化
        clk = 1;
        rst_n = 0;
        wdata = 0;
        wrank = 0;
        wdata_valid = 0;
        rdata_rd = 0;
        error_count = 0;
        
        // 复位
        #(CLK_PERIOD*20);
        #1;
        rst_n = 1;
        #(CLK_PERIOD);
        
        $display("========== test begin ==========");
        
        // 测试1: 写入一个完整的数据包
        $display("test1: w");
        wrank = 8'h01;
        for (i = 0; i < BATCH; i = i + 1) begin
            wdata = i;
            wdata_valid = 1;
            #(CLK_PERIOD);
        end
        wdata_valid = 0;
        
        // 等待一段时间，让数据进入PIFO
        #(CLK_PERIOD*20);
        
        // 读取数据包
        $display("test1: r");
        for (i = 0; i < BATCH; i = i + 1) begin
            rdata_rd = 1;
            #(CLK_PERIOD);
            if (rdata_valid) begin
                $display("r: %h", rdata);
            end
        end
        rdata_rd = 0;
        
        // 测试2: 写入多个不同优先级的数据包
        $display("\ntest2: w");
        for (j = 0; j < 3; j = j + 1) begin
            wrank = j; // 优先级递增
            for (i = 0; i < BATCH; i = i + 1) begin
                wdata = 100*j + i;
                wdata_valid = 1;
                #(CLK_PERIOD);
            end
            wdata_valid = 0;
            #(CLK_PERIOD*10);
        end
        
        // 读取所有数据包
        $display("test2: r");
        for (j = 0; j < 3; j = j + 1) begin
            for (i = 0; i < BATCH; i = i + 1) begin
                rdata_rd = 1;
                #(CLK_PERIOD);
                if (rdata_valid) begin
                    $display("prio %0d: data %h", j, rdata);
                end
            end
        end
        rdata_rd = 0;
        
        // 测试3: 同时读写
        $display("\ntest3: r/w");
        fork
            begin // 写入进程
                for (j = 0; j < 2; j = j + 1) begin
                    wrank = 5 - j; // 优先级递减
                    for (i = 0; i < BATCH; i = i + 1) begin
                        wdata = 200*j + i;
                        wdata_valid = 1;
                        #(CLK_PERIOD);
                    end
                    wdata_valid = 0;
                    #(CLK_PERIOD*5);
                end
            end
            begin // 读取进程
                #(CLK_PERIOD*30);
                for (i = 0; i < BATCH*2; i = i + 1) begin
                    rdata_rd = 1;
                    #(CLK_PERIOD);
                    if (rdata_valid) begin
                        $display("r/w: d %h", rdata);
                    end
                end
                rdata_rd = 0;
            end
        join
        
        #(CLK_PERIOD*1000);
        $finish;
    end
    
endmodule