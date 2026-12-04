`timescale 1ns / 1ps
// Combinational legal-move generator for the player to move.
// legal[r*9+c] = 1 if the current pawn may move to cell (r,c) this turn.
// Rules: one orthogonal step if no wall; if the opponent is in that cell,
// jump straight over it; if a wall or the edge is behind the opponent,
// step diagonally to either side of the opponent instead (if not walled).
module move_gen (
    input  [3:0]  prow, pcol,      // current player's pawn
    input  [3:0]  orow, ocol,  // opponent's pawn
    input  [63:0] hw, vw,
    output reg [80:0] legal
);
    `include "quoridor_defs.vh"

    integer d, d2, nr, nc, jr, jc, sr, sc, r0, c0, r1, c1;

    always @(*) begin
        legal = 81'b0;
        r0 = prow; c0 = pcol; r1 = orow; c1 = ocol;
        // default every scratch variable so no latches are inferred
        d2 = 0; nr = 0; nc = 0; jr = 0; jc = 0; sr = 0; sc = 0;
        for (d = 0; d < 4; d = d + 1) begin
            if (can_step(hw, vw, r0, c0, d)) begin
                nr = r0 + dr(d);
                nc = c0 + dc(d);
                if (nr != r1 || nc != c1) begin
                    legal[nr*9 + nc] = 1'b1;
                end else if (can_step(hw, vw, r1, c1, d)) begin
                    jr = r1 + dr(d);
                    jc = c1 + dc(d);
                    legal[jr*9 + jc] = 1'b1;
                end else begin
                    // Blocked behind the opponent: diagonal side steps.
                    for (d2 = 0; d2 < 4; d2 = d2 + 1) begin
                        if ((d2 / 2) != (d / 2) && can_step(hw, vw, r1, c1, d2)) begin
                            sr = r1 + dr(d2);
                            sc = c1 + dc(d2);
                            legal[sr*9 + sc] = 1'b1;
                        end
                    end
                end
            end
        end
    end
endmodule
