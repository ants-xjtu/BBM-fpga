`timescale 1ns / 1ps

module queue_manager #(
    parameter PD_WIDTH = 40,
    parameter PORT_NUM = 16,
    parameter PORT_WIDTH = 4,
    parameter CELL_NUM_WIDTH = 5,
    parameter SRAM_ADDR_WIDTH = 12,
    parameter DRAM_BUCKET_ADDR_WIDTH = 16,
    parameter WBUFFER_ADDR_WIDTH = 8,
    parameter PREFETCH_ADDR_WIDTH = 10,
    parameter SRAM_READ_REQ_FIFO_DEPTH = 32,
    parameter DRAM_READ_REQ_FIFO_DEPTH = 256,
    parameter DRAM_VOQ_FIFO_DEPTH = 65536,
    parameter SRAM_VOQ_FIFO_DEPTH = 2048,
    parameter PACKED_CELL_NUM = 30,
    parameter TCQ = 1
) (
    // clock and reset
    input clk,
    input rst_n,
    // sram enqueue
    input sram_enqueue,
    input [PORT_WIDTH-1:0] sram_enqueue_port,
    input [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num,
    input [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer,
    // dram enqueue
    input dram_enqueue,
    input [PORT_WIDTH-1:0] dram_enqueue_port,
    input [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num,
    input [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket,
    input [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer,
    // sram to dram dequeue
    output sram_to_dram_dequeue,
    output [PD_WIDTH-1:0] pd_to_dram,
    input pd_to_dram_rd,
    // port tx dequeue
    output port_tx_dequeue,
    output [PD_WIDTH-1:0] pd_to_tx,
    input pd_to_tx_rd,
    // credit receive
    input increase_port_tx_credit [0:PORT_NUM-1],
    input [PREFETCH_ADDR_WIDTH:0] port_tx_credit_received [0:PORT_NUM-1],
    input increase_sram_to_dram_credit,
    input [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_received,
    input increase_sram_read_to_tx_credit,
    input [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_received,
    input increase_sram_read_to_dram_credit,
    input [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_received,
    input increase_dram_read_to_tx_credit,
    input [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_received,
    input [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets,
    output alloc_dram_bucket,
    // credit reg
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
    output running
);

    // reset tree
    (* keep = "true" *) reg rst_sram_queue_manager_n = 0;
    (* keep = "true" *) reg rst_dram_queue_manager_n = 0;

    (* keep = "true" *) reg rst_sram_to_dram_credit_r1_n = 0;
    (* keep = "true" *) reg rst_sram_to_dram_credit_r2_n = 0;

    (* keep = "true" *) reg rst_sram_read_to_tx_credit_r1_n = 0;
    (* keep = "true" *) reg rst_sram_read_to_tx_credit_r2_n = 0;

    (* keep = "true" *) reg rst_sram_read_to_dram_credit_r1_n = 0;
    (* keep = "true" *) reg rst_sram_read_to_dram_credit_r2_n = 0;

    (* keep = "true" *) reg rst_dram_read_to_tx_credit_r1_n = 0;
    (* keep = "true" *) reg rst_dram_read_to_tx_credit_r2_n = 0;

    (* keep = "true" *) reg rst_port_tx_credit_r1_n [0:PORT_NUM-1] = '{default: 0};
    (* keep = "true" *) reg rst_port_tx_credit_r2_n [0:PORT_NUM-1] = '{default: 0};

    (* keep = "true" *) reg rst_dram_voq_balance_r1_n [0:PORT_NUM-1] = '{default: 0};
    (* keep = "true" *) reg rst_dram_voq_balance_r2_n [0:PORT_NUM-1] = '{default: 0};

    (* keep = "true" *) reg rst_sram_voq_state_r1_n [0:PORT_NUM-1] = '{default: 0};
    (* keep = "true" *) reg rst_sram_voq_state_r2_n [0:PORT_NUM-1] = '{default: 0};

    (* keep = "true" *) reg rst_sram_to_dram_scheduler_r1_n = 0;
    (* keep = "true" *) reg rst_sram_to_dram_scheduler_r2_n = 0;

    (* keep = "true" *) reg rst_port_tx_scheduler_r1_n = 0;
    (* keep = "true" *) reg rst_port_tx_scheduler_r2_n = 0;

    (* keep = "true" *) reg rst_int_r1_n = 0;
    (* keep = "true" *) reg rst_int_r2_n = 0;

    always @(posedge clk) begin
        rst_sram_queue_manager_n <= #TCQ rst_n;
        rst_dram_queue_manager_n <= #TCQ rst_n;
    end

    always @(posedge clk) begin
        rst_sram_to_dram_credit_r1_n <= #TCQ rst_n;
        rst_sram_to_dram_credit_r2_n <= #TCQ rst_sram_to_dram_credit_r1_n;
    end

    always @(posedge clk) begin
        rst_sram_read_to_tx_credit_r1_n <= #TCQ rst_n;
        rst_sram_read_to_tx_credit_r2_n <= #TCQ rst_sram_read_to_tx_credit_r1_n;
    end

    always @(posedge clk) begin
        rst_sram_read_to_dram_credit_r1_n <= #TCQ rst_n;
        rst_sram_read_to_dram_credit_r2_n <= #TCQ rst_sram_read_to_dram_credit_r1_n;
    end

    always @(posedge clk) begin
        rst_dram_read_to_tx_credit_r1_n <= #TCQ rst_n;
        rst_dram_read_to_tx_credit_r2_n <= #TCQ rst_dram_read_to_tx_credit_r1_n;
    end

    integer i;
    always @(posedge clk) begin
        for (i = 0; i < PORT_NUM; i++) begin
            rst_port_tx_credit_r1_n[i] <= #TCQ rst_n;
            rst_port_tx_credit_r2_n[i] <= #TCQ rst_port_tx_credit_r1_n[i];

            rst_dram_voq_balance_r1_n[i] <= #TCQ rst_n;
            rst_dram_voq_balance_r2_n[i] <= #TCQ rst_dram_voq_balance_r1_n[i];
        
            rst_sram_voq_state_r1_n[i] <= #TCQ rst_n;
            rst_sram_voq_state_r2_n[i] <= #TCQ rst_sram_voq_state_r1_n[i];
        end
    end

    always @(posedge clk) begin
        rst_sram_to_dram_scheduler_r1_n <= #TCQ rst_n;
        rst_sram_to_dram_scheduler_r2_n <= #TCQ rst_sram_to_dram_scheduler_r1_n;
    end

    always @(posedge clk) begin
        rst_port_tx_scheduler_r1_n <= #TCQ rst_n;
        rst_port_tx_scheduler_r2_n <= #TCQ rst_port_tx_scheduler_r1_n;
    end

    always @(posedge clk) begin
        rst_int_r1_n <= #TCQ rst_n;
        rst_int_r2_n <= #TCQ rst_int_r1_n;
    end

    localparam SRAM = 2'b00;
    localparam CONGEST = 2'b01;
    localparam DRAM = 2'b10;

    localparam MAX_PORT_TX_CREDIT = (1 << PREFETCH_ADDR_WIDTH) / PORT_NUM;
    localparam MAX_SRAM_TO_DRAM_CREDIT = 1 << WBUFFER_ADDR_WIDTH;

    // credit reg
    reg [PREFETCH_ADDR_WIDTH:0] port_tx_credit_reg [0:PORT_NUM-1] = '{default: MAX_PORT_TX_CREDIT};
    reg [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_reg = MAX_SRAM_TO_DRAM_CREDIT;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_reg = SRAM_READ_REQ_FIFO_DEPTH;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_reg = SRAM_READ_REQ_FIFO_DEPTH;
    reg [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_reg = DRAM_READ_REQ_FIFO_DEPTH;
    reg [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_reg [0:PORT_NUM-1] = '{default: 0};

    assign port_tx_credit = port_tx_credit_reg;
    assign sram_to_dram_credit = sram_to_dram_credit_reg;
    assign sram_read_to_tx_credit = sram_read_to_tx_credit_reg;
    assign sram_read_to_dram_credit = sram_read_to_dram_credit_reg;
    assign dram_read_to_tx_credit = dram_read_to_tx_credit_reg;
    assign dram_voq_balance = dram_voq_balance_reg;

    // queue state
    reg [1:0] sram_voq_state_reg [0:PORT_NUM-1] = '{default: 0};

    assign sram_voq_state = sram_voq_state_reg;

    // credit consume
    wire decrease_port_tx_credit [0:PORT_NUM-1];
    wire [PREFETCH_ADDR_WIDTH:0] port_tx_credit_consumed [0:PORT_NUM-1];
    wire decrease_sram_to_dram_credit;
    wire [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_consumed;
    wire decrease_sram_read_to_tx_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_consumed;
    wire decrease_sram_read_to_dram_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_consumed;
    wire decrease_dram_read_to_tx_credit;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_consumed;

    // dram voq
    wire increase_dram_voq_balance [0:PORT_NUM-1];
    wire [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_received [0:PORT_NUM-1];
    wire decrease_dram_voq_balance [0:PORT_NUM-1];
    wire [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance_consumed [0:PORT_NUM-1];

    // start signal
    reg internal_running = 0;
    wire sram_queue_manager_running;
    wire dram_queue_manager_running;
    wire sram_to_dram_scheduler_running;
    wire port_tx_scheduler_running;

    assign running = internal_running &
        sram_queue_manager_running &
        dram_queue_manager_running &
        sram_to_dram_scheduler_running &
        port_tx_scheduler_running;

    always @(posedge clk) begin
        if (~rst_int_r2_n) begin
            internal_running <= #TCQ 0;
        end
        else begin
            internal_running <= #TCQ 1;
        end
    end

    // queue state convert
    always @(posedge clk) begin
        for (i = 0; i < PORT_NUM; i++) begin
            if (~rst_sram_voq_state_r2_n[i]) begin
                sram_voq_state_reg[i] <= #TCQ SRAM;
            end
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
            if (~rst_port_tx_credit_r2_n[i]) begin
                port_tx_credit_reg[i] <= #TCQ MAX_PORT_TX_CREDIT;
            end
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
        if (~rst_sram_to_dram_credit_r2_n) begin
            sram_to_dram_credit_reg <= #TCQ 0;
        end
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
        if (~rst_sram_read_to_dram_credit_r2_n) begin
            sram_read_to_tx_credit_reg <= #TCQ 0;
        end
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
        if (~rst_sram_read_to_dram_credit_r2_n) begin
            sram_read_to_dram_credit_reg <= #TCQ 0;
        end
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
        if (~rst_dram_read_to_tx_credit_r2_n) begin
            dram_read_to_tx_credit_reg <= #TCQ 0;
        end
        else begin
            if (increase_dram_read_to_tx_credit && decrease_dram_read_to_tx_credit) begin
                if (dram_read_to_tx_credit_received >= dram_read_to_tx_credit_consumed) begin
                    dram_read_to_tx_credit_reg <= #TCQ dram_read_to_tx_credit_reg + (dram_read_to_tx_credit_received - dram_read_to_tx_credit_consumed);
                end
                else begin
                    sram_read_to_tx_credit_reg <= #TCQ dram_read_to_tx_credit_reg - (dram_read_to_tx_credit_consumed - dram_read_to_tx_credit_received);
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
            if (~rst_dram_voq_balance_r2_n[i]) begin
                dram_voq_balance_reg[i] <= #TCQ 0;
            end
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

    // sram voq pd out
    wire [PD_WIDTH-1:0] sram_voq_pd [0:PORT_NUM-1];
    wire sram_voq_pd_valid [0:PORT_NUM-1];
    wire sram_voq_pd_to_dram_rd [0:PORT_NUM-1];
    wire sram_voq_pd_to_tx_rd [0:PORT_NUM-1];
    reg sram_voq_pd_rd [0:PORT_NUM-1];

    // dram voq pd out
    wire [PD_WIDTH-1:0] dram_voq_pd [0:PORT_NUM-1];
    wire dram_voq_pd_valid [0:PORT_NUM-1];
    wire dram_voq_pd_rd [0:PORT_NUM-1];

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            sram_voq_pd_rd[i] = sram_voq_pd_to_dram_rd[i] & sram_voq_pd_to_tx_rd[i];
        end
    end

    sram_queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .TCQ(TCQ)
    ) sram_queue_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_sram_queue_manager_n),
        // sram enqueue
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // sram dequeue
        .sram_voq_pd_valid_out(sram_voq_pd_valid),
        .sram_voq_pd_out(sram_voq_pd),
        .sram_voq_pd_rd_out(sram_voq_pd_rd),
        // start signal
        .running(sram_queue_manager_running)
    );

    dram_queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .TCQ(TCQ)
    ) dram_queue_manager_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_dram_queue_manager_n),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // dram dequeue
        .dram_voq_pd_valid_out(dram_voq_pd_valid),
        .dram_voq_pd_out(dram_voq_pd),
        .dram_voq_pd_rd_out(dram_voq_pd_rd),
        // start signal
        .running(dram_queue_manager_running)
    );

    sram_to_dram_credit_scheduler #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) sram_to_dram_credit_scheduler_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_sram_to_dram_scheduler_r2_n),
        // pd in
        .pd_in(sram_voq_pd),
        .pd_valid_in(sram_voq_pd_valid),
        .pd_rd_in(sram_voq_pd_to_dram_rd),
        // pd out
        .sram_to_dram_pd(pd_to_dram),
        .sram_to_dram_pd_valid(sram_to_dram_dequeue),
        .sram_to_dram_pd_rd(pd_to_dram_rd),
        // credit
        .sram_to_dram_credit(sram_to_dram_credit_reg),
        .sram_read_to_dram_credit(sram_read_to_dram_credit_reg),
        .decrease_sram_to_dram_credit(decrease_sram_to_dram_credit),
        .sram_to_dram_credit_consumed(sram_to_dram_credit_consumed),
        .decrease_sram_read_to_dram_credit(decrease_sram_read_to_dram_credit),
        .increase_dram_voq_balance(increase_dram_voq_balance),
        .dram_voq_balance_received(dram_voq_balance_received),
        .sram_read_to_dram_credit_consumed(sram_read_to_dram_credit_consumed),
        .free_dram_buckets(free_dram_buckets),
        .alloc_dram_bucket(alloc_dram_bucket),
        // queue state
        .sram_voq_state(sram_voq_state_reg),
        // start signal
        .running(sram_to_dram_scheduler_running)
    );

    port_tx_credit_scheduler #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM),
        .TCQ(TCQ)
    ) port_tx_credit_scheduler_i (
        // clock and reset
        .clk(clk),
        .rst_n(rst_port_tx_scheduler_r2_n),
        // pd in
        .sram_voq_pd_in(sram_voq_pd),
        .sram_voq_pd_valid_in(sram_voq_pd_valid),
        .sram_voq_pd_rd_in(sram_voq_pd_to_tx_rd),
        .dram_voq_pd_in(dram_voq_pd),
        .dram_voq_pd_valid_in(dram_voq_pd_valid),
        .dram_voq_pd_rd_in(dram_voq_pd_rd),
        // pd out
        .port_tx_pd(pd_to_tx),
        .port_tx_pd_valid(port_tx_dequeue),
        .port_tx_pd_rd(pd_to_tx_rd),
        // credit
        .port_tx_credit(port_tx_credit_reg),
        .sram_read_to_tx_credit(sram_read_to_tx_credit_reg),
        .dram_read_to_tx_credit(dram_read_to_tx_credit_reg),
        .decrease_port_tx_credit(decrease_port_tx_credit),
        .port_tx_credit_consumed(port_tx_credit_consumed),
        .decrease_sram_read_to_tx_credit(decrease_sram_read_to_tx_credit),
        .sram_read_to_tx_credit_consumed(sram_read_to_tx_credit_consumed),
        .decrease_dram_read_to_tx_credit(decrease_dram_read_to_tx_credit),
        .dram_read_to_tx_credit_consumed(dram_read_to_tx_credit_consumed),
        .decrease_dram_voq_balance(decrease_dram_voq_balance),
        .dram_voq_balance_consumed(dram_voq_balance_consumed),
        // queue state
        .sram_voq_state(sram_voq_state_reg),
        // start signal
        .running(port_tx_scheduler_running)
    );

endmodule