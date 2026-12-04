`timescale 1ps/1fs
module tb_output_register;
    reg clk = 0, rst_n = 0, load = 0, ok = 1;
    reg signed [15:0] tin = 0;
    wire signed [15:0] tout;
    wire valid;
    integer errors = 0;
    output_register dut (.clk(clk), .rst_n(rst_n), .load(load), .ok(ok),
                         .temp_in(tin), .temp_out(tout), .valid(valid));
    always #5000 clk = ~clk;
    initial begin
        #12000 rst_n = 1;
        @(negedge clk); tin = 16'sd1600; load = 1;
        @(negedge clk); load = 0; #1;
        if (tout !== 16'sd1600 || valid !== 1'b1) begin errors = errors + 1; $display("FAIL good load"); end
        @(negedge clk); #1 if (valid !== 1'b0) begin errors = errors + 1; $display("FAIL valid not 1-cycle"); end
        // error case: no valid pulse, output unchanged
        @(negedge clk); tin = 16'sd2000; load = 1; ok = 0;
        @(negedge clk); load = 0; ok = 1; #1;
        if (valid !== 1'b0 || tout !== 16'sd1600) begin errors = errors + 1; $display("FAIL error path"); end
        $display("tb_output_register errors=%0d", errors);
        $finish;
    end
endmodule
