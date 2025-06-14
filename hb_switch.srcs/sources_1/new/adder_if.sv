// 文件名：add_if.sv
`ifndef ADD_IF_SV
`define ADD_IF_SV

interface add_if;
    logic [7:0] a;   // 输入 a
    logic [7:0] b;   // 输入 b
    logic [7:0] c;   // 输出 c

    // Master 视图：外部提供 a 和 b，接收 c
    modport master (
        output a, b,  // 外部驱动 a 和 b
        input  c      // 子模块输出 c
    );

    // Slave 视图：子模块接收 a 和 b，输出 c
    modport slave (
        input  a, b,  // 子模块接收 a 和 b
        output c      // 子模块驱动 c
    );
endinterface

`endif