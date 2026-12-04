`timescale 1ps/1fs
// Edge counter for the sensing RO. Runs in the RO clock domain.
// `clear` is an asynchronous clear driven from the system domain. It is held
// high while the ring starts up and released at the start of the window, so
// the count covers exactly the measurement interval. Saturates at 2^24-1.
module ro_counter_s (
    input  wire        ro_s_clk,
    input  wire        clear,
    output reg  [23:0] count_s
);
    always @(posedge ro_s_clk or posedge clear) begin
        if (clear)
            count_s <= 24'd0;
        else if (count_s != 24'hFFFFFF)
            count_s <= count_s + 24'd1;
    end
endmodule
