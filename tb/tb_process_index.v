`timescale 1ps/1fs
module tb_process_index;
    reg [23:0] nr;
    wire [15:0] p;
    integer errors = 0;
    process_index #(.NR_NOM(1000000)) dut (.count_r(nr), .process_value(p));
    task check(input [23:0] n, input [15:0] expect_p);
        begin
            nr = n; #1;
            if (p !== expect_p) begin errors = errors + 1; $display("FAIL NR=%0d got %0d exp %0d", n, p, expect_p); end
        end
    endtask
    initial begin
        check(24'd1000000, 16'd32768);     // P = 0
        check(24'd1100000, 16'd34406);     // P = +0.1  -> 32768 + 1638.4 -> floor 1638
        check(24'd900000,  16'd31129);     // P = -0.1 -> 32768 - 1638.4 -> floor -1639
        check(24'd16777215, 16'hFFFF);     // saturate high
        $display("tb_process_index errors=%0d", errors);
        $finish;
    end
endmodule
