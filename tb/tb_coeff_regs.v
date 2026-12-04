`timescale 1ps/1fs
module tb_coeff_regs;
    reg clk = 0, rst_n = 0, we = 0;
    reg [1:0] addr = 0;
    reg [31:0] wd = 0;
    wire [127:0] coeffs;
    wire valid;
    integer errors = 0, k;
    coeff_regs dut (.clk(clk), .rst_n(rst_n), .we(we), .addr(addr), .wdata(wd),
                    .coeffs(coeffs), .coeff_valid(valid));
    always #5000 clk = ~clk;
    task wr(input [1:0] a, input [31:0] d);
        begin
            @(negedge clk); we = 1; addr = a; wd = d;
            @(negedge clk); we = 0;
        end
    endtask
    initial begin
        #12000 rst_n = 1;
        wr(0, 32'h11111111); wr(1, 32'h22222222); wr(2, 32'h33333333);
        #1 if (valid) begin errors = errors + 1; $display("FAIL valid before all written"); end
        wr(3, 32'h44444444);
        #1;
        if (!valid) begin errors = errors + 1; $display("FAIL valid after all written"); end
        if (coeffs !== {32'h44444444, 32'h33333333, 32'h22222222, 32'h11111111}) begin
            errors = errors + 1; $display("FAIL packing %h", coeffs);
        end
        $display("tb_coeff_regs errors=%0d", errors);
        $finish;
    end
endmodule
