`timescale 1ps/1fs
// Measurement window timer in the system clock domain.
// While `start` is high, counts WINDOW cycles then holds `window_done` high
// until `start` is released. Used both for the RO start-up delay and for the
// measurement window.
module window_timer #(
    parameter WINDOW = 65536,          // cycles; the last count is WINDOW-1
    parameter WIDTH  = 17
) (
    input  wire clk,
    input  wire rst_n,
    input  wire start,
    output reg  window_done
);
    reg [WIDTH-1:0] cnt;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt         <= {WIDTH{1'b0}};
            window_done <= 1'b0;
        end else if (!start) begin
            cnt         <= {WIDTH{1'b0}};
            window_done <= 1'b0;
        end else if (!window_done) begin
            if (cnt == WINDOW - 1)
                window_done <= 1'b1;
            else
                cnt <= cnt + 1'b1;
        end
    end
endmodule
