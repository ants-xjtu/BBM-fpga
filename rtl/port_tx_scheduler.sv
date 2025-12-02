`timescale 1ns / 1ps

module port_tx_scheduler #(
    parameter PD_WIDTH = 40,
    parameter PORT_WIDTH = 4,
    parameter PORT_NUM = 16,
    parameter CELL_NUM_WIDTH = 5,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter string PORT_RATE = "100G",
    localparam PREFETCH_BUFFER_SIZE = 1 << PREFETCH_ADDR_WIDTH,
    parameter TCQ = 1
) (
    // debug
    output [PORT_WIDTH-1:0] d_port_tx_r1,
    output [PORT_WIDTH-1:0] d_port_tx_r2,
    output [PORT_WIDTH-1:0] d_port_tx_r3,
    output [PORT_WIDTH-1:0] d_port_tx_r4,
    output [PORT_WIDTH-1:0] d_tdm_turn,
    output [CELL_NUM_WIDTH-1:0] d_cell_cnt [0:PORT_NUM-1],
    output [CELL_NUM_WIDTH-1:0] d_cell_num [0:PORT_NUM-1],
    // clock and reset
    input clk,
    input rst_n,
    // pd in
    input [PD_WIDTH-1:0] pd_in [0:PORT_NUM-1],
    input pd_valid_in [0:PORT_NUM-1],
    output reg pd_rd_in [0:PORT_NUM-1],
    // cell in
    input port_tx_in,
    input [PREFETCH_ADDR_WIDTH-1:0] next_prefetch_addr,
    // cell read
    output cell_tx_en,
    output [PREFETCH_ADDR_WIDTH-1:0] cell_read_prefetch_addr,
    // pd out
    output reg pd_tx,
    output reg cell_tx,
    output reg [PORT_WIDTH-1:0] port_tx,
    // start signal
    output reg running // need reset
);
    
    // internal reg
    // need reset
    reg [CELL_NUM_WIDTH-1:0] cell_cnt [0:PORT_NUM-1];
    reg [PORT_WIDTH-1:0] tdm_turn;
    reg pd_valid_in_reg [0:PORT_NUM-1];
    // do not need reset
    reg [PD_WIDTH-1:0] pd_in_reg [0:PORT_NUM-1] = '{default: 0};
    reg [PREFETCH_ADDR_WIDTH-1:0] next_prefetch_addr_reg [0:PORT_NUM-1] = '{default: 0};
    reg [PORT_WIDTH-1:0] port_tx_r1 = 0;
    reg [PORT_WIDTH-1:0] port_tx_r2 = 0;
    reg [PORT_WIDTH-1:0] port_tx_r3 = 0;
    reg [PORT_WIDTH-1:0] port_tx_r4 = 0;

    assign d_tdm_turn = tdm_turn;

    localparam TDM_GAP = (PORT_RATE == "100G") ? 15 :
                         (PORT_RATE == "200G") ? 7 :
                         (PORT_RATE == "400G") ? 3 : 0;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        else begin
            running <= #TCQ 1;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            tdm_turn <= #TCQ 0;
        end
        else begin
            tdm_turn <= #TCQ tdm_turn + 1;
            if (tdm_turn == TDM_GAP) begin
                tdm_turn <= #TCQ 0;
            end
        end
    end

    localparam PD_END = PREFETCH_ADDR_WIDTH + PORT_WIDTH + CELL_NUM_WIDTH;

    wire [CELL_NUM_WIDTH-1:0] cell_num_in [0:PORT_NUM-1];
    wire [PORT_WIDTH-1:0] port_in [0:PORT_NUM-1];
    wire [PREFETCH_ADDR_WIDTH-1:0] start_prefetch_addr [0:PORT_NUM-1];

    assign d_cell_num = cell_num_in;

    genvar i;
    generate
        for (i = 0; i < PORT_NUM; i++) begin
            assign {port_in[i], cell_num_in[i]} = pd_in_reg[i][PORT_WIDTH + CELL_NUM_WIDTH-1:0];
            assign start_prefetch_addr[i] = pd_in[i][PD_END-1:PORT_WIDTH+CELL_NUM_WIDTH];
        end
    endgenerate

    assign d_port_tx_r1 = port_tx_r1;
    assign d_port_tx_r2 = port_tx_r2;
    assign d_port_tx_r3 = port_tx_r3;
    assign d_port_tx_r4 = port_tx_r4;
    assign d_cell_cnt = cell_cnt;

    // cell tx out
    always @(posedge clk) begin
        if (~rst_n) begin
            pd_tx <= #TCQ 0;
            cell_tx <= #TCQ 0;
        end
        else begin
            pd_tx <= #TCQ (port_tx_r4 >= PORT_NUM) ? 1'b0 : (pd_rd_in[port_tx_r4] && pd_valid_in_reg[port_tx_r4]);
            cell_tx <= #TCQ port_tx_in;
            port_tx <= #TCQ port_tx_r4;
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
        end
        else begin
            port_tx_r1 <= #TCQ tdm_turn;
            port_tx_r2 <= #TCQ port_tx_r1;
            port_tx_r3 <= #TCQ port_tx_r2;
            port_tx_r4 <= #TCQ port_tx_r3;
        end
    end

    assign cell_read_prefetch_addr = next_prefetch_addr_reg[port_tx_r1];
    assign cell_tx_en = (port_tx_r1 >= PORT_NUM) ? 1'b0 : pd_valid_in_reg[port_tx_r1];

    integer j;
    // update cell cnt
    always @(posedge clk) begin
        if (~rst_n) begin
            for (j = 0; j < PORT_NUM; j++) begin
                cell_cnt[j] <= #TCQ 0;
            end
        end
        else begin
            if (port_tx_in) begin
                if (cell_cnt[port_tx_r4] == cell_num_in[port_tx_r4] - 1) begin
                    cell_cnt[port_tx_r4] <= #TCQ 0;
                end
                else begin
                    cell_cnt[port_tx_r4] <= #TCQ cell_cnt[port_tx_r4] + 1;
                end
            end
        end
    end

    // update next prefetch addr
    always @(posedge clk) begin
        if (~rst_n) begin
        end
        else begin
            for (j = 0; j < PORT_NUM; j++) begin
                if (pd_rd_in[j] && pd_valid_in[j]) begin
                    next_prefetch_addr_reg[j] <= #TCQ start_prefetch_addr[j];
                end
                else if (port_tx_r4 == j && port_tx_in) begin
                    next_prefetch_addr_reg[j] <= #TCQ next_prefetch_addr;
                end
            end
        end
    end

    // back pressure
    always @(*) begin
        for (j = 0; j < PORT_NUM; j++) begin
            if (~pd_valid_in_reg[j]) begin
                pd_rd_in[j] = 1;
            end
            else begin
                pd_rd_in[j] = port_tx_in && (port_tx_r4 == j) && (cell_cnt[j] == cell_num_in[j] - 1);
            end
        end
    end

    always @(posedge clk) begin
        if (~rst_n) begin
            for (j = 0; j < PORT_NUM; j++) begin
                pd_valid_in_reg[j] <= #TCQ 0;
            end
        end
        else begin
            for (j = 0; j < PORT_NUM; j++) begin
                if (pd_rd_in[j]) begin
                    if (pd_valid_in[j]) begin
                        pd_valid_in_reg[j] <= #TCQ 1;
                        pd_in_reg[j] <= #TCQ pd_in[j];
                    end
                    else begin
                        pd_valid_in_reg[j] <= #TCQ 0;
                        pd_in_reg[j] <= #TCQ 0;
                    end
                end
            end
        end
    end

endmodule