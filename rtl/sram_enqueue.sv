`timescale 1ns / 1ps

module sram_enqueue #(
    parameter CELL_DATA_WIDTH = 4096,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_WIDTH = 3,
    parameter PORT_NUM = 8,
    parameter TCQ = 1
)(
    input clk,
    input rst_n,
    // pkt in
    input [PORT_WIDTH-1:0] port_in,
    input [CELL_NUM_WIDTH-1:0] cell_num_in,
    input pkt_valid,
    output reg next_pkt,
    // sram enqueue
    output reg pkt_drop,
    output reg sram_enqueue,
    output reg [PORT_WIDTH-1:0] sram_enqueue_port,
    output reg [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num,
    output reg [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer,
    // cell in
    input [CELL_DATA_WIDTH-1:0] cell_in,
    input cell_valid_in,
    output reg cell_rd,
    // sram cell out
    output [CELL_DATA_WIDTH-1:0] cell_write_to_sram,
    output reg sram_write_en,
    input [SRAM_ADDR_WIDTH-1:0] sram_write_addr,
    // dram cell out
    output reg dram_write_en,
    output [CELL_DATA_WIDTH-1:0] cell_write_to_dram,
    output [PORT_WIDTH-1:0] cell_write_to_dram_port,
    // congestion manager
    input [1:0] admission_grant_map [0:PORT_NUM-1],
    // start signal
    output reg running
    );

    localparam IDLE = 3'b000;
    localparam PD_JUDGE = 3'b001;
    localparam PD_ENQ_SRAM = 3'b010;
    localparam PD_ENQ_SRAM_LAST = 3'b011;
    localparam PD_DROP = 3'b100;
    localparam PD_DROP_LAST = 3'b101;
    localparam PD_ENQ_DRAM = 3'b110;
    localparam PD_ENQ_DRAM_LAST = 3'b111;

    localparam AQM_DROP = 2'b00;
    localparam DT_DROP = 2'b01;
    localparam ENQ_SRAM = 2'b10;
    localparam ENQ_DRAM = 2'b11;

    // internal reg
    // need reset
    reg [2:0] state;
    reg [CELL_NUM_WIDTH-1:0] cnt;
    // do not need reset
    reg [PORT_WIDTH-1:0] port_in_reg = 0;
    reg [CELL_NUM_WIDTH-1:0] cell_num_in_reg = 0;
    reg [SRAM_ADDR_WIDTH-1:0] start_sram_buffer_reg = 0;

    assign cell_write_to_sram = cell_in;
    assign cell_write_to_dram = cell_in;
    assign cell_write_to_dram_port = port_in_reg;

    assign sram_enqueue_cell_num = cell_num_in_reg;
    assign sram_enqueue_port = port_in_reg;
    assign sram_enqueue_start_buffer = start_sram_buffer_reg;

    always @(*) begin
        case (state)
            IDLE: begin
                sram_write_en = 0;
                dram_write_en = 0;
                pkt_drop = 0;
                sram_enqueue = 0;
            end
            PD_JUDGE: begin
                sram_enqueue = 0;
                pkt_drop = 0;
                case (admission_grant_map[port_in_reg])
                    ENQ_SRAM: begin
                        sram_write_en = 1;
                        dram_write_en = 0;
                    end
                    ENQ_DRAM: begin
                        sram_write_en = 0;
                        dram_write_en = 1;
                    end
                    default: begin
                        // AQM_DROP and DT_DROP share the packet drop path.
                        sram_write_en = 0;
                        dram_write_en = 0;
                    end
                endcase
            end
            PD_ENQ_SRAM: begin
                sram_enqueue = 0;
                sram_write_en = 1;
                dram_write_en = 0;
                pkt_drop = 0;
            end
            PD_ENQ_SRAM_LAST: begin
                sram_enqueue = 1;
                sram_write_en = 1;
                dram_write_en = 0;
                pkt_drop = 0;
            end
            PD_ENQ_DRAM: begin
                sram_enqueue = 0;
                sram_write_en = 0;
                dram_write_en = 1;
                pkt_drop = 0;
            end
            PD_ENQ_DRAM_LAST: begin
                sram_enqueue = 0;
                sram_write_en = 0;
                dram_write_en = 1;
                pkt_drop = 0;
            end
            PD_DROP: begin
                sram_enqueue = 0;
                sram_write_en = 0;
                dram_write_en = 0;
                pkt_drop = 0;
            end
            PD_DROP_LAST: begin
                sram_enqueue = 0;
                sram_write_en = 0;
                dram_write_en = 0;
                pkt_drop = 1;
            end
            default: begin
                sram_enqueue = 0;
                sram_write_en = 0;
                dram_write_en = 0;
                pkt_drop = 0;
            end
        endcase
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
            cnt <= #TCQ 0;
            cell_rd <= #TCQ 0;
            next_pkt <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            cell_rd <= #TCQ 1;
            case (state)
                IDLE: begin
                    if (pkt_valid) begin
                        cell_num_in_reg <= #TCQ cell_num_in;
                        port_in_reg <= #TCQ port_in;
                        state <= #TCQ PD_JUDGE;
                        cnt <= # TCQ 1;
                        next_pkt <= #TCQ 0;
                    end
                    else begin
                        next_pkt <= #TCQ 1;
                    end
                end
                PD_JUDGE: begin
                    start_sram_buffer_reg <= #TCQ sram_write_addr;
                    cnt <= #TCQ cnt + 1;
                    case (admission_grant_map[port_in_reg])
                        ENQ_SRAM: begin
                            state <= #TCQ PD_ENQ_SRAM;
                        end
                        ENQ_DRAM: begin
                            state <= #TCQ PD_ENQ_DRAM;
                        end
                        default: begin
                            // AQM_DROP and DT_DROP share the packet drop path.
                            state <= #TCQ PD_DROP;
                        end
                    endcase
                end
                PD_ENQ_SRAM: begin
                    cnt <= #TCQ cnt + 1;
                    if (cnt == cell_num_in_reg - 1) begin
                        state <= #TCQ PD_ENQ_SRAM_LAST;
                        next_pkt <= #TCQ 1;
                    end
                    else begin
                        next_pkt <= #TCQ 0;
                    end
                end
                PD_ENQ_SRAM_LAST: begin
                    if (pkt_valid) begin
                        cell_num_in_reg <= #TCQ cell_num_in;
                        port_in_reg <= #TCQ port_in;
                        cnt <= # TCQ 1;
                        state <= #TCQ PD_JUDGE;
                        next_pkt <= #TCQ 0;
                    end
                    else begin
                        cnt <= #TCQ 0;
                        state <= #TCQ IDLE;
                        next_pkt <= #TCQ 1;
                    end
                end
                PD_ENQ_DRAM: begin
                    cnt <= #TCQ cnt + 1;
                    if (cnt == cell_num_in_reg - 1) begin
                        state <= #TCQ PD_ENQ_DRAM_LAST;
                        next_pkt <= #TCQ 1;
                    end
                    else begin
                        next_pkt <= #TCQ 0;
                    end
                end
                PD_ENQ_DRAM_LAST: begin
                    if (pkt_valid) begin
                        cell_num_in_reg <= #TCQ cell_num_in;
                        port_in_reg <= #TCQ port_in;
                        cnt <= # TCQ 1;
                        state <= #TCQ PD_JUDGE;
                        next_pkt <= #TCQ 0;
                    end
                    else begin
                        cnt <= #TCQ 0;
                        state <= #TCQ IDLE;
                        next_pkt <= #TCQ 1;
                    end
                end
                PD_DROP: begin
                    cnt <= #TCQ cnt + 1;
                    if (cnt == cell_num_in_reg - 1) begin
                        state <= #TCQ PD_DROP_LAST;
                        next_pkt <= #TCQ 1;
                    end
                end
                PD_DROP_LAST: begin
                    if (pkt_valid) begin
                        cell_num_in_reg <= #TCQ cell_num_in;
                        port_in_reg <= #TCQ port_in;
                        cnt <= # TCQ 1;
                        state <= #TCQ PD_JUDGE;
                        next_pkt <= #TCQ 0;
                    end
                    else begin
                        cnt <= #TCQ 0;
                        state <= #TCQ IDLE;
                        next_pkt <= #TCQ 1;
                    end
                end
                default: begin
                    state <= #TCQ IDLE;
                    cnt <= #TCQ 0;
                    next_pkt <= #TCQ 1;
                end
            endcase
        end
    end

endmodule
