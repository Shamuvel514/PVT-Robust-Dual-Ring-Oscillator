`timescale 1ps/1fs
// Top-level co-simulation. Replays (fS, fR) pairs from tb/generated/stimulus.txt
// through the full RTL: ring clocks are generated from the requested
// frequencies and gated by the RTL's own ro_on, so the oscillators run exactly
// while the FSM enables them. For each point it records the captured counts
// and the converted temperature to sim/rtl_results.txt.
module tb_sensor_top;
    `include "generated/params.vh"    // NR_NOM_TB (window-dependent nominal count)
    `include "generated/coeffs.vh"    // A0, A1, A2, B (Q16.16)

    localparam WINDOW = 4096;         // cycles; keeps simulation time reasonable

    reg clk = 0, rst_n = 0, enable = 0;
    reg ro_s = 0, ro_r = 0;
    reg cfg_we = 0; reg [1:0] cfg_addr = 0; reg [31:0] cfg_wdata = 0;
    wire signed [15:0] temp_out;
    wire valid;

    sensor_top #(.WINDOW_CYC(WINDOW), .NR_NOM(NR_NOM_TB), .STARTUP_CYC(64)) dut (
        .clk(clk), .rst_n(rst_n), .enable(enable), .temp_out(temp_out), .valid(valid),
        .ro_s_clk(ro_s), .ro_r_clk(ro_r),
        .cfg_we(cfg_we), .cfg_addr(cfg_addr), .cfg_wdata(cfg_wdata));

    always #5000 clk = ~clk;   // 100 MHz system clock

    real hs, hr;
    real fS, fR, tt_true;
    integer fi, fo, code, npts;
    integer cs, cr;

    // Ring oscillators: toggle only while the RTL enables them.
    always begin
        if (dut.ro_on) begin #(hs); ro_s = ~ro_s; end
        else begin ro_s = 0; #1000; end
    end
    always begin
        if (dut.ro_on) begin #(hr); ro_r = ~ro_r; end
        else begin ro_r = 0; #1000; end
    end

    task cfg_write(input [1:0] a, input [31:0] d);
        begin
            @(negedge clk); cfg_we = 1; cfg_addr = a; cfg_wdata = d;
            @(negedge clk); cfg_we = 0;
        end
    endtask

    initial begin
        fi = $fopen("generated/stimulus.txt", "r");
        fo = $fopen("../sim/rtl_results.txt", "w");
        #20000 rst_n = 1;
        cfg_write(0, A0); cfg_write(1, A1); cfg_write(2, A2); cfg_write(3, B);
        npts = 0;
        while (!$feof(fi)) begin
            code = $fscanf(fi, "%g %g %g\n", fS, fR, tt_true);
            if (code == 3) begin
                hs = 0.5e12 / fS;
                hr = 0.5e12 / fR;
                // start one conversion
                enable = 1;
                // wait for the FSM to reach OUTPUT, then capture the counters
                @(negedge clk);
                while (dut.state != 3'd6) @(negedge clk);
                cs = dut.count_s;
                cr = dut.count_r;
                enable = 0;
                // wait for the valid pulse
                @(negedge clk);
                while (!valid) @(negedge clk);
                $fdisplay(fo, "%0.6e %0.6e %0d %0d %0d %0d", fS, fR, cs, cr, temp_out, 1);
                // let the FSM return to IDLE before the next point
                repeat (4) @(negedge clk);
                npts = npts + 1;
            end
        end
        $fclose(fi); $fclose(fo);
        $display("tb_sensor_top: %0d conversions written to sim/rtl_results.txt", npts);
        $finish;
    end
endmodule
