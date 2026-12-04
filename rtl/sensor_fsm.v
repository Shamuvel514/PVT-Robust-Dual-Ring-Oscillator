`timescale 1ps/1fs
// Sequencer: IDLE -> OSC_START -> MEASURE -> CAPTURE -> RATIO_CALC ->
//            TEMP_CALC -> OUTPUT -> IDLE.
// `done` is the completion strobe of the current state, formed by the top
// level from the sub-block outputs. `state` drives the enables and clears.
module sensor_fsm (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       start,
    input  wire       done,
    output reg  [2:0] state
);
    localparam [2:0] S_IDLE = 3'd0, S_OSC = 3'd1, S_MEAS = 3'd2, S_CAP = 3'd3,
                     S_RAT  = 3'd4, S_TMP = 3'd5, S_OUT = 3'd6;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= S_IDLE;
        end else begin
            case (state)
                S_IDLE: if (start)  state <= S_OSC;
                S_OSC:  if (done)   state <= S_MEAS;
                S_MEAS: if (done)   state <= S_CAP;
                S_CAP:  if (done)   state <= S_RAT;
                S_RAT:  if (done)   state <= S_TMP;
                S_TMP:  if (done)   state <= S_OUT;
                S_OUT:              state <= S_IDLE;
                default:            state <= S_IDLE;
            endcase
        end
    end
endmodule
