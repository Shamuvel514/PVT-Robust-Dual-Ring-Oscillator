`timescale 1ps/1fs
module tb_window_timer;
    reg clk = 0, rst_n = 0, start = 0;
    wire done;
    integer cycles, errors = 0;
    window_timer #(.WINDOW(10), .WIDTH(8)) dut (.clk(clk), .rst_n(rst_n), .start(start), .window_done(done));
    always #5000 clk = ~clk;
    initial begin
        #12000 rst_n = 1;
        @(negedge clk); start = 1;
        cycles = 0;
        // sample on falling edges so the DUT's registered done is stable
        while (!done && cycles < 100) begin @(negedge clk); cycles = cycles + 1; end
        if (cycles != 10) begin errors = errors + 1; $display("FAIL window length %0d != 10", cycles); end
        repeat (5) @(posedge clk);
        if (!done) begin errors = errors + 1; $display("FAIL done not held"); end
        @(negedge clk); start = 0; @(posedge clk); #1;
        if (done) begin errors = errors + 1; $display("FAIL done not cleared by start low"); end
        $display("tb_window_timer errors=%0d", errors);
        $finish;
    end
endmodule
