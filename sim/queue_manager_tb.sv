`timescale 1ns / 1ps

module queue_manager_tb (

);
    
    parameter PD_WIDTH = 40;
    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter CELL_NUM_WIDTH = 5;
    parameter SRAM_ADDR_WIDTH = 12;
    parameter DRAM_BUCKET_ADDR_WIDTH = 16;
    parameter WBUFFER_ADDR_WIDTH = 4;
    parameter PREFETCH_ADDR_WIDTH = 6;
    parameter SRAM_READ_REQ_FIFO_DEPTH = 16;
    parameter DRAM_READ_REQ_FIFO_DEPTH = 16;
    parameter DRAM_VOQ_FIFO_DEPTH = 65536;
    parameter SRAM_VOQ_FIFO_DEPTH = 2048;
    parameter PACKED_CELL_NUM = 6;

    // clock and reset
    reg clk;
    reg rst_n;
    // sram enqueue
    reg sram_enqueue;
    reg [PORT_WIDTH-1:0] sram_enqueue_port;
    reg [CELL_NUM_WIDTH-1:0] sram_enqueue_cell_num;
    reg [SRAM_ADDR_WIDTH-1:0] sram_enqueue_start_buffer;
    // dram enqueue
    reg dram_enqueue;
    reg [PORT_WIDTH-1:0] dram_enqueue_port;
    reg [CELL_NUM_WIDTH-1:0] dram_enqueue_cell_num;
    reg [DRAM_BUCKET_ADDR_WIDTH-1:0] dram_enqueue_bucket;
    reg [WBUFFER_ADDR_WIDTH-1:0] dram_enqueue_wbuffer;
    // sram to dram dequeue
    wire sram_to_dram_dequeue;
    wire [PD_WIDTH-1:0] pd_to_dram;
    reg pd_to_dram_rd;
    // port tx dequeue
    wire port_tx_dequeue;
    wire [PD_WIDTH-1:0] pd_to_tx;
    reg pd_to_tx_rd;
    // credit receive
    reg increase_port_tx_credit [0:PORT_NUM-1];
    reg [PREFETCH_ADDR_WIDTH:0] port_tx_credit_received [0:PORT_NUM-1];
    reg increase_sram_to_dram_credit;
    reg [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit_received;
    reg increase_sram_read_to_tx_credit;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit_received;
    reg increase_sram_read_to_dram_credit;
    reg [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit_received;
    reg increase_dram_read_to_tx_credit;
    reg [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit_received;
    reg [DRAM_BUCKET_ADDR_WIDTH:0] free_dram_buckets;
    wire alloc_dram_bucket;
    // credit reg
    wire [PREFETCH_ADDR_WIDTH:0] port_tx_credit [0:PORT_NUM-1];
    wire [WBUFFER_ADDR_WIDTH:0] sram_to_dram_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_tx_credit;
    wire [$clog2(SRAM_READ_REQ_FIFO_DEPTH):0] sram_read_to_dram_credit;
    wire [$clog2(DRAM_READ_REQ_FIFO_DEPTH):0] dram_read_to_tx_credit;
    wire [$clog2(DRAM_VOQ_FIFO_DEPTH):0] dram_voq_balance [0:PORT_NUM-1];
    // queue state switch
    reg sram_voq_enter_congest_state [0:PORT_NUM-1];
    reg sram_voq_remove_congest_state [0:PORT_NUM-1];
    wire [1:0] sram_voq_state [0:PORT_NUM-1];
    // start signal
    wire running;

    wire [PORT_WIDTH-1:0] pd_to_tx_port_out;
    assign pd_to_tx_port_out = pd_to_tx[CELL_NUM_WIDTH+PORT_WIDTH-1:CELL_NUM_WIDTH];

    wire pd_to_tx_location;
    assign pd_to_tx_location = pd_to_tx[CELL_NUM_WIDTH+PORT_WIDTH];

    wire [PORT_WIDTH-1:0] pd_to_dram_port_out;
    assign pd_to_dram_port_out = pd_to_dram[CELL_NUM_WIDTH+PORT_WIDTH-1:CELL_NUM_WIDTH];

    queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .SRAM_ADDR_WIDTH(SRAM_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .SRAM_READ_REQ_FIFO_DEPTH(SRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_READ_REQ_FIFO_DEPTH(DRAM_READ_REQ_FIFO_DEPTH),
        .DRAM_VOQ_FIFO_DEPTH(DRAM_VOQ_FIFO_DEPTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // sram enqueue
        .sram_enqueue(sram_enqueue),
        .sram_enqueue_port(sram_enqueue_port),
        .sram_enqueue_cell_num(sram_enqueue_cell_num),
        .sram_enqueue_start_buffer(sram_enqueue_start_buffer),
        // dram enqueue
        .dram_enqueue(dram_enqueue),
        .dram_enqueue_port(dram_enqueue_port),
        .dram_enqueue_cell_num(dram_enqueue_cell_num),
        .dram_enqueue_bucket(dram_enqueue_bucket),
        .dram_enqueue_wbuffer(dram_enqueue_wbuffer),
        // sram to dram dequeue
        .sram_to_dram_dequeue(sram_to_dram_dequeue),
        .pd_to_dram(pd_to_dram),
        .pd_to_dram_rd(pd_to_dram_rd),
        // port tx dequeue
        .port_tx_dequeue(port_tx_dequeue),
        .pd_to_tx(pd_to_tx),
        .pd_to_tx_rd(pd_to_tx_rd),
        // credit receive
        .increase_port_tx_credit(increase_port_tx_credit),
        .port_tx_credit_received(port_tx_credit_received),
        .increase_sram_to_dram_credit(increase_sram_to_dram_credit),
        .sram_to_dram_credit_received(sram_to_dram_credit_received),
        .increase_sram_read_to_tx_credit(increase_sram_read_to_tx_credit),
        .sram_read_to_tx_credit_received(sram_read_to_tx_credit_received),
        .increase_sram_read_to_dram_credit(increase_sram_read_to_dram_credit),
        .sram_read_to_dram_credit_received(sram_read_to_dram_credit_received),
        .increase_dram_read_to_tx_credit(increase_dram_read_to_tx_credit),
        .dram_read_to_tx_credit(dram_read_to_tx_credit),
        .free_dram_buckets(free_dram_buckets),
        .alloc_dram_bucket(alloc_dram_bucket),
        // credit reg
        .port_tx_credit(port_tx_credit),
        .sram_to_dram_credit(sram_to_dram_credit),
        .sram_read_to_tx_credit(sram_read_to_tx_credit),
        .sram_read_to_dram_credit(sram_read_to_dram_credit),
        .dram_voq_balance(dram_voq_balance),
        // queue state switch
        .sram_voq_enter_congest_state(sram_voq_enter_congest_state),
        .sram_voq_remove_congest_state(sram_voq_remove_congest_state),
        .sram_voq_state(sram_voq_state),
        // start signal
        .running(running)
    );

    always begin
        clk = 1;
        #5;
        clk = 0;
        #5;
    end

    initial begin
        $dumpfile("queue_manager_tb.vcd");
        $dumpvars(0, queue_manager_tb);
    end

    integer i;
    initial begin
        rst_n = 0;
        sram_enqueue = 0;
        dram_enqueue = 0;
        pd_to_dram_rd = 1;
        pd_to_tx_rd = 1;
        for (i = 0; i < PORT_NUM; i++) begin
            increase_port_tx_credit[i] = 0;
            sram_voq_enter_congest_state[i] = 0;
            sram_voq_remove_congest_state[i] = 1;
        end
        increase_sram_to_dram_credit = 0;
        increase_sram_read_to_tx_credit = 0;
        increase_sram_read_to_dram_credit = 0;
        increase_dram_read_to_tx_credit = 0;
        free_dram_buckets = 100;
       
        #11;
        rst_n = 1;

        #30;
        fork
            // sram enqueue
            begin
                sram_enqueue_cell_num = 3;
                sram_enqueue_port = 0;
                sram_enqueue_start_buffer = 0;
                sram_enqueue = 1;
                #10;
                sram_enqueue = 0;
                #20;
                sram_enqueue_cell_num = 3;
                sram_enqueue_port = 1;
                sram_enqueue_start_buffer = 3;
                sram_enqueue = 1;
                #10;
                sram_enqueue = 0;
                #20;
                sram_enqueue_cell_num = 3;
                sram_enqueue_port = 2;
                sram_enqueue_start_buffer = 6;
                sram_enqueue = 1;
                #10;
                sram_enqueue = 0;
                #20;
                sram_enqueue_cell_num = 3;
                sram_enqueue_port = 3;
                sram_enqueue_start_buffer = 9;
                sram_enqueue = 1;
                #10;
                sram_enqueue = 0;
                #20;
                repeat (10) begin
                    sram_enqueue = 1;
                    sram_enqueue_port = 1;
                    sram_enqueue_start_buffer += 3;
                    #10;
                    sram_enqueue = 0;
                    #20;
                    sram_enqueue = 1;
                    sram_enqueue_port = 1;
                    sram_enqueue_start_buffer += 3;
                    #10;
                    sram_enqueue = 0;
                    #20;
                    sram_enqueue = 1;
                    sram_enqueue_port = 1;
                    sram_enqueue_start_buffer += 3;
                    #10;
                    sram_enqueue = 0;
                    #20;
                    sram_enqueue = 1;
                    sram_enqueue_port = 0;
                    sram_enqueue_start_buffer += 3;
                    #10;
                    sram_enqueue = 0;
                    #20;
                end
            end

            // queue state
            begin
                #360;
                sram_voq_enter_congest_state[1] = 1;
                sram_voq_remove_congest_state[1] = 0;
                #120;
                sram_voq_enter_congest_state[1] = 0;
                #120;
                sram_voq_remove_congest_state[1] = 1;
            end

            // dram enqueue
            begin
                #500;
                dram_enqueue = 1;
                dram_enqueue_port = 1;
                dram_enqueue_cell_num = PACKED_CELL_NUM;
                dram_enqueue_bucket = 0;
                dram_enqueue_wbuffer = 0;
                #10;
                dram_enqueue = 0;
                #50;
                dram_enqueue = 1;
                dram_enqueue_port = 1;
                dram_enqueue_cell_num = PACKED_CELL_NUM;
                dram_enqueue_bucket = 1;
                dram_enqueue_wbuffer = 6;
                #10;
                dram_enqueue = 0;
                #50;
                dram_enqueue = 1;
                dram_enqueue_port = 1;
                dram_enqueue_cell_num = PACKED_CELL_NUM;
                dram_enqueue_bucket = 2;
                dram_enqueue_wbuffer = 12;
                #10;
                dram_enqueue = 0;
                #50;
                dram_enqueue = 1;
                dram_enqueue_port = 1;
                dram_enqueue_cell_num = PACKED_CELL_NUM;
                dram_enqueue_bucket = 3;
                dram_enqueue_wbuffer = 18;
                #10;
                dram_enqueue = 0;
            end

            // port tx dequeue
            begin
                #50;
                repeat (5) begin
                    pd_to_tx_rd = 0;
                    #20;
                    pd_to_tx_rd = 1;
                    #10;
                end

                #30;
                repeat (4) begin
                    pd_to_tx_rd = 0;
                    #20;
                    pd_to_tx_rd = 1;
                    #10;
                end

                #30;
                repeat (10) begin
                    pd_to_tx_rd = 0;
                    #20;
                    pd_to_tx_rd = 1;
                    #100;
                end
            end

            // sram to dram dequeue
            begin
                #380;
                repeat (4) begin
                    pd_to_dram_rd = 0;
                    #20;
                    pd_to_dram_rd = 1;
                    #10;
                end

                #50;
                repeat (2) begin
                    pd_to_dram_rd = 0;
                    #20;
                    pd_to_dram_rd = 1;
                    #10;
                end
            end

            // credit
            begin
                #200;
                repeat(30) begin
                    increase_sram_read_to_tx_credit = 1;
                    sram_read_to_tx_credit_received = 1;
                    #10;
                end
                increase_sram_read_to_tx_credit = 0;
            end

            begin
                #480;
                repeat(20) begin
                    increase_port_tx_credit[1] = 1;
                    port_tx_credit_received[1] = 1;
                    #10;
                    increase_port_tx_credit[1] = 0;
                    #30;                
                end
            end

            begin
                #480;
                repeat (5) begin
                    increase_sram_read_to_dram_credit = 1;
                    sram_read_to_dram_credit_received = 1;
                    #10;
                end
                increase_sram_read_to_dram_credit = 0;
            end

            begin
                #520;
                repeat (5) begin
                    increase_sram_to_dram_credit = 1;
                    sram_to_dram_credit_received = 1;
                    #10;
                end
                increase_sram_to_dram_credit = 0;
            end
            
        join
    end

endmodule