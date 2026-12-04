`timescale 1ps/1fs
module tb_ro_counters;
    reg ro_s = 0, ro_r = 0, clr = 1;
    wire [23:0] cs, cr;
    integer i, errors = 0;
    ro_counter_s u_s (.ro_s_clk(ro_s), .clear(clr), .count_s(cs));
    ro_counter_r u_r (.ro_r_clk(ro_r), .clear(clr), .count_r(cr));
    initial begin
        #1000 clr = 1;  #1000 clr = 0;
        for (i = 0; i < 37; i = i + 1) begin #500 ro_s = 1; #500 ro_s = 0; end
        for (i = 0; i < 5; i = i + 1) begin #500 ro_r = 1; #500 ro_r = 0; end
        #100;
        if (cs !== 24'd37) begin errors = errors + 1; $display("FAIL count_s %0d != 37", cs); end
        if (cr !== 24'd5)  begin errors = errors + 1; $display("FAIL count_r %0d != 5", cr); end
        // asynchronous clear while the clock is idle
        clr = 1; #10 if (cs !== 0 || cr !== 0) begin errors = errors + 1; $display("FAIL async clear"); end
        clr = 0;
        $display("tb_ro_counters errors=%0d", errors);
        $finish;
    end
endmodule
