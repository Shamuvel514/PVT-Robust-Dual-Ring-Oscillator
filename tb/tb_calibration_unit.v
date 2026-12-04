`timescale 1ps/1fs
module tb_calibration_unit;
    reg [23:0] r;
    reg [15:0] p;
    reg [127:0] c;
    wire signed [15:0] t;
    integer errors = 0;
    calibration_unit dut (.ratio(r), .process_value(p), .coeffs(c), .temp_out(t));
    // coefficient packing: {b, a2, a1, a0}, each Q16.16
    function [127:0] pack(input signed [31:0] a0, input signed [31:0] a1,
                          input signed [31:0] a2, input signed [31:0] b);
        pack = {b, a2, a1, a0};
    endfunction
    task check(input signed [15:0] exp);
        begin
            #1;
            if (t !== exp) begin errors = errors + 1; $display("FAIL t=%0d exp=%0d (Q10.6)", t, exp); end
        end
    endtask
    initial begin
        // constant term only: T = 25 C -> 25*64 = 1600 in Q10.6
        c = pack(25*65536, 0, 0, 0); r = 0; p = 16'd32768; check(16'sd1600);
        // linear in R: a1 = 100 C per unit R, R = 0.25 (ratio 262144) -> T = 25 + 25 = 50 -> 3200
        c = pack(25*65536, 100*65536, 0, 0); r = 24'd262144; p = 16'd32768; check(16'sd3200);
        // quadratic: a2 = 64 C, R = 0.5 (524288) -> R^2 = 0.25 -> +16 C -> T = 41 -> 2624
        c = pack(25*65536, 0, 64*65536, 0); r = 24'd524288; p = 16'd32768; check(16'sd2624);
        // process term: b = 10 C per unit P, P = +0.5 (P_u = 32768 + 8192 = 40960) -> +5 C -> 30 -> 1920
        c = pack(25*65536, 0, 0, 10*65536); r = 0; p = 16'd40960; check(16'sd1920);
        // saturation high (Q10.6 max 32767)
        c = pack(1000*65536, 0, 0, 0); r = 0; p = 16'd32768; check(16'sh7FFF);
        $display("tb_calibration_unit errors=%0d", errors);
        $finish;
    end
endmodule
