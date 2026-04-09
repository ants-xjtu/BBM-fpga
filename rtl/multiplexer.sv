`timescale 1ns / 1ps

module multiplexer (
    input clk,
    input rst_n,
    input wire [31:0] probe0,  // start_traffic
    input wire [31:0] probe1,  // port_in
    input wire [31:0] probe2,  // pkt_valid
    input wire [31:0] probe3,  // pd_tx
    input wire [31:0] probe4,  // port_tx
    input wire [31:0] probe5,  // cell_tx
    input wire [31:0] probe6,  // total_pkt
    input wire [31:0] probe7,  // accepted_pkt
    input wire [31:0] probe8,  // total_dropped_pkt
    input wire [31:0] probe9,  // free_sram_cells
    input wire [31:0] probe10, // sram_voq_len_0
    input wire [31:0] probe11, // sram_voq_len_1
    input wire [31:0] probe12, // sram_voq_len_2
    input wire [31:0] probe13, // sram_voq_len_3
    input wire [31:0] probe14, // sram_voq_len_4
    input wire [31:0] probe15, // sram_voq_len_5
    input wire [31:0] probe16, // sram_voq_len_6
    input wire [31:0] probe17, // sram_voq_len_7
    input wire [31:0] probe18, // dram_voq_len_0
    input wire [31:0] probe19, // dram_voq_len_1
    input wire [31:0] probe20, // dram_voq_len_2
    input wire [31:0] probe21, // dram_voq_len_3
    input wire [31:0] probe22, // dram_voq_len_4
    input wire [31:0] probe23, // dram_voq_len_5
    input wire [31:0] probe24, // dram_voq_len_6
    input wire [31:0] probe25, // dram_voq_len_7
    input wire [31:0] probe26, // voq_len_0
    input wire [31:0] probe27, // voq_len_1
    input wire [31:0] probe28, // voq_len_2
    input wire [31:0] probe29, // voq_len_3
    input wire [31:0] probe30, // voq_len_4
    input wire [31:0] probe31, // voq_len_5
    input wire [31:0] probe32, // voq_len_6
    input wire [31:0] probe33, // voq_len_7
    input wire [31:0] probe34, // dropped_pkt_0
    input wire [31:0] probe35, // dropped_pkt_1
    input wire [31:0] probe36, // dropped_pkt_2
    input wire [31:0] probe37, // dropped_pkt_3
    input wire [31:0] probe38, // dropped_pkt_4
    input wire [31:0] probe39, // dropped_pkt_5
    input wire [31:0] probe40, // dropped_pkt_6
    input wire [31:0] probe41, // dropped_pkt_7
    input wire [31:0] probe42, // voq_state_0
    input wire [31:0] probe43, // voq_state_1
    input wire [31:0] probe44, // voq_state_2
    input wire [31:0] probe45, // voq_state_3
    input wire [31:0] probe46, // voq_state_4
    input wire [31:0] probe47, // voq_state_5
    input wire [31:0] probe48, // voq_state_6
    input wire [31:0] probe49, // voq_state_7
    input wire [31:0] probe50, // wbuffer_usage
    input wire [31:0] probe51,  // d_dram_write_en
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
    if(~rst_n) begin
        probe_all_reg <= 'b0;
        out <= 'b0;
    end
    else begin
        probe_all_reg <= probe_all;
        out <= probe_all_reg[index * 32 +: 32];
    end
end

endmodule