`timescale 1ps/1fs
module tb_ratio_calculator;
    reg [23:0] s, r;
    wire [23:0] q;
    wire ready;
    integer errors = 0;
    ratio_calculator dut (.count_s(s), .count_r(r), .ratio(q), .ready(ready));
    task check(input [23:0] ss, input [23:0] rr, input [23:0] expect_q, input expect_ready);
        begin
            s = ss; r = rr; #1;
            if (q !== expect_q || ready !== expect_ready) begin
                errors = errors + 1;
                $display("FAIL S=%0d R=%0d got q=%0d rdy=%b exp q=%0d rdy=%b", ss, rr, q, ready, expect_q, expect_ready);
            end
        end
    endtask
    initial begin
        // R = floor(S * 2^20 / N)
        check(24'd1000, 24'd4000, 24'd262144, 1);          // exact 0.25
        check(24'd3, 24'd2, 24'd1572864, 1);               // 1.5
        check(24'd123456, 24'd654321, 24'd197843, 1);      // floor check
        check(24'd5, 24'd0, 24'd0, 0);                     // zero reference
        $display("tb_ratio_calculator errors=%0d", errors);
        $finish;
    end
endmodule
