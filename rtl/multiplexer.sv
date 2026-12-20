`timescale 1ns / 1ps

module multiplexer (
    input clk,
    input rst_n,
    // hb_switch assigns the statistics to probe indices.
    input wire [31:0] probe0,
    input wire [31:0] probe1,
    input wire [31:0] probe2,
    input wire [31:0] probe3,
    input wire [31:0] probe4,
    input wire [31:0] probe5,
    input wire [31:0] probe6,
    input wire [31:0] probe7,
    input wire [31:0] probe8,
    input wire [31:0] probe9,
    input wire [31:0] probe10,
    input wire [31:0] probe11,
    input wire [31:0] probe12,
    input wire [31:0] probe13,
    input wire [31:0] probe14,
    input wire [31:0] probe15,
    input wire [31:0] probe16,
    input wire [31:0] probe17,
    input wire [31:0] probe18,
    input wire [31:0] probe19,
    input wire [31:0] probe20,
    input wire [31:0] probe21,
    input wire [31:0] probe22,
    input wire [31:0] probe23,
    input wire [31:0] probe24,
    input wire [31:0] probe25,
    input wire [31:0] probe26,
    input wire [31:0] probe27,
    input wire [31:0] probe28,
    input wire [31:0] probe29,
    input wire [31:0] probe30,
    input wire [31:0] probe31,
    input wire [31:0] probe32,
    input wire [31:0] probe33,
    input wire [31:0] probe34,
    input wire [31:0] probe35,
    input wire [31:0] probe36,
    input wire [31:0] probe37,
    input wire [31:0] probe38,
    input wire [31:0] probe39,
    input wire [31:0] probe40,
    input wire [31:0] probe41,
    input wire [31:0] probe42,
    input wire [31:0] probe43,
    input wire [31:0] probe44,
    input wire [31:0] probe45,
    input wire [31:0] probe46,
    input wire [31:0] probe47,
    input wire [31:0] probe48,
    input wire [31:0] probe49,
    input wire [31:0] probe50,
    input wire [31:0] probe51,
    input wire [31:0] probe52,
    input wire [31:0] probe53,
    input wire [31:0] probe54,
    input wire [31:0] probe55,
    input wire [31:0] probe56,
    input wire [31:0] probe57,
    input wire [31:0] probe58,
    input wire [31:0] probe59,
    input wire [31:0] probe60,
    input wire [31:0] probe61,
    input wire [31:0] probe62,
    input wire [31:0] probe63,
    input wire [31:0] index,
    output reg [31:0] out
);

wire [32 * 64 - 1 : 0] probe_all;

reg [32 * 64 - 1 : 0] probe_all_reg;
reg [31:0] group_reg [0:7];
reg [2:0] group_sel_reg;

assign probe_all = {
    probe63, probe62, probe61, probe60, probe59, probe58, probe57, probe56, 
    probe55, probe54, probe53, probe52, probe51, probe50, probe49, probe48, 
    probe47, probe46, probe45, probe44, probe43, probe42, probe41, probe40, 
    probe39, probe38, probe37, probe36, probe35, probe34, probe33, probe32,
    probe31, probe30, probe29, probe28, probe27, probe26, probe25, probe24, 
    probe23, probe22, probe21, probe20, probe19, probe18, probe17, probe16, 
    probe15, probe14, probe13, probe12, probe11, probe10, probe9, probe8, 
    probe7, probe6, probe5, probe4, probe3, probe2, probe1, probe0
};

always @(posedge clk) begin
    if (!rst_n) begin
        probe_all_reg <= '0;
        group_sel_reg <= '0;
        for (int g = 0; g < 8; g++)
            group_reg[g] <= '0;
    end else begin
        probe_all_reg <= probe_all;

        // Select one word per group and pipeline its group index alongside it.
        for (int g = 0; g < 8; g++)
            group_reg[g] <= probe_all_reg[(g * 8 + index[2:0]) * 32 +: 32];
        group_sel_reg <= index[5:3];
    end

    // Stage 2 replaces the former hb_switch output register, including its reset latency.
    out <= group_reg[group_sel_reg];
end

endmodule
