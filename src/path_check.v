`timescale 1ns / 1ps
// Parallel flood fill: checks that BOTH pawns can still reach their goal
// rows with the given (tentative) walls. Pawns are ignored as obstacles,
// as in the official rule. Every cell updates in parallel each clock, so
// the search finishes in at most ~81 cycles (well under 1 us at 100 MHz).
// P1 goal = row 0, P2 goal = row 8.
module path_check (
    input             clk,
    input             rst,
    input             start,       // 1-cycle pulse; inputs must stay stable while busy
    input      [63:0] hw, vw,
    input      [3:0]  p1r, p1c, p2r, p2c,
    output reg        busy,
    output reg        done,        // 1-cycle pulse when finished
    output reg        ok           // valid with done: both players have a path
);
    reg  [80:0] reach1, reach2;
    wire [80:0] next1, next2;

    // open_dn[i]: cell i (r<8) connects to the cell below it.
    // open_rt[i]: cell i (c<8) connects to the cell to its right.
    wire [80:0] open_dn, open_rt;

    genvar r, c;
    generate
        for (r = 0; r < 9; r = r + 1) begin : row
            for (c = 0; c < 9; c = c + 1) begin : col
                localparam I = r*9 + c;
                // --- connectivity ---
                if (r < 8) begin : g_dn
                    wire b0, b1;
                    if (c <= 7) begin : g0 assign b0 = hw[r*8 + c];     end else begin : g0n assign b0 = 1'b0; end
                    if (c >= 1) begin : g1 assign b1 = hw[r*8 + c - 1]; end else begin : g1n assign b1 = 1'b0; end
                    assign open_dn[I] = ~(b0 | b1);
                end else begin : g_dn_edge
                    assign open_dn[I] = 1'b0;
                end
                if (c < 8) begin : g_rt
                    wire b0, b1;
                    if (r <= 7) begin : g0 assign b0 = vw[r*8 + c];       end else begin : g0n assign b0 = 1'b0; end
                    if (r >= 1) begin : g1 assign b1 = vw[(r-1)*8 + c];   end else begin : g1n assign b1 = 1'b0; end
                    assign open_rt[I] = ~(b0 | b1);
                end else begin : g_rt_edge
                    assign open_rt[I] = 1'b0;
                end
                // --- one expansion step ---
                wire from_up1, from_dn1, from_lt1, from_rt1;
                wire from_up2, from_dn2, from_lt2, from_rt2;
                if (r > 0) begin : g_up
                    assign from_up1 = reach1[I-9] & open_dn[I-9];
                    assign from_up2 = reach2[I-9] & open_dn[I-9];
                end else begin : g_up_n
                    assign from_up1 = 1'b0; assign from_up2 = 1'b0;
                end
                if (r < 8) begin : g_down
                    assign from_dn1 = reach1[I+9] & open_dn[I];
                    assign from_dn2 = reach2[I+9] & open_dn[I];
                end else begin : g_down_n
                    assign from_dn1 = 1'b0; assign from_dn2 = 1'b0;
                end
                if (c > 0) begin : g_left
                    assign from_lt1 = reach1[I-1] & open_rt[I-1];
                    assign from_lt2 = reach2[I-1] & open_rt[I-1];
                end else begin : g_left_n
                    assign from_lt1 = 1'b0; assign from_lt2 = 1'b0;
                end
                if (c < 8) begin : g_right
                    assign from_rt1 = reach1[I+1] & open_rt[I];
                    assign from_rt2 = reach2[I+1] & open_rt[I];
                end else begin : g_right_n
                    assign from_rt1 = 1'b0; assign from_rt2 = 1'b0;
                end
                assign next1[I] = reach1[I] | from_up1 | from_dn1 | from_lt1 | from_rt1;
                assign next2[I] = reach2[I] | from_up2 | from_dn2 | from_lt2 | from_rt2;
            end
        end
    endgenerate

    localparam [80:0] ROW0 = 81'h1FF;          // cells 0..8
    localparam [80:0] ROW8 = 81'h1FF << 72;    // cells 72..80

    wire p1_goal = |(reach1 & ROW0);
    wire p2_goal = |(reach2 & ROW8);

    always @(posedge clk) begin
        if (rst) begin
            busy <= 1'b0; done <= 1'b0; ok <= 1'b0;
            reach1 <= 81'b0; reach2 <= 81'b0;
        end else begin
            done <= 1'b0;
            if (start) begin
                busy   <= 1'b1;
                reach1 <= 81'b1 << (p1r*9 + p1c);
                reach2 <= 81'b1 << (p2r*9 + p2c);
            end else if (busy) begin
                if ((p1_goal && p2_goal) || (next1 == reach1 && next2 == reach2)) begin
                    busy <= 1'b0;
                    done <= 1'b1;
                    ok   <= p1_goal && p2_goal;
                end else begin
                    reach1 <= next1;
                    reach2 <= next2;
                end
            end
        end
    end
endmodule
