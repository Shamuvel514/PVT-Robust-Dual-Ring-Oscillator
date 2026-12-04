`timescale 1ps/1fs
module tb_sensor_fsm;
    reg clk = 0, rst_n = 0, start = 0, done = 0;
    wire [2:0] st;
    integer errors = 0;
    sensor_fsm dut (.clk(clk), .rst_n(rst_n), .start(start), .done(done), .state(st));
    always #5000 clk = ~clk;
    task step(input [2:0] expect_before, input [2:0] expect_after, input d);
        begin
            @(negedge clk);
            if (st !== expect_before) begin errors = errors + 1; $display("FAIL state %0d exp %0d", st, expect_before); end
            done = d;
            @(posedge clk); #1; done = 0;
            if (st !== expect_after) begin errors = errors + 1; $display("FAIL after step state %0d exp %0d", st, expect_after); end
        end
    endtask
    initial begin
        #12000 rst_n = 1;
        @(negedge clk); start = 1; @(posedge clk); #1; start = 0;   // IDLE -> OSC
        step(3'd1, 3'd1, 0);      // OSC holds without done
        step(3'd1, 3'd2, 1);      // OSC -> MEAS
        step(3'd2, 3'd3, 1);      // MEAS -> CAP
        step(3'd3, 3'd4, 1);      // CAP -> RAT
        step(3'd4, 3'd5, 1);      // RAT -> TMP
        step(3'd5, 3'd6, 1);      // TMP -> OUT
        step(3'd6, 3'd0, 0);      // OUT -> IDLE
        $display("tb_sensor_fsm errors=%0d", errors);
        $finish;
    end
endmodule
