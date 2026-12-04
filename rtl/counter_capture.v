`timescale 1ps/1fs
// Capture handshake between the window timer and the ratio logic.
// The RO counters are in their own clock domains, so the top level never
// samples them while the rings are running. The rings are disabled as soon as
// the window ends (the FSM leaves MEASURE), and `capture_done` is raised after
// SETTLE system cycles so the counters are quiescent before use.
module counter_capture #(
    parameter SETTLE = 4
) (
    input  wire clk,
    input  wire rst_n,
    input  wire window_done,
    input  wire [23:0] count_s,   // not sampled here; kept for interface symmetry
    input  wire [23:0] count_r,
    output reg  capture_done
);
    reg [2:0] settle;
    reg       armed;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            settle       <= 3'd0;
            armed        <= 1'b0;
            capture_done <= 1'b0;
        end else begin
            capture_done <= 1'b0;
            if (window_done && !armed) begin
                armed  <= 1'b1;
                settle <= 3'd0;
            end else if (armed) begin
                if (settle == SETTLE - 1) begin
                    capture_done <= 1'b1;
                    armed        <= 1'b0;
                end else begin
                    settle <= settle + 3'd1;
                end
            end
        end
    end
endmodule
