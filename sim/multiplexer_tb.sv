`timescale 1ns / 1ps

// Self-checking reference for the externally visible 64:1 mux behavior.
module multiplexer_tb;
    reg clk = 1'b0;
    reg [31:0] index = 32'd0;
    reg [31:0] probe [0:63];
    wire [31:0] out;

    multiplexer dut (
        .clk(clk),
        .probe0(probe[0]), .probe1(probe[1]), .probe2(probe[2]), .probe3(probe[3]),
        .probe4(probe[4]), .probe5(probe[5]), .probe6(probe[6]), .probe7(probe[7]),
        .probe8(probe[8]), .probe9(probe[9]), .probe10(probe[10]), .probe11(probe[11]),
        .probe12(probe[12]), .probe13(probe[13]), .probe14(probe[14]), .probe15(probe[15]),
        .probe16(probe[16]), .probe17(probe[17]), .probe18(probe[18]), .probe19(probe[19]),
        .probe20(probe[20]), .probe21(probe[21]), .probe22(probe[22]), .probe23(probe[23]),
        .probe24(probe[24]), .probe25(probe[25]), .probe26(probe[26]), .probe27(probe[27]),
        .probe28(probe[28]), .probe29(probe[29]), .probe30(probe[30]), .probe31(probe[31]),
        .probe32(probe[32]), .probe33(probe[33]), .probe34(probe[34]), .probe35(probe[35]),
        .probe36(probe[36]), .probe37(probe[37]), .probe38(probe[38]), .probe39(probe[39]),
        .probe40(probe[40]), .probe41(probe[41]), .probe42(probe[42]), .probe43(probe[43]),
        .probe44(probe[44]), .probe45(probe[45]), .probe46(probe[46]), .probe47(probe[47]),
        .probe48(probe[48]), .probe49(probe[49]), .probe50(probe[50]), .probe51(probe[51]),
        .probe52(probe[52]), .probe53(probe[53]), .probe54(probe[54]), .probe55(probe[55]),
        .probe56(probe[56]), .probe57(probe[57]), .probe58(probe[58]), .probe59(probe[59]),
        .probe60(probe[60]), .probe61(probe[61]), .probe62(probe[62]), .probe63(probe[63]),
        .index(index),
        .out(out)
    );

    always #5 clk = ~clk;

    // Model a single 64:1 selection with the same input and output latency.
    reg [31:0] sampled_probe [0:63];
    reg [31:0] selected, reference_out;
    always @(posedge clk) begin
        for (int lane = 0; lane < 64; lane++)
            sampled_probe[lane] <= probe[lane];
        selected <= sampled_probe[index[5:0]];
        reference_out <= selected;
    end

    int cycle = 0;
    task automatic step(input int sel);
        index = sel;
        for (int lane = 0; lane < 64; lane++)
            probe[lane] = (cycle * 32'h0101_0101) ^ (lane * 32'h0001_0003);
        @(negedge clk);
        // The first valid word reaches out on the third rising edge.
        if (cycle >= 2 && (out !== reference_out || $isunknown(out)))
            $fatal(1, "Cycle %0d, ILA got %08x, expected %08x",
                   cycle, out, reference_out);
        cycle++;
    endtask

    initial begin
        step(0);
        for (int i = 0; i < 64; i++)
            step(i);

        // Change the selected group and lane every cycle while data changes.
        for (int i = 0; i < 64; i++)
            step((i * 17) % 64);
        for (int i = 63; i >= 0; i--)
            step(i);
        step(63); // Drain the final selection.
        $display("PASS multiplexer: 64 indices, changing data (%0d cycles)", cycle);
        $finish;
    end
endmodule
