`timescale 1ps/1fs
module tb_counter_capture;
    reg clk = 0, rst_n = 0, wd = 0;
    wire cd;
    integer n = 0, errors = 0;
    counter_capture #(.SETTLE(4)) dut (.clk(clk), .rst_n(rst_n), .window_done(wd),
        .count_s(24'd0), .count_r(24'd0), .capture_done(cd));
    always #5000 clk = ~clk;
    initial begin
        #12000 rst_n = 1;
        @(negedge clk); wd = 1;
        // capture_done rises SETTLE+1 = 5 system cycles after window_done
        while (!cd && n < 20) begin @(negedge clk); n = n + 1; end
        if (n != 5) begin errors = errors + 1; $display("FAIL capture latency %0d", n); end
        @(posedge clk); #1 if (cd) begin errors = errors + 1; $display("FAIL capture_done not a pulse"); end
        $display("tb_counter_capture errors=%0d", errors);
        $finish;
    end
endmodule
