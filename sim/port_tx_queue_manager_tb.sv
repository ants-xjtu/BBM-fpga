`timescale 1ns / 1ps

module port_tx_queue_manager_tb (

);
    
    parameter PD_WIDTH = 40;
    parameter PORT_WIDTH = 4;
    parameter PORT_NUM = 4;
    parameter PORT_TX_FIFO_DEPTH = 8;

    // clock and reset
    reg clk;
    reg rst_n;
    // pd in
    reg [PD_WIDTH-1:0] pd_in;
    reg pd_valid_in; 
    reg [PORT_WIDTH-1:0] pd_port_in;
    // pd out
    wire [PD_WIDTH-1:0] pd_out [0:PORT_NUM-1];
    wire pd_valid_out [0:PORT_NUM-1];
    reg pd_rd_out [0:PORT_NUM-1];
    // start signal
    wire running;

    port_tx_queue_manager #(
        .PD_WIDTH(PD_WIDTH),
        .PORT_WIDTH(PORT_WIDTH),
        .PORT_NUM(PORT_NUM),
        .PORT_TX_FIFO_DEPTH(PORT_TX_FIFO_DEPTH)
    ) UUT (
        // clock and reset
        .clk(clk),
        .rst_n(rst_n),
        // pd in
        .pd_in(pd_in),
        .pd_valid_in(pd_valid_in),
        .pd_port_in(pd_port_in),
        // pd out
        .pd_out(pd_out),
        .pd_valid_out(pd_valid_out),
        .pd_rd_out(pd_rd_out),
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
        $dumpfile("port_tx_queue_manager_tb.vcd");
        $dumpvars(0, port_tx_queue_manager_tb);
    end

    integer i;
    initial begin
        rst_n = 0;
        pd_valid_in = 0;
        for (i = 0; i < PORT_NUM; i++) begin
            pd_rd_out[i] = 1;
        end

        #11;
        rst_n = 1;

        #20
        fork
            begin
                pd_in = 100;
                pd_port_in = 0;
                pd_valid_in = 1;
                repeat (PORT_NUM - 1) begin
                    #10
                    pd_in += 100;
                    pd_port_in += 1;
                    pd_valid_in = 1;
                end
                #10;
                pd_valid_in = 0;

                #30;
                repeat (4) begin
                    pd_in += 100;
                    pd_port_in = 0;
                    pd_valid_in = 1;
                    #10;
                end
                pd_valid_in = 0;
            end

            begin
                #50
                pd_rd_out[0] = 0;

                #10
                pd_rd_out[1] = 0;

                #10
                pd_rd_out[2] = 0;

                #10
                pd_rd_out[3] = 0;

                #40
                repeat (4) begin
                    pd_rd_out[0] = 1;
                    #10;
                    pd_rd_out[0] = 0;
                    #70;
                end
                pd_rd_out[0] = 1;
            end
        join

        #1000;
        $finish;
    end

endmodule