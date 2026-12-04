`timescale 1ps/1fs
// Gates the two ring oscillators. Both rings share one enable so that they
// run over exactly the same interval (common-mode drift cancels in the ratio).
module ro_enable (
    input  wire enable,
    output wire ro_s_en,
    output wire ro_r_en
);
    assign ro_s_en = enable;
    assign ro_r_en = enable;
endmodule
