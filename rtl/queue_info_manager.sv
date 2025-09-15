`timescale 1ns / 1ps

module queue_info_manager #(
    parameter PORT_NUM = 16,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256,
    parameter DRAM_VOQ_FIFO_DEPTH = 65536,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // port tx credit update
    input increase_port_tx_credit [0:PORT_NUM-1],
    input [PREFETCH_ADDR_WIDTH:0] port_tx_credit_received [0:PORT_NUM-1],
    input decrease_port_tx_credit [0:PORT_NUM-1],
    input [PREFETCH_ADDR_WIDTH:0] port_tx_credit_consumed [0:PORT_NUM-1],
    // sram to dram credit update
    input increase_sram_to_dram_credit,
    input [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_received,
    input decrease_sram_to_dram_credit,
    input [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_consumed,
    // sram read to tx credit update
    input increase_sram_read_to_tx_credit,
    input [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_received,
    input decrease_sram_read_to_tx_credit,
    input [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_consumed,
    // sram read to dram credit update
    input increase_sram_read_to_dram_credit,
    input [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_received,
    input decrease_sram_read_to_dram_credit,
    input [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_consumed,
    // dram read to tx credit update
    input increase_dram_read_to_tx_credit,
    input [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_received,
    input decrease_dram_read_to_tx_credit,
    input [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_consumed,
    // dram voq
    input increase_dram_voq_balance [0:PORT_NUM-1],
    input [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_received [0:PORT_NUM-1],
    input decrease_dram_voq_balance [0:PORT_NUM-1],
    input [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_consumed [0:PORT_NUM-1],
    // credit output
    output [PREFETCH_ADDR_WIDTH:0] port_tx_credit [0:PORT_NUM-1],
    output [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit,
    output [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit,
    output [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit,
    output [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance [0:PORT_NUM-1],
    // queue state switch
    input sram_voq_enter_congest_state [0:PORT_NUM-1],
    input sram_voq_remove_congest_state [0:PORT_NUM-1],
    output [1:0] sram_voq_state [0:PORT_NUM-1],
    // start signal
    output reg running // need reset
);
    
    localparam SRAM = 2'b00;
    localparam CONGEST = 2'b01;
    localparam DRAM = 2'b10;

    localparam MAX_PORT_TX_CREDIT = (1 << PREFETCH_ADDR_WIDTH) / PORT_NUM;
    localparam MAX_SRAM_TO_DRAM_CREDIT = 1 << WBUFFER_ADDR_WIDTH;

    // (* keep = "true" *) reg rst_sram_to_dram_credit_n = 0;
    // (* keep = "true" *) reg rst_sram_read_to_tx_credit_n = 0;
    // (* keep = "true" *) reg rst_sram_read_to_dram_credit_n = 0;
    // (* keep = "true" *) reg rst_dram_read_to_tx_credit_n = 0;
    // (* keep = "true" *) reg rst_port_tx_credit_n [0:PORT_NUM-1] = '{default: 0};
    // (* keep = "true" *) reg rst_dram_voq_balance_n [0:PORT_NUM-1] = '{default: 0};
    // (* keep = "true" *) reg rst_sram_voq_state_n [0:PORT_NUM-1] = '{default: 0};
    // (* keep = "true" *) reg rst_int_n = 0;

    // always @(posedge clk) begin
    //     rst_sram_to_dram_credit_n <= #TCQ rst_n;
    // end

    // always @(posedge clk) begin
    //     rst_sram_read_to_tx_credit_n <= #TCQ rst_n;
    // end

    // always @(posedge clk) begin
    //     rst_sram_read_to_dram_credit_n <= #TCQ rst_n;
    // end

    // always @(posedge clk) begin
    //     rst_dram_read_to_tx_credit_n <= #TCQ rst_n;
    // end

    integer i;
    // always @(posedge clk) begin
    //     for (i = 0; i < PORT_NUM; i++) begin
    //         rst_port_tx_credit_n[i] <= #TCQ rst_n;
    //         rst_dram_voq_balance_n[i] <= #TCQ rst_n;
    //         rst_sram_voq_state_n[i] <= #TCQ rst_n;
    //     end
    // end

    // always @(posedge clk) begin
    //     rst_int_n <= #TCQ rst_n;
    // end

    // credit reg
    // need reset
    reg [PREFETCH_ADDR_WIDTH:0] port_tx_credit_reg [0:PORT_NUM-1];
    reg [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_reg;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_reg;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_reg;
    reg [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_reg;
    reg [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_reg [0:PORT_NUM-1];
    
    // queue state
    reg [1:0] sram_voq_state_reg [0:PORT_NUM-1];
    
    // output
    assign port_tx_credit = port_tx_credit_reg;
    assign sram_to_dram_credit = sram_to_dram_credit_reg;
    assign sram_read_to_tx_credit = sram_read_to_tx_credit_reg;
    assign sram_read_to_dram_credit = sram_read_to_dram_credit_reg;
    assign dram_read_to_tx_credit = dram_read_to_tx_credit_reg;
    assign dram_voq_balance = dram_voq_balance_reg;
    assign sram_voq_state = sram_voq_state_reg;

    always @(posedge clk) begin
        if (~rst_n) begin
            running <= #TCQ 0;
        end
        // if (~rst_int_n) begin
        //     running <= #TCQ 0;
        // end
        else begin
            running <= #TCQ 1;
        end
    end

    // queue state convert
    always @(posedge clk) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (~rst_n) begin
                sram_voq_state_reg[i] <= #TCQ SRAM;
            end
            // if (~rst_sram_voq_state_n[i]) begin
            //     sram_voq_state_reg[i] <= #TCQ SRAM;
            // end
            else begin
                case (sram_voq_state_reg[i]) 
                    SRAM: begin
                        if (sram_voq_enter_congest_state[i]) begin
                            sram_voq_state_reg[i] <= #TCQ CONGEST;
                        end
                    end
                    CONGEST: begin
                        if (sram_voq_remove_congest_state[i]) begin
                            if (dram_voq_balance_reg[i] != 0) begin
                                sram_voq_state_reg[i] <= #TCQ DRAM;
                            end
                        end
                    end
                    DRAM: begin
                        if (sram_voq_enter_congest_state[i]) begin
                            sram_voq_state_reg[i] <= #TCQ CONGEST;
                        end
                        else if (dram_voq_balance_reg[i] == 0) begin
                            sram_voq_state_reg[i] <= #TCQ SRAM;
                        end
                    end 
                endcase
            end
        end
    end

    // port tx credit manager
    always @(posedge clk) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (~rst_n) begin
                port_tx_credit_reg[i] <= #TCQ MAX_PORT_TX_CREDIT;
            end
            // if (~rst_port_tx_credit_n[i]) begin
            //     port_tx_credit_reg[i] <= #TCQ MAX_PORT_TX_CREDIT;
            // end
            else begin
                if (increase_port_tx_credit[i] && decrease_port_tx_credit[i]) begin
                    if (port_tx_credit_received[i] >= port_tx_credit_consumed[i]) begin
                        port_tx_credit_reg[i] <= #TCQ port_tx_credit_reg[i] + (port_tx_credit_received[i] - port_tx_credit_consumed[i]);
                    end
                    else begin
                        port_tx_credit_reg[i] <= #TCQ port_tx_credit_reg[i] - (port_tx_credit_consumed[i] - port_tx_credit_received[i]);
                    end
                end
                else if (increase_port_tx_credit[i]) begin
                    port_tx_credit_reg[i] <= #TCQ port_tx_credit_reg[i] + port_tx_credit_received[i];
                end
                else if (decrease_port_tx_credit[i]) begin
                    port_tx_credit_reg[i] <= #TCQ port_tx_credit_reg[i] - port_tx_credit_consumed[i];
                end
            end 
        end
    end

    // sram to dram credit manager
    always @(posedge clk) begin
        if (~rst_n) begin
            sram_to_dram_credit_reg <= #TCQ MAX_SRAM_TO_DRAM_CREDIT;
        end
        // if (~rst_sram_to_dram_credit_n) begin
        //     sram_to_dram_credit_reg <= #TCQ MAX_SRAM_TO_DRAM_CREDIT;
        // end
        else begin
            if (increase_sram_to_dram_credit && decrease_sram_to_dram_credit) begin
                if (sram_to_dram_credit_received >= sram_to_dram_credit_consumed) begin
                    sram_to_dram_credit_reg <= #TCQ sram_to_dram_credit_reg + (sram_to_dram_credit_received - sram_to_dram_credit_consumed);
                end
                else begin
                    sram_to_dram_credit_reg <= #TCQ sram_to_dram_credit_reg - (sram_to_dram_credit_consumed - sram_to_dram_credit_received);
                end
            end
            else if (increase_sram_to_dram_credit) begin
                sram_to_dram_credit_reg <= #TCQ sram_to_dram_credit_reg + sram_to_dram_credit_received;
            end
            else if (decrease_sram_to_dram_credit) begin
                sram_to_dram_credit_reg <= #TCQ sram_to_dram_credit_reg - sram_to_dram_credit_consumed;
            end
        end
    end

    // sram read to tx credit manager
    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_to_tx_credit_reg <= #TCQ SRAM_READ_REQ_FIFO_DEPTH;
        end
        // if (~rst_sram_read_to_dram_credit_n) begin
        //     sram_read_to_tx_credit_reg <= #TCQ SRAM_READ_REQ_FIFO_DEPTH;
        // end
        else begin
            if (increase_sram_read_to_tx_credit && decrease_sram_read_to_tx_credit) begin
                if (sram_read_to_tx_credit_received >= sram_read_to_tx_credit_consumed) begin
                    sram_read_to_tx_credit_reg <= #TCQ sram_read_to_tx_credit_reg + (sram_read_to_tx_credit_received - sram_read_to_tx_credit_consumed);
                end
                else begin
                    sram_read_to_tx_credit_reg <= #TCQ sram_read_to_tx_credit_reg - (sram_read_to_tx_credit_consumed - sram_read_to_tx_credit_received);
                end
            end
            else if (increase_sram_read_to_tx_credit) begin
                sram_read_to_tx_credit_reg <= #TCQ sram_read_to_tx_credit_reg + sram_read_to_tx_credit_received;
            end
            else if (decrease_sram_read_to_tx_credit) begin
                sram_read_to_tx_credit_reg <= #TCQ sram_read_to_tx_credit_reg - sram_read_to_tx_credit_consumed;
            end
        end
    end

    // sram read to dram credit manager
    always @(posedge clk) begin
        if (~rst_n) begin
            sram_read_to_dram_credit_reg <= #TCQ SRAM_READ_REQ_FIFO_DEPTH;
        end
        // if (~rst_sram_read_to_dram_credit_n) begin
        //     sram_read_to_dram_credit_reg <= #TCQ SRAM_READ_REQ_FIFO_DEPTH;
        // end
        else begin
            if (increase_sram_read_to_dram_credit && decrease_sram_read_to_dram_credit) begin
                if (sram_read_to_dram_credit_received >= sram_read_to_dram_credit_consumed) begin
                    sram_read_to_dram_credit_reg <= #TCQ sram_read_to_dram_credit_reg + (sram_read_to_dram_credit_received - sram_read_to_dram_credit_consumed);
                end
                else begin
                    sram_read_to_dram_credit_reg <= #TCQ sram_read_to_dram_credit_reg - (sram_read_to_dram_credit_consumed - sram_read_to_dram_credit_received);
                end
            end
            else if (increase_sram_read_to_dram_credit) begin
                sram_read_to_dram_credit_reg <= #TCQ sram_read_to_dram_credit_reg + sram_read_to_dram_credit_received;
            end
            else if (decrease_sram_read_to_dram_credit) begin
                sram_read_to_dram_credit_reg <= #TCQ sram_read_to_dram_credit_reg - sram_read_to_dram_credit_consumed;
            end
        end
    end

    // dram read to tx credit manager
    always @(posedge clk) begin
        if (~rst_n) begin
            dram_read_to_tx_credit_reg <= #TCQ DRAM_READ_REQ_FIFO_DEPTH;
        end
        // if (~rst_dram_read_to_tx_credit_n) begin
        //     dram_read_to_tx_credit_reg <= #TCQ DRAM_READ_REQ_FIFO_DEPTH;
        // end
        else begin
            if (increase_dram_read_to_tx_credit && decrease_dram_read_to_tx_credit) begin
                if (dram_read_to_tx_credit_received >= dram_read_to_tx_credit_consumed) begin
                    dram_read_to_tx_credit_reg <= #TCQ dram_read_to_tx_credit_reg + (dram_read_to_tx_credit_received - dram_read_to_tx_credit_consumed);
                end
                else begin
                    dram_read_to_tx_credit_reg <= #TCQ dram_read_to_tx_credit_reg - (dram_read_to_tx_credit_consumed - dram_read_to_tx_credit_received);
                end
            end
            else if (increase_dram_read_to_tx_credit) begin
                dram_read_to_tx_credit_reg <= #TCQ dram_read_to_tx_credit_reg + dram_read_to_tx_credit_received;
            end
            else if (decrease_dram_read_to_tx_credit) begin
                dram_read_to_tx_credit_reg <= #TCQ dram_read_to_tx_credit_reg - dram_read_to_tx_credit_consumed;
            end
        end
    end

    // dram voq balance manager
    always @(posedge clk) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (~rst_n) begin
                dram_voq_balance_reg[i] <= #TCQ 0;
            end
            // if (~rst_dram_voq_balance_n[i]) begin
            //     dram_voq_balance_reg[i] <= #TCQ 0;
            // end
            else begin
                if (increase_dram_voq_balance[i] && decrease_dram_voq_balance[i]) begin
                    if (dram_voq_balance_received[i] >= dram_voq_balance_consumed[i]) begin
                        dram_voq_balance_reg[i] <= #TCQ dram_voq_balance_reg[i] + (dram_voq_balance_received[i] - dram_voq_balance_consumed[i]);
                    end
                    else begin
                        dram_voq_balance_reg[i] <= #TCQ dram_voq_balance_reg[i] - (dram_voq_balance_consumed[i] - dram_voq_balance_received[i]);
                    end
                end
                else if (increase_dram_voq_balance[i]) begin
                    dram_voq_balance_reg[i] <= #TCQ dram_voq_balance_reg[i] + dram_voq_balance_received[i];
                end
                else if (decrease_dram_voq_balance[i]) begin
                    dram_voq_balance_reg[i] <= #TCQ dram_voq_balance_reg[i] - dram_voq_balance_consumed[i];
                end
            end
        end
    end

endmodule