`timescale 1ps/1fs
// T = a0 + a1*R + a2*R^2 + b*P, all Q16.16 signed; output Q10.6 signed (16 bits).
//   R : UQ4.20 (24 bits)   -> value R_r = ratio / 2^20
//   P : offset-binary u16  -> value P_r = (P_u - 32768) / 2^14
// Products are computed at full width and shifted back to Q16.16 with
// round-half-up, then the final value is rounded to Q10.6 and saturated.
module calibration_unit (
    input  wire [23:0]  ratio,
    input  wire [15:0]  process_value,
    input  wire [127:0] coeffs,        // {b, a2, a1, a0}
    output reg  signed [15:0] temp_out
);
    wire signed [31:0] a0 = coeffs[31:0];
    wire signed [31:0] a1 = coeffs[63:32];
    wire signed [31:0] a2 = coeffs[95:64];
    wire signed [31:0] b  = coeffs[127:96];

    wire [23:0] r2_full = ({24'd0, ratio} * {24'd0, ratio}) >> 20; // UQ4.20 squared
    wire signed [47:0] r_s  = {24'd0, ratio};
    wire signed [47:0] r2_s = {24'd0, r2_full[23:0]};
    wire signed [47:0] p_s  = $signed({32'd0, process_value}) - 48'sd32768; // Q.14

    wire signed [63:0] t_a1 = a1 * r_s;     // Q16.16 * Q4.20  -> Q20.36
    wire signed [63:0] t_a2 = a2 * r2_s;
    wire signed [63:0] t_b  = b  * p_s;     // Q16.16 * Q.14   -> Q16.30

    wire signed [63:0] sum_q16 =
          $signed({{32{a0[31]}}, a0})
        + ((t_a1 + (64'sd1 <<< 19)) >>> 20)
        + ((t_a2 + (64'sd1 <<< 19)) >>> 20)
        + ((t_b  + (64'sd1 <<< 13)) >>> 14);

    // Q16.16 -> Q10.6 with round-half-up, then saturate to 16 bits.
    wire signed [63:0] q10_6 = (sum_q16 + (64'sd1 <<< 9)) >>> 10;
    always @* begin
        if (q10_6 > 64'sd32767)       temp_out = 16'sh7FFF;
        else if (q10_6 < -64'sd32768) temp_out = 16'sh8000;
        else                          temp_out = q10_6[15:0];
    end
endmodule
