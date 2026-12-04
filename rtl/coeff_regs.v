`timescale 1ps/1fs
// Calibration coefficient register bank (Q16.16 signed, 32 bits each).
// Register map (addr): 0 = a0, 1 = a1, 2 = a2, 3 = b. Writes are synchronous.
// `coeff_valid` is high only after all four registers have been written since
// reset; calibration output is flagged invalid otherwise.
module coeff_regs (
    input  wire         clk,
    input  wire         rst_n,
    input  wire         we,
    input  wire [1:0]   addr,
    input  wire [31:0]  wdata,
    output wire [127:0] coeffs,        // {b, a2, a1, a0}
    output wire         coeff_valid
);
    reg [31:0] a0, a1, a2, b;
    reg [3:0]  written;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            a0 <= 32'd0; a1 <= 32'd0; a2 <= 32'd0; b <= 32'd0;
            written <= 4'd0;
        end else if (we) begin
            case (addr)
                2'd0: begin a0 <= wdata; written[0] <= 1'b1; end
                2'd1: begin a1 <= wdata; written[1] <= 1'b1; end
                2'd2: begin a2 <= wdata; written[2] <= 1'b1; end
                2'd3: begin b  <= wdata; written[3] <= 1'b1; end
            endcase
        end
    end
    assign coeffs      = {b, a2, a1, a0};
    assign coeff_valid = (written == 4'hF);
endmodule
