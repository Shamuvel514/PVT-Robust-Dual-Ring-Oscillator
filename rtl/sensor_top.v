// Dual-RO temperature sensor, digital side.
//
// Ports (as specified): clk, rst_n, enable, temp_out, valid.
//
// The two ring oscillators are analog. Their outputs enter this module as the
// nets ro_s_clk and ro_r_clk, which the mixed-signal top level connects to the
// schematic. In simulation the testbench drives them.
//
// Configuration bus (cfg_*): coefficient writes. At SoC integration this is
// the register-interface port; the testbench drives it hierarchically.
//
// Clock/reset: the spec's listing omits clk/rst_n for the sequential blocks;
// they are added here so every register has a defined clock and reset.
`timescale 1ps/1fs
module sensor_top #(
    parameter WINDOW_CYC = 65536,    // measurement window in clk cycles
    parameter NR_NOM     = 3080000,  // reference count over WINDOW_CYC at nominal
    parameter STARTUP_CYC = 64       // cycles to let the rings start before counting
) (
    input  wire              clk,
    input  wire              rst_n,
    input  wire              enable,
    output wire signed [15:0] temp_out,
    output wire              valid,
    // analog ring-oscillator nets
    input  wire              ro_s_clk,
    input  wire              ro_r_clk,
    // coefficient register interface
    input  wire              cfg_we,
    input  wire [1:0]        cfg_addr,
    input  wire [31:0]       cfg_wdata
);
    localparam [2:0] S_IDLE = 3'd0, S_OSC = 3'd1, S_MEAS = 3'd2, S_CAP = 3'd3,
                     S_RAT  = 3'd4, S_TMP = 3'd5, S_OUT = 3'd6;

    wire [2:0] state;
    wire ro_s_en, ro_r_en;
    wire osc_done, window_done, capture_done;
    wire [23:0] count_s, count_r, ratio;
    wire ratio_ready;
    wire [15:0] process_value;
    wire [127:0] coeffs;
    wire coeff_valid;
    wire signed [15:0] temp_calc;

    // registered pipeline values
    reg [23:0] ratio_q;
    reg [15:0] pidx_q;
    reg        err_zero_ref;

    wire ro_on  = (state == S_OSC) || (state == S_MEAS);
    wire clr    = (state == S_IDLE) || (state == S_OSC);   // counters held cleared during start-up
    wire timer_osc_start  = (state == S_OSC);
    wire timer_meas_start = (state == S_MEAS);

    // done strobes per state
    wire done_now = (state == S_RAT) || (state == S_TMP) || (state == S_OUT);
    wire done = (state == S_OSC)  ? osc_done :
                (state == S_MEAS) ? window_done :
                (state == S_CAP)  ? capture_done :
                done_now;

    sensor_fsm u_fsm (.clk(clk), .rst_n(rst_n), .start(enable), .done(done), .state(state));

    ro_enable u_en (.enable(ro_on), .ro_s_en(ro_s_en), .ro_r_en(ro_r_en));

    // Start-up delay before counting; then the measurement window.
    window_timer #(.WINDOW(STARTUP_CYC), .WIDTH(16)) u_startup (
        .clk(clk), .rst_n(rst_n), .start(timer_osc_start), .window_done(osc_done));
    window_timer #(.WINDOW(WINDOW_CYC), .WIDTH(24)) u_window (
        .clk(clk), .rst_n(rst_n), .start(timer_meas_start), .window_done(window_done));

    // Oscillator counters: asynchronous clear from the system domain.
    ro_counter_s u_cs (.ro_s_clk(ro_s_clk), .clear(clr), .count_s(count_s));
    ro_counter_r u_cr (.ro_r_clk(ro_r_clk), .clear(clr), .count_r(count_r));

    counter_capture u_cap (.clk(clk), .rst_n(rst_n), .window_done(window_done),
        .count_s(count_s), .count_r(count_r), .capture_done(capture_done));

    ratio_calculator u_ratio (.count_s(count_s), .count_r(count_r),
        .ratio(ratio), .ready(ratio_ready));

    process_index #(.NR_NOM(NR_NOM)) u_pidx (.count_r(count_r), .process_value(process_value));

    coeff_regs u_coef (.clk(clk), .rst_n(rst_n), .we(cfg_we), .addr(cfg_addr),
        .wdata(cfg_wdata), .coeffs(coeffs), .coeff_valid(coeff_valid));

    calibration_unit u_cal (.ratio(ratio_q), .process_value(pidx_q),
        .coeffs(coeffs), .temp_out(temp_calc));

    // Register the combinational ratio/process results at the end of RATIO_CALC.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ratio_q      <= 24'd0;
            pidx_q       <= 16'd0;
            err_zero_ref <= 1'b0;
        end else begin
            if (state == S_RAT) begin
                ratio_q      <= ratio;
                pidx_q       <= process_value;
                err_zero_ref <= ~ratio_ready;
            end
        end
    end

    // Counter saturation means the window measured more edges than the 24-bit
    // count can hold, so the ratio is not trustworthy.
    wire err_overflow = (count_s == 24'hFFFFFF) || (count_r == 24'hFFFFFF);
    wire ok = ~err_zero_ref & ~err_overflow & coeff_valid;

    output_register u_out (.clk(clk), .rst_n(rst_n), .load(state == S_OUT), .ok(ok),
        .temp_in(temp_calc), .temp_out(temp_out), .valid(valid));
endmodule
