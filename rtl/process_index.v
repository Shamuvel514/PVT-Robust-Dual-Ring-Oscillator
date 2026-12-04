`timescale 1ps/1fs
// Process proxy from the reference count:
//   P = (NR - NR_NOM) / NR_NOM
// Encoded as offset-binary unsigned 16-bit: P_u = 2^15 + round-toward-minus-inf(P * 2^14),
// clamped to [0, 65535]. Decoding: P = (P_u - 32768) / 2^14.
// NR_NOM is a design-time constant (reference count at TT, 27 C, 1.8 V over the
// same window). K = floor(2^(14+20) / NR_NOM) turns the division into a
// multiply and an arithmetic right shift by 20; the Python golden model uses
// the same integer arithmetic.
module process_index #(
    parameter NR_NOM = 3080000
) (
    input  wire [23:0] count_r,
    output wire [15:0] process_value
);
    // 64-bit constant: (1 << 34) does not fit in a 32-bit integer.
    localparam [63:0] K = (64'd1 << 34) / NR_NOM;
    wire signed [25:0] dn   = $signed({2'b00, count_r}) - $signed(26'd0 + NR_NOM);
    wire signed [47:0] prod = dn * $signed({1'b0, K[31:0]});
    wire signed [47:0] p    = prod >>> 20;                    // floor(P * 2^14)
    wire signed [47:0] pu   = p + 48'sd32768;
    assign process_value = (pu < 0)      ? 16'd0 :
                           (pu > 65535)  ? 16'hFFFF :
                                           pu[15:0];
endmodule
