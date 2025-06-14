`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 04/03/2025 04:56:21 PM
// Design Name: 
// Module Name: fifo_test_distributed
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


module fifo_test_distributed(

    );
    parameter WIDTH = 32;
    parameter DEPTH = 16;
    parameter DEPTH_LOG = $clog2(DEPTH);

    reg clk;
    reg rst_n;
    reg rd_en;
    reg wr_en;
    reg [WIDTH-1:0] din;
    wire [WIDTH-1:0] dout;
    wire full;
    wire empty;
    wire [4:0] cnt;
//    wire [DEPTH_LOG:0] cnt_nxt;

    wire debug_wr;
    wire debug_rd;
    wire [DEPTH_LOG-1:0] wr_ptr;
    wire [DEPTH_LOG-1:0] rd_ptr;

    reg [3:0] test_case;
    reg [3:0] error_cnt;

    fifo_generator_0 uut (
        .clk(clk), .srst(rst_n),
        .wr_en(wr_en), .rd_en(rd_en),
        .din(din), .dout(dout),
        .full(full), .empty(empty)
//        .data_count(cnt)
    );

    always begin
        clk = 1'b1;
        #5;
        clk = 1'b0;
        #5;
    end

    initial begin
        din = 0;
        rst_n = 1'b1;
        wr_en = 0;
        rd_en = 0;
        error_cnt = 0;

        

        // test1: check rst_n
        test_case = 1;
        #15;
        rst_n = 1'b0;
        #10;
////        check_condition(empty, 1'b1);
////        check_condition(full, 1'b0);

        #40
        din = 32'h1;
        wr_en = 1'b1;
        #10;
        din = din + 1;
        #10;
        din = din + 1;
        #10;
        din = din + 1;
        #10;
        din = din + 1;
        #10;
        wr_en = 0;
        
        #10;
        rd_en = 1;
        
        #100;
        rd_en = 0;
        wr_en = 1;
        din = din + 1;
        #10;
        din = din + 1;
        #10;
        din = din + 1;
        #10;
        din = din + 1;
        #10;
        wr_en = 0;
        
//        din = din + 1;
//        wr_en = 1'b1;
//        #10;
//        wr_en = 1'b0;
        

//        rd_en = 1'b1;
//        #10;
//        rd_en = 1'b0;

//        // test2: check read after write
//        test_case = 2;
//        write_data(8'hA5);
//        read_data();
////        read_and_check(8'hA5);
        
//        // test3: continuous write
//        test_case = 3;
//        din = 1;
//        repeat(DEPTH) begin
//            write_data(din);
//            din = din + 1;
//        end
////        check_condition(full, 1'b1);
//        attempt_overwrite();

//        // test4: continuous read
//        test_case = 4;
//        repeat(DEPTH) read_data();
////        check_condition(empty, 1'b1);
//        attempt_overread();

//        // test5: read and write simultanously
//        test_case = 5;
//        fork
//            begin: write_thread
//                repeat(10) begin
//                    #7;
//                    write_data($random);
//                end
//            end
//            begin: read_thread
//                repeat(10) begin
//                    #3;
//                    read_data();
//                end
//            end
//        join

//        // 测试用例6：wrap around
//        test_case = 6;
//        repeat(DEPTH*2) begin
//            write_data($random);
//            read_data();
//        end

//        // 测试完成
//        #100;
//        $display("[%t] 测试完成，错误总数：%0d", $time, error_cnt);
//        $finish;
    end


    // 写数据任务
    task write_data(input [WIDTH-1:0] data);
        if(!full) begin
            din = data;
            wr_en = 1'b1;
            #10;
            wr_en = 1'b0;
            $display("[%t] 写入数据：0x%h", $time, data);
        end else begin
            $display("[%t] 忽略满队列写入", $time);
        end
    endtask

    // 读数据任务
    task read_data();
        if(!empty) begin
            rd_en = 1'b1;
            #10;
            rd_en = 1'b0;
            $display("[%t] 读取数据：0x%h", $time, dout);
        end else begin
            $display("[%t] 忽略空队列读取", $time);
        end
    endtask

    // 带验证的读操作
    task read_and_check(input [WIDTH-1:0] expected);
        begin
            read_data();
            if(dout !== expected) begin
                $error("[%t] 数据不匹配！期望值：0x%h，实际值：0x%h", 
                    $time, expected, dout);
                error_cnt = error_cnt + 1;
            end
        end
    endtask

    // 尝试非法写入
    task attempt_overwrite();
        begin
            din = 8'hFF;
            wr_en = 1'b1;
            #10;
            wr_en = 1'b0;
        end
    endtask

    // 尝试非法读取
    task attempt_overread();
        begin
            rd_en = 1'b1;
            #10;
            rd_en = 1'b0;
        end
    endtask

    // 条件检查任务
    task check_condition(input actual, input expected);
    begin
        if(actual !== expected) begin
            $error("[%t] 测试用例%d失败（期望：%h，实际：%h）",
                $time, test_case, expected, actual);
            error_cnt = error_cnt + 1;
        end
    end
    endtask

//    // 仿真结束条件
//    initial begin
//        #1000; // 防止无限循环
//        $display("仿真超时！");
//        $finish;
//    end
    
endmodule
