`timescale 1ns / 1ps

module port_tx_credit_scheduler_tb (

);

    parameter PORT_NUM = 4;
    parameter PORT_WIDTH = 4;
    parameter PD_WIDTH = 40;
    parameter PREFETCH_ADDR_WIDTH = 6;
    parameter CELL_NUM_WIDTH = 5;
    parameter VOQ_DEPTH_WIDTH = 20;
    parameter PACKED_CELL_NUM = 6;
    parameter PD_CELL_NUM = 3;

    // clock and reset
    reg clk;
    reg rst_n;
    // pd in
    reg [PD_WIDTH-1:0] sram_voq_pd_in [0:PORT_NUM-1];
    reg sram_voq_pd_valid_in [0:PORT_NUM-1];
    wire sram_voq_pd_rd_in [0:PORT_NUM-1];
    reg [PD_WIDTH-1:0] dram_voq_pd_in [0:PORT_NUM-1];
    reg dram_voq_pd_valid_in [0:PORT_NUM-1];
    wire dram_voq_pd_rd_in [0:PORT_NUM-1];
    // pd out
    wire [PD_WIDTH-1:0] port_tx_pd;
    wire port_tx_pd_valid;
    reg port_tx_pd_rd;
    // voq state
    reg voq_state [0:PORT_NUM-1];
    reg [VOQ_DEPTH_WIDTH-1:0] dram_voq_len [0:PORT_NUM-1];
    // credit
    reg increase_egress_buffer_credit [0:PORT_NUM-1];
    // start signal
    wire running;
    // debug
    wire [PREFETCH_ADDR_WIDTH:0] d_egress_buffer_balance [0:PORT_NUM-1];
    wire d_port_can_be_scheduled [0:PORT_NUM-1];
    wire [PORT_WIDTH-1:0] d_next_gnt;
    wire [PORT_WIDTH-1:0] d_last_gnt;
 
    localparam PD_ID_WIDTH = 16;

    // make pd
    reg [PORT_WIDTH-1:0] sram_pd_port_in [0:PORT_NUM-1];
    reg [CELL_NUM_WIDTH-1:0] sram_pd_cell_num_in [0:PORT_NUM-1];
    reg [PD_ID_WIDTH-1:0] sram_pd_id_in [0:PORT_NUM-1];
    reg sram_pd_location_in [0:PORT_NUM-1];

    reg [PORT_WIDTH-1:0] dram_pd_port_in [0:PORT_NUM-1];
    reg [CELL_NUM_WIDTH-1:0] dram_pd_cell_num_in [0:PORT_NUM-1];
    reg [PD_ID_WIDTH-1:0] dram_pd_id_in [0:PORT_NUM-1];
    reg dram_pd_location_in [0:PORT_NUM-1];

    reg [3:0] pd_num_per_port [0:PORT_NUM-1];
    reg [3:0] pd_num_cnt [0:PORT_NUM-1];

    // pd out
    wire pd_location;
    reg pd_location_reg;
    reg pd_valid_reg;
    reg [CELL_NUM_WIDTH-1:0] cell_cnt;
    assign pd_location = port_tx_pd[CELL_NUM_WIDTH + PORT_WIDTH + PD_ID_WIDTH];

    integer i;

    always @(*) begin
        for (i = 0; i < PORT_NUM; i++) begin
            sram_voq_pd_in[i] = {sram_pd_location_in[i], sram_pd_id_in[i], sram_pd_port_in[i], sram_pd_cell_num_in[i]};
            dram_voq_pd_in[i] = {dram_pd_location_in[i], dram_pd_id_in[i], dram_pd_port_in[i], dram_pd_cell_num_in[i]};
        end
    end

    localparam STABLE = 0;
    localparam CONGEST = 1;

    localparam SRAM = 0;
    localparam DRAM = 1;

    // control pd
    always @(posedge clk) begin
        if (~rst_n) begin
            for (i = 0; i < PORT_NUM; i++) begin
                pd_num_per_port[i] <= 7;
                pd_num_cnt[i] <= 0;

                sram_pd_id_in[i] <= i * 100;
                dram_pd_id_in[i] <= i * 100;
                
                sram_pd_port_in[i] <= i;
                dram_pd_port_in[i] <= i;

                sram_pd_cell_num_in[i] <= PD_CELL_NUM;
                dram_pd_cell_num_in[i] <= PACKED_CELL_NUM;

                sram_voq_pd_valid_in[i] <= 0;
                dram_voq_pd_valid_in[i] <= 0;

                sram_pd_location_in[i] <= SRAM;
                dram_pd_location_in[i] <= DRAM;
            end
        end
        else begin
            for (i = 0; i < PORT_NUM; i++) begin
                if (voq_state[i] == STABLE && dram_voq_len[i] == 0) begin
                    if (pd_num_cnt[i] == 0) begin
                        sram_voq_pd_valid_in[i] <= 1;
                    end
                end
                else begin
                    dram_voq_pd_valid_in[i] <= 1;
                end

                if (sram_voq_pd_valid_in[i] && sram_voq_pd_rd_in[i]) begin
                    if (pd_num_cnt[i] < pd_num_per_port[i]) begin
                        pd_num_cnt[i] <= pd_num_cnt[i] + 1;
                        sram_pd_id_in[i] <= sram_pd_id_in[i] + 1;
                    end 
                    else begin
                        sram_voq_pd_valid_in[i] <= 0;
                    end
                end
            
                if (dram_voq_pd_valid_in[i] && dram_voq_pd_rd_in[i]) begin
                    if (pd_num_cnt[i] < pd_num_per_port[i]) begin
                        pd_num_cnt[i] <= pd_num_cnt[i] + 1;
                        dram_pd_id_in[i] <= dram_pd_id_in[i] + 1;
                    end
                    else begin
                        dram_voq_pd_valid_in[i] <= 0;
                    end
                end
            end
        end
    end

    // port tx control
    always @(posedge clk) begin
        if (~rst_n) begin
            port_tx_pd_rd <= 1;
            cell_cnt <= 0;
        end
        else begin
            if (pd_valid_reg) begin
                cell_cnt <= cell_cnt + 1;
                if (pd_location == SRAM && cell_cnt == PD_CELL_NUM - 1) begin
                    cell_cnt <= 0;
                    port_tx_pd_rd <= 1;
                end
                else if (pd_location == DRAM && cell_cnt == PACKED_CELL_NUM - 1) begin
                    cell_cnt <= 0;
                    port_tx_pd_rd <= 1;
                end
            end

            if (port_tx_pd_rd) begin
                if (port_tx_pd_valid) begin
                    pd_valid_reg <= 1;
                    pd_location_reg <= pd_location;
                    cell_cnt <= cell_cnt + 1;
                    port_tx_pd_rd <= 0;
                end
                else begin
                    pd_valid_reg <= 0;
                    cell_cnt <= 0;
                end
            end
        end
    end

    port_tx_credit_scheduler #(
        .PORT_NUM(PORT_NUM),
        .PORT_WIDTH(PORT_WIDTH),
        .PD_WIDTH(PD_WIDTH),
        .PREFETCH_ADDR_WIDTH(PREFETCH_ADDR_WIDTH),
        .CELL_NUM_WIDTH(CELL_NUM_WIDTH),
        .VOQ_DEPTH_WIDTH(VOQ_DEPTH_WIDTH),
        .PD_CELL_NUM(PD_CELL_NUM),
        .PACKED_CELL_NUM(PACKED_CELL_NUM)
    ) UUT (
        // debug
        .d_egress_buffer_balance(d_egress_buffer_balance),
        .d_port_can_be_scheduled(d_port_can_be_scheduled),
        .d_next_gnt(d_next_gnt),
        .d_last_gnt(d_last_gnt),
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .sram_voq_pd_in(sram_voq_pd_in),
        .sram_voq_pd_valid_in(sram_voq_pd_valid_in),
        .sram_voq_pd_rd_in(sram_voq_pd_rd_in),
        .dram_voq_pd_in(dram_voq_pd_in),
        .dram_voq_pd_valid_in(dram_voq_pd_valid_in),
        .dram_voq_pd_rd_in(dram_voq_pd_rd_in),
        // pd out
        .port_tx_pd(port_tx_pd),
        .port_tx_pd_valid(port_tx_pd_valid),
        .port_tx_pd_rd(port_tx_pd_rd),
        // voq state
        .voq_state(voq_state),
        .dram_voq_len(dram_voq_len),
        // credit
        .increase_egress_buffer_credit(increase_egress_buffer_credit),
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
        $dumpfile("port_tx_credit_scheduler_tb.vcd");
        $dumpvars(0, port_tx_credit_scheduler_tb);
    end

    initial begin
        rst_n = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            voq_state[i] = STABLE;
            dram_voq_len[i] = 0;

            increase_egress_buffer_credit[i] = 0;
        end
        port_tx_pd_rd = 1;

        #11;
        rst_n = 1;
        
        #10;
        fork
            // voq state
            begin
                #50;
                voq_state[1] = CONGEST;
                #400;
                voq_state[1] = STABLE;
            end

            // dram voq len
            begin
                #100;
                dram_voq_len[1] = 18;
                #400;
                dram_voq_len[1] = 0;
            end

            // credit
            begin
                #200;
                repeat (20) begin
                    increase_egress_buffer_credit[0] = 1;
                    #10;
                    increase_egress_buffer_credit[0] = 0;
                    increase_egress_buffer_credit[1] = 1;
                    #10;
                    increase_egress_buffer_credit[1] = 0;
                    increase_egress_buffer_credit[2] = 1;
                    #10;
                    increase_egress_buffer_credit[2] = 0;
                    increase_egress_buffer_credit[3] = 1;
                    #10;
                    increase_egress_buffer_credit[3] = 0;
                    increase_egress_buffer_credit[0] = 1;
                end
            end
        join
    end

endmodule