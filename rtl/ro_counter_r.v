`timescale 1ps/1fs
// Edge counter for the reference RO. Runs in the RO clock domain.
// `clear` is an asynchronous clear driven from the system domain. It is held
// high while the ring starts up and released at the start of the window, so
// the count covers exactly the measurement interval. Saturates at 2^24-1.
module ro_counter_r (
    input  wire        ro_r_clk,
    input  wire        clear,
    output reg  [23:0] count_r
);
    always @(posedge ro_r_clk or posedge clear) begin
        if (clear)
            count_r <= 24'd0;
        else if (count_r != 24'hFFFFFF)
            count_r <= count_r + 24'd1;
    end
endmodule
