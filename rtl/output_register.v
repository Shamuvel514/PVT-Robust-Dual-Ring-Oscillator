`timescale 1ps/1fs
// Holds the converted temperature. `load` is a one-cycle strobe from the FSM
// in OUTPUT; `valid` pulses for one cycle after a successful load.
module output_register (
    input  wire               clk,
    input  wire               rst_n,
    input  wire               load,
    input  wire               ok,        // 0 when the conversion had an error
    input  wire signed [15:0] temp_in,
    output reg  signed [15:0] temp_out,
    output reg                valid
);
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            temp_out <= 16'sd0;
            valid    <= 1'b0;
        end else begin
            valid <= 1'b0;
            if (load && ok) begin
                temp_out <= temp_in;
                valid    <= 1'b1;
            end
        end
    end
endmodule
