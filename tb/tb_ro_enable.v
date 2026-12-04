`timescale 1ps/1fs
module tb_ro_enable;
    reg en = 0;
    wire s, r;
    integer errors = 0;
    ro_enable dut (.enable(en), .ro_s_en(s), .ro_r_en(r));
    initial begin
        #1 if (s || r) errors = errors + 1;
        en = 1; #1 if (!s || !r) errors = errors + 1;
        en = 0; #1 if (s || r) errors = errors + 1;
        $display("tb_ro_enable errors=%0d", errors);
        $finish;
    end
endmodule
