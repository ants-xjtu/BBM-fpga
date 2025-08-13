`timescale 1ns / 1ps

module pd_arbitrator#(
        parameter PD_WIDTH = 128,
        parameter LEVEL = 0,
        parameter PREFETCH_PD_ADDR_WIDTH = 4,
        parameter TCQ = 1
    )(
        // clock and reset
        input clk,
        input rst_n,
        // PD in
        // port 1
        input [PD_WIDTH-1:0] pd_in_0,
        input pd_valid_in_0,
        output reg pd_rd_in_0,
        // port 2
        input [PD_WIDTH-1:0] pd_in_1,
        input pd_valid_in_1,
        output reg pd_rd_in_1,
        // PD out
        output reg [PD_WIDTH-1:0] pd_out,
        output pd_valid_out,
        input pd_rd_out,
        output reg port_sched,
        // queue state, 0 for full
        input [PREFETCH_PD_ADDR_WIDTH:0] pd_prefetch_queue_free_slots_0,
        input [PREFETCH_PD_ADDR_WIDTH:0] pd_prefetch_queue_free_slots_1
    );

    reg [PD_WIDTH-1:0] pd_port_0 = 0;
    reg pd_port_0_valid = 0;
    reg [PD_WIDTH-1:0] pd_port_1 = 0;
    reg pd_port_1_valid = 0;

    assign admin_port_0 = (pd_prefetch_queue_free_slots_0 > (LEVEL + 1));
    assign admin_port_1 = (pd_prefetch_queue_free_slots_1 > (LEVEL + 1));

    always @(posedge clk) begin
        if (~rst_n) begin
            
        end
        else begin
            if (pd_rd_in_0) begin
                if (pd_valid_in_0) begin
                    pd_port_0_valid <= #TCQ 1;
                    pd_port_0 <= #TCQ pd_in_0;
                end
                else begin
                    pd_port_0_valid <= #TCQ 0;
                    pd_port_0 <= #TCQ 0;
                end
            end
            if (pd_rd_in_1) begin
                if (pd_valid_in_1) begin
                    pd_port_1_valid <= #TCQ 1;
                    pd_port_1 <= #TCQ pd_in_1;
                end
                else begin
                    pd_port_1_valid <= #TCQ 0;
                    pd_port_1 <= #TCQ 0;
                end
            end
        end
    end

    assign pd_valid_out = (pd_port_0_valid & admin_port_0) | (pd_port_1_valid & admin_port_1);

    always @(*) begin
        if (pd_port_0_valid && pd_port_1_valid) begin
            if (admin_port_0) begin
                port_sched = 0;
                pd_out = pd_port_0;
                pd_rd_in_0 = pd_rd_out;
                pd_rd_in_1 = 0;
            end
            else if (admin_port_1) begin
                port_sched = 1;
                pd_out = pd_port_1;
                pd_rd_in_1 = pd_rd_out;
                pd_rd_in_0 = 0;
            end
            else begin
                port_sched = 0;
                pd_out = 0;
                pd_rd_in_0 = 0;
                pd_rd_in_1 = 0;
            end
        end
        else if (pd_port_0_valid) begin
            if (admin_port_0) begin
                port_sched = 0;
                pd_out = pd_port_0;
                pd_rd_in_0 = pd_rd_out;
                pd_rd_in_1 = 1;
            end
            else begin
                port_sched = 0;
                pd_out = 0;
                pd_rd_in_0 = 0;
                pd_rd_in_1 = 1;
            end
        end
        else if (pd_port_1_valid) begin
            if (admin_port_1) begin
                port_sched = 1;
                pd_out = pd_port_1;
                pd_rd_in_1 = pd_rd_out;
                pd_rd_in_0 = 1;
            end
            else begin
                port_sched = 0;
                pd_out = 0;
                pd_rd_in_1 = 0;
                pd_rd_in_0 = 1;
            end
        end
        else begin
            port_sched = 0;
            pd_out = 0;
            pd_rd_in_1 = 1;
            pd_rd_in_0 = 1;
        end
    end

endmodule
