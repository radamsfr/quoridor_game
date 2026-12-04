`timescale 1ns / 1ps
// Synchronizes and debounces a push button, then emits a 1-cycle pulse
// on each press. N = number of stable clock cycles required
// (default 1,000,000 = 10 ms at 100 MHz).
module debounce #(
    parameter integer N = 1000000
) (
    input      clk,
    input      btn,
    output reg pulse
);
    reg s0 = 1'b0, s1 = 1'b0;          // 2-FF synchronizer
    reg stable = 1'b0;
    reg [$clog2(N+1)-1:0] cnt = 0;

    always @(posedge clk) begin
        s0 <= btn;
        s1 <= s0;
        pulse <= 1'b0;
        if (s1 == stable) begin
            cnt <= 0;
        end else if (cnt == N - 1) begin
            cnt    <= 0;
            stable <= s1;
            if (s1) pulse <= 1'b1;     // rising edge of the debounced signal
        end else begin
            cnt <= cnt + 1'b1;
        end
    end
endmodule
