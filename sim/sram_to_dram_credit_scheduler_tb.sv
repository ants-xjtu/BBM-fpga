`timescale 1ns / 1ps

module sram_to_dram_credit_scheduler_tb (

);

    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter PD_WIDTH = 40;
    parameter CELL_NUM_WIDTH = 5;
    parameter WBUFFER_ADDR_WIDTH = 6;
    parameter DRAM_BUCKET_ADDR_WIDTH = 4;
    parameter SRAM_VOQ_FIFO_DEPTH = 32;
    parameter PACKED_PD_NUM = 2;
    parameter PD_CELL_NUM = 3;
    parameter MAX_DRAM_VOQ_DEPTH = 3;

    // clock and reset
    reg clk;
    reg rst_n;
    // pd in
    reg [PD_WIDTH-1:0] pd_in [0:PORT_NUM-1];
    reg pd_valid_in [0:PORT_NUM-1];
    reg [$clog2(SRAM_VOQ_FIFO_DEPTH)-1:0] sram_voq_depth [0:PORT_NUM-1];
    wire pd_rd_in [0:PORT_NUM-1];
    // pd out
    wire [PD_WIDTH-1:0] sram_to_dram_pd;
    wire sram_to_dram_pd_valid;
    reg sram_to_dram_pd_rd;
    // credit
    reg increase_dram_voq_credit [0:PORT_NUM-1];
    // voq state
    reg voq_state [0:PORT_NUM-1];
    // start signal
    wire running;
    // debug
    wire [$clog2(MAX_DRAM_VOQ_DEPTH):0] d_dram_voq_balance [0:PORT_NUM-1];
    wire d_decrease_dram_voq_credit [0:PORT_NUM-1];

    localparam PD_ID_WIDTH = 16;

    // make pd
    reg [PORT_WIDTH-1:0] pd_port_in [0:PORT_NUM-1];
    reg [CELL_NUM_WIDTH-1:0] pd_cell_num_in [0:PORT_NUM-1];
    reg [PD_ID_WIDTH-1:0] pd_id_in [0:PORT_NUM-1];

    reg [4:0] pd_num_per_port [0:PORT_NUM-1];
    reg [4:0] pd_num_cnt [0:PORT_NUM-1];

    integer i;
    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            pd_in[i] = {pd_id_in[i], pd_port_in[i], pd_cell_num_in[i]};
        end
    end

    // pd out
    reg pd_valid_reg;
    reg [CELL_NUM_WIDTH-1:0] cell_cnt;

    localparam STABLE = 0;
    localparam CONGEST = 1;

    // control pd
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                pd_num_per_port[i] <= 6;
                pd_num_cnt[i] <= 0;

                pd_id_in[i] <= i * 100;
                pd_port_in[i] <= i;
                pd_cell_num_in[i] <= PD_CELL_NUM;
                pd_valid_in[i] <= 0;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (pd_num_cnt[i] == 0) begin
                    pd_valid_in[i] <= 1;
                end
                if (pd_valid_in[i] && pd_rd_in[i]) begin
                    if (pd_num_cnt[i] < pd_num_per_port[i]) begin
                        pd_num_cnt[i] <= pd_num_cnt[i] + 1;
                        pd_id_in[i] <= pd_id_in[i] + 1;
                    end 
                    else begin
                        pd_valid_in[i] <= 0;
                    end
                end
            end
        end
    end

    // port tx control
    always @(posedge clk) begin
        if (~rst_n) begin
            sram_to_dram_pd_rd <= 1;
            cell_cnt <= 0;
        end
        else begin
            if (pd_valid_reg) begin
                cell_cnt <= cell_cnt + 1;
                if (cell_cnt == PD_CELL_NUM - 1) begin
                    cell_cnt <= 0;
                    sram_to_dram_pd_rd <= 1;
                end
            end

            if (sram_to_dram_pd_rd) begin
                if (sram_to_dram_pd_valid) begin
                    pd_valid_reg <= 1;
                    cell_cnt <= cell_cnt + 1;
                    sram_to_dram_pd_rd <= 0;
                end
                else begin
                    pd_valid_reg <= 0;
                    cell_cnt <= 0;
                end
            end
        end
    end

    sram_to_dram_credit_scheduler #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_WIDTH(PD_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .WBUFFER_ADDR_WIDTH(WBUFFER_ADDR_WIDTH),
        .DRAM_BUCKET_ADDR_WIDTH(DRAM_BUCKET_ADDR_WIDTH),
        .SRAM_VOQ_FIFO_DEPTH(SRAM_VOQ_FIFO_DEPTH),
        .PACKED_PD_NUM(PACKED_PD_NUM),
        .MAX_DRAM_VOQ_DEPTH(MAX_DRAM_VOQ_DEPTH)
    ) UUT (
        // debug
        .d_dram_voq_balance(d_dram_voq_balance),
        .d_decrease_dram_voq_credit(d_decrease_dram_voq_credit),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .sram_voq_depth(sram_voq_depth),
        .pd_rd_in(pd_rd_in),
        // pd out
        .sram_to_dram_pd(sram_to_dram_pd),
        .sram_to_dram_pd_valid(sram_to_dram_pd_valid),
        .sram_to_dram_pd_rd(sram_to_dram_pd_rd),
        // credit
        .increase_dram_voq_credit(increase_dram_voq_credit),
        // queue state
        .voq_state(voq_state),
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
        $dumpfile("sram_to_dram_credit_scheduler_tb.vcd");
        $dumpvars(0, sram_to_dram_credit_scheduler_tb);
    end

    initial begin
        rst_n = 0;

        for (i = 0; i < PORT_NUM; i++) begin
            increase_dram_voq_credit[i] = 0;
            sram_voq_depth[i] = 0;
            voq_state[i] = STABLE;
        end

        #11;
        rst_n = 1;

        #10;
        fork
            // voq state
            begin
                #20;
                voq_state[1] = CONGEST;
                #400
                voq_state[1] = STABLE;
            end

            begin
                #100;
                voq_state[3] = CONGEST;
                #800;
                voq_state[3] = STABLE;
            end

            // pd num
            begin
                #20;
                sram_voq_depth[1] = 6;
                #10;
                sram_voq_depth[1] -= 1; // 5
                #10;
                sram_voq_depth[1] -= 1; // 4
                #30;
                sram_voq_depth[1] -= 1; // 3
                #30;
                sram_voq_depth[1] -= 1; // 2
                #320;
                sram_voq_depth[1] -= 1; // 1
                #10;
                sram_voq_depth[1] -= 1; // 0
            end

            begin
                #100;
                sram_voq_depth[3] = 5;
                #30;
                sram_voq_depth[3] -= 1; // 4
                #30;
                sram_voq_depth[3] -= 1; // 3
                #30;
                sram_voq_depth[3] -= 1; // 2
                #30;
                sram_voq_depth[3] -= 1; // 1
                #420;
                sram_voq_depth[3] += 1; // 2
                #10;
                sram_voq_depth[3] -= 1; // 1
                #10;
                sram_voq_depth[3] -= 1; // 0
            end

            begin
                #400;
                // port 1
                increase_dram_voq_credit[1] = 1;
                #10;
                increase_dram_voq_credit[1] = 0;
                // port 3
                #50;
                increase_dram_voq_credit[3] = 1;
                #10;
                increase_dram_voq_credit[3] = 0;
                // port 1
                #110;
                increase_dram_voq_credit[1] = 1;
                #10;
                increase_dram_voq_credit[1] = 0;
                // port 3
                #50;
                increase_dram_voq_credit[3] = 1;
                #10;
                increase_dram_voq_credit[3] = 0;
            end
        join
    end
    
endmodule