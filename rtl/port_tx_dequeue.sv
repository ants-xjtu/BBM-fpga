`timescale 1ns / 1ps

module port_tx_dequeue #(
    parameter PD_WIDTH = 40,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter CELL_ID_WIDTH = 64,
    parameter CELL_NUM_WIDTH = 5,
    parameter PORT_WIDTH = 4,
    parameter PACKED_CELL_NUM = 30,
    parameter TCQ = 1
)(
    // clk and reset
    input clk,
    input rst_n,
    // pd in
    input [PD_WIDTH-1:0] pd_in,
    input pd_valid_in,
    output reg pd_rd, // whether to read next PD
    // pd out
    output [PD_WIDTH-1:0] pd_out,
    output reg pd_valid_out,
    output [PORT_WIDTH-1:0] pd_port,
    // sram read
    output reg sram_read_to_tx,
    output [PORT_WIDTH-1:0] sram_dequeue_tx_port,
    output [CELL_NUM_WIDTH-1:0] sram_dequeue_tx_cell_num,
    output [SRAM_ADDR_WIDTH-1:0] sram_dequeue_tx_start_buffer,
    output [PREFETCH_ADDR_WIDTH-1:0] sram_dequeue_tx_prefetch_buffer,
    output reg [CELL_ID_WIDTH-1:0] sram_dequeue_tx_cell_id = 0, // do not need reset
    output reg sram_read_to_tx_first,
    output reg sram_dequeue_tx,
    // dram read
    output reg dram_read_en,
    output [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_dequeue_bucket,
    output [WBUFFER_ADDR_WIDTH-1:0] dram_dequeue_wbuffer,
    output [PORT_WIDTH-1:0] dram_dequeue_port,
    output [CELL_NUM_WIDTH-1:0] dram_dequeue_cell_num,
    output [PREFETCH_ADDR_WIDTH-1:0] dram_dequeue_prefetch_buffer,
    output reg [CELL_ID_WIDTH-1:0] dram_dequeue_cell_id = 0, // do not need reset
    // prefetch buffer alloc port
    input [PREFETCH_ADDR_WIDTH-1:0] next_prefetch_addr, // next cell write addr of prefetch buffer
    output reg alloc_prefetch, // whether allocate one cell room
    // start signal
    output reg running // need reset
    );

    localparam SRAM = 1'b0;
    localparam DRAM = 1'b1;

    localparam IDLE = 2'b00;
    localparam PD_FIRST = 2'b01;
    localparam PD_MID = 2'b10;
    localparam PD_LAST = 2'b11;

    localparam SRAM_PD_END = SRAM_ADDR_WIDTH + 1 + PORT_WIDTH + CELL_NUM_WIDTH;
    localparam DRAM_PD_END = WBUFFER_ADDR_WIDTH + DRAM_BUCKET_ADDR_WIDTH + 1 + PORT_WIDTH + CELL_NUM_WIDTH;

    localparam CELL_NUM_PER_PD = 3;

    // internal reg
    // need reset
    reg [CELL_ID_WIDTH-1:0] cell_id_gen; // id generator
    reg [1:0] state;
    reg [CELL_NUM_WIDTH-1:0] cell_cnt;
    reg [CELL_NUM_WIDTH-1:0] packed_cell_cnt;
    // do not need reset
    reg [PD_WIDTH-1:0] pd_reg = 0; // registered PD
    reg [PREFETCH_ADDR_WIDTH-1:0] start_prefetch_buffer_reg = 0;

    wire [CELL_NUM_WIDTH-1:0] cell_num;
    wire [PORT_WIDTH-1:0] port;
    wire location;
    wire [SRAM_ADDR_WIDTH-1:0] sram_start_addr;
    wire [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_bucket_addr;
    wire [WBUFFER_ADDR_WIDTH-1:0] wbuffer_start_addr;

    assign {location, port, cell_num} = pd_reg[CELL_NUM_WIDTH + PORT_WIDTH:0];
    assign sram_start_addr = pd_reg[SRAM_PD_END-1:CELL_NUM_WIDTH+PORT_WIDTH+1];
    assign {wbuffer_start_addr, dram_bucket_addr} = pd_reg[DRAM_PD_END-1:CELL_NUM_WIDTH+PORT_WIDTH+1];

    // output logic
    assign sram_dequeue_tx_start_buffer = sram_start_addr;
    assign sram_dequeue_tx_cell_num = cell_num;
    assign sram_dequeue_tx_port = port;
    assign sram_dequeue_tx_prefetch_buffer = next_prefetch_addr;

    assign dram_dequeue_cell_num = cell_num;
    assign dram_dequeue_port = port;
    assign dram_dequeue_prefetch_buffer = next_prefetch_addr;
    assign dram_dequeue_bucket = dram_bucket_addr;
    assign dram_dequeue_wbuffer = wbuffer_start_addr;

    wire [CELL_NUM_WIDTH-1:0] cell_num_out;
    assign cell_num_out = (location == SRAM)? cell_num : CELL_NUM_PER_PD;

    assign pd_out = {start_prefetch_buffer_reg, port, cell_num_out};
    assign pd_port = port;

    always @(*) begin
        case (state)
            IDLE : begin
                sram_read_to_tx = 0;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx = 0;
                dram_read_en = 0;
                alloc_prefetch = 0;
                pd_valid_out = 0;
            end
            PD_FIRST: begin
                if (location == SRAM) begin
                    sram_read_to_tx = 1;
                    sram_read_to_tx_first = 1;
                    sram_dequeue_tx = 0;
                    dram_read_en = 0;
                end
                else begin
                    sram_read_to_tx = 0;
                    sram_read_to_tx_first = 0;
                    sram_dequeue_tx = 0;
                    dram_read_en = 1;
                end
                alloc_prefetch = 1;
                pd_valid_out = 0;
            end
            PD_MID: begin
                if (location == SRAM) begin
                    sram_read_to_tx = 1;
                    sram_read_to_tx_first = 0;
                    sram_dequeue_tx = 0;
                    dram_read_en = 0;
                end
                else begin
                    sram_read_to_tx = 0;
                    sram_read_to_tx_first = 0;
                    sram_dequeue_tx = 0;
                    dram_read_en = 1;
                end
                alloc_prefetch = 1;
                pd_valid_out = 0;
            end
            PD_LAST: begin
                if (location == SRAM) begin
                    sram_read_to_tx = 1;
                    sram_read_to_tx_first = 0;
                    sram_dequeue_tx = 1;
                    dram_read_en = 0;
                end
                else begin
                    sram_read_to_tx = 0;
                    sram_read_to_tx_first = 0;
                    sram_dequeue_tx = 0;
                    dram_read_en = 1;
                end
                alloc_prefetch = 1;
                pd_valid_out = 1;
            end
            default: begin
                sram_read_to_tx = 0;
                sram_read_to_tx_first = 0;
                sram_dequeue_tx = 0;
                dram_read_en = 0;
                alloc_prefetch = 0;
                pd_valid_out = 0;
            end
        endcase
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            state <= #TCQ IDLE;
            pd_rd <= #TCQ 0;
            cell_cnt <= #TCQ 0;
            cell_id_gen <= #TCQ 0;
            packed_cell_cnt <= #TCQ 0;
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
            case (state)
                IDLE: begin
                    if (pd_valid_in) begin
                        state <= #TCQ PD_FIRST;
                        pd_reg <= #TCQ pd_in;
                        sram_dequeue_tx_cell_id <= #TCQ cell_id_gen;
                        dram_dequeue_cell_id <= #TCQ cell_id_gen;
                        cell_id_gen <= #TCQ cell_id_gen + 1;
                        cell_cnt <= #TCQ 1;
                        packed_cell_cnt <= #TCQ 1;
                        pd_rd <= #TCQ 0;
                    end
                    else begin
                        pd_rd <= #TCQ 1;
                    end
                end
                PD_FIRST: begin
                    cell_cnt <= #TCQ cell_cnt + 1;
                    packed_cell_cnt <= #TCQ packed_cell_cnt + 1;
                    start_prefetch_buffer_reg <= #TCQ next_prefetch_addr; // update head address
                    sram_dequeue_tx_cell_id <= #TCQ cell_id_gen;
                    dram_dequeue_cell_id <= #TCQ cell_id_gen;
                    cell_id_gen <= #TCQ cell_id_gen + 1;
                    state <= #TCQ PD_MID;
                end
                PD_MID: begin
                    cell_cnt <= #TCQ cell_cnt + 1;
                    packed_cell_cnt <= #TCQ packed_cell_cnt + 1;
                    sram_dequeue_tx_cell_id <= #TCQ cell_id_gen;
                    dram_dequeue_cell_id <= #TCQ cell_id_gen;
                    cell_id_gen <= #TCQ cell_id_gen + 1;
                    if (location == SRAM) begin
                        if (cell_cnt == cell_num - 1) begin
                            state <= #TCQ PD_LAST;
                            pd_rd <= #TCQ 1;
                        end
                    end
                    else begin
                        if (packed_cell_cnt == PACKED_CELL_NUM - 1) begin
                            state <= #TCQ PD_LAST;
                            pd_rd <= #TCQ 1;
                        end
                        else if (cell_cnt == CELL_NUM_PER_PD - 1) begin
                            state <= #TCQ PD_LAST;
                        end
                    end
                end
                PD_LAST: begin
                    if (location == SRAM) begin
                        if (pd_valid_in) begin
                            state <= #TCQ PD_FIRST;
                            pd_reg <= #TCQ pd_in;
                            cell_cnt <= #TCQ 1;
                            packed_cell_cnt <= #TCQ 1;
                            sram_dequeue_tx_cell_id <= #TCQ cell_id_gen;
                            dram_dequeue_cell_id <= #TCQ cell_id_gen;
                            cell_id_gen <= #TCQ cell_id_gen + 1;
                            pd_rd <= #TCQ 0;
                        end
                        else begin
                            pd_rd <= #TCQ 1;
                            state <= #TCQ IDLE;
                            cell_cnt <= #TCQ 0;
                            packed_cell_cnt <= #TCQ 0;
                        end
                    end
                    else begin
                        if (pd_rd) begin
                            if (pd_valid_in) begin
                                state <= #TCQ PD_FIRST;
                                pd_reg <= #TCQ pd_in;
                                cell_cnt <= 1;
                                packed_cell_cnt <= #TCQ 1;
                                sram_dequeue_tx_cell_id <= #TCQ cell_id_gen;
                                dram_dequeue_cell_id <= #TCQ cell_id_gen;
                                cell_id_gen <= #TCQ cell_id_gen + 1;
                                pd_rd <= #TCQ 0;
                            end
                            else begin
                                pd_rd <= #TCQ 1;
                                state <= #TCQ IDLE;
                                cell_cnt <= #TCQ 0;
                                packed_cell_cnt <= #TCQ 0;
                            end
                        end
                        else begin
                            state <= #TCQ PD_FIRST;
                            cell_cnt <= 1;
                            packed_cell_cnt <= #TCQ packed_cell_cnt + 1;
                            sram_dequeue_tx_cell_id <= #TCQ cell_id_gen;
                            dram_dequeue_cell_id <= #TCQ cell_id_gen;
                            cell_id_gen <= #TCQ cell_id_gen + 1;
                        end
                    end
                end
            endcase
        end
    end

endmodule
