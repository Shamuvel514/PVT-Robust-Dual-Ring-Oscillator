`timescale 1ps/1fs
// R = floor(NS * 2^20 / NR), unsigned UQ4.20 (24 bits).
// `ready` is low when NR is zero; the caller must treat that as an error.
module ratio_calculator (
    input  wire [23:0] count_s,
    input  wire [23:0] count_r,
    output wire [23:0] ratio,
    output wire        ready
);
    wire [43:0] num = {20'd0, count_s} << 20;
    wire [43:0] q   = (count_r == 24'd0) ? 44'd0 : (num / {20'd0, count_r});
    assign ratio = q[23:0];
    assign ready = (count_r != 24'd0);
endmodule
