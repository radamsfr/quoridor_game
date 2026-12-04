`timescale 1ns / 1ps
// Quoridor game state and rules (2 players).
// Player 0 (P1, red) starts at row 8 col 4 and must reach row 0.
// Player 1 (P2, blue) starts at row 0 col 4 and must reach row 8.
// Each player has 10 walls.
//
// Controls (all *_p inputs are 1-cycle pulses from the debouncers):
//   mode_wall = 0: cursor selects a cell; btn_c moves the pawn there if legal.
//   mode_wall = 1: cursor selects a wall slot (0..7); orient_v picks
//                  horizontal (0) or vertical (1); btn_c places the wall if legal.
//   After a win, btn_c starts a new game.
module game_ctrl (
    input             clk,
    input             rst,
    input             btn_u_p, btn_d_p, btn_l_p, btn_r_p, btn_c_p,
    input             mode_wall,
    input             orient_v,
    output reg [3:0]  p1r, p1c, p2r, p2c,
    output reg [63:0] hw, vw,
    output reg [3:0]  walls1, walls2,
    output reg        turn,          // 0 = P1, 1 = P2
    output reg [3:0]  cur_r, cur_c,  // cursor (cell coords; wall slot = min(cur,7))
    output reg [1:0]  winner,        // 0 none, 1 P1, 2 P2
    output reg        err_p,         // 1-cycle pulse on an illegal action
    output            checking,      // path search in progress
    output     [80:0] legal,         // legal destinations for the player to move
    output            wall_ok_basic  // previewed wall passes count/overlap/cross checks
);
    localparam [2:0] S_PLAY       = 3'd0,
                     S_CHECK      = 3'd1, // wall reachability check
                     S_WIN        = 3'd2,
                     S_MOVE_CHECK = 3'd3,
                     S_MOVE_COMMIT= 3'd4;
    reg [2:0] state;

    // Registered pawn-move request; cursor inputs cannot change during validation.
    reg [3:0] req_r, req_c;
    reg       move_valid;
    reg [80:0] legal_snapshot;
    wire [6:0] req_idx = ({3'b0, req_r} * 7'd9) + {3'b0, req_c};

    // ---------------- move generation for the player to move ----------------
    wire [3:0] my_r  = turn ? p2r : p1r;
    wire [3:0] my_c  = turn ? p2c : p1c;
    wire [3:0] opp_r = turn ? p1r : p2r;
    wire [3:0] opp_c = turn ? p1c : p2c;

    move_gen u_move (
        .prow(my_r), .pcol(my_c), .orow(opp_r), .ocol(opp_c),
        .hw(hw), .vw(vw), .legal(legal)
    );

    // ---------------- wall preview / basic legality ----------------
    wire [2:0] wr = (cur_r > 4'd7) ? 3'd7 : cur_r[2:0];
    wire [2:0] wc = (cur_c > 4'd7) ? 3'd7 : cur_c[2:0];
    wire [5:0] wi = {wr, wc};          // wr*8 + wc
    wire [3:0] my_walls = turn ? walls2 : walls1;

    wire h_free = !hw[wi] && !vw[wi]
                  && !((wc != 3'd0) && hw[wi - 6'd1])
                  && !((wc != 3'd7) && hw[wi + 6'd1]);
    wire v_free = !vw[wi] && !hw[wi]
                  && !((wr != 3'd0) && vw[wi - 6'd8])
                  && !((wr != 3'd7) && vw[wi + 6'd8]);
    assign wall_ok_basic = (my_walls != 4'd0) && (orient_v ? v_free : h_free);

    // ---------------- path check on the tentative wall set ----------------
    reg  [63:0] t_hw, t_vw;
    reg         pc_start;
    wire        pc_busy, pc_done, pc_ok;

    path_check u_path (
        .clk(clk), .rst(rst), .start(pc_start),
        .hw(t_hw), .vw(t_vw),
        .p1r(p1r), .p1c(p1c), .p2r(p2r), .p2c(p2c),
        .busy(pc_busy), .done(pc_done), .ok(pc_ok)
    );
    assign checking = (state == S_CHECK);

    // ---------------- cursor limits ----------------
    wire [3:0] max_rc = mode_wall ? 4'd7 : 4'd8;


    task new_game;
        begin
            p1r <= 4'd8; p1c <= 4'd4;
            p2r <= 4'd0; p2c <= 4'd4;
            hw <= 64'b0; vw <= 64'b0;
            walls1 <= 4'd10; walls2 <= 4'd10;
            turn <= 1'b0;
            cur_r <= 4'd8; cur_c <= 4'd4;
            winner <= 2'd0;
            state <= S_PLAY;
        end
    endtask

    always @(posedge clk) begin
        if (rst) begin
            new_game;
            err_p <= 1'b0;
            pc_start <= 1'b0;
            t_hw <= 64'b0; t_vw <= 64'b0;
            req_r <= 4'd0; req_c <= 4'd0;
            move_valid <= 1'b0;
            legal_snapshot <= 81'b0;
        end else begin
            err_p    <= 1'b0;
            pc_start <= 1'b0;

            // Keep the cursor inside the active grid (e.g. after switching to wall mode).
            if (state == S_PLAY) begin
                if (cur_r > max_rc) cur_r <= max_rc;
                if (cur_c > max_rc) cur_c <= max_rc;
            end

            case (state)
            S_PLAY: begin
                if (btn_u_p && cur_r != 4'd0)   cur_r <= cur_r - 4'd1;
                if (btn_d_p && cur_r <  max_rc) cur_r <= cur_r + 4'd1;
                if (btn_l_p && cur_c != 4'd0)   cur_c <= cur_c - 4'd1;
                if (btn_r_p && cur_c <  max_rc) cur_c <= cur_c + 4'd1;

                if (btn_c_p) begin
                    if (!mode_wall) begin
                        // ----- pawn move -----
                        // Phase 1: snapshot the legal moves and requested destination.
                        req_r <= cur_r;
                        req_c <= cur_c;
                        legal_snapshot <= legal;
                        state <= S_MOVE_CHECK;
                    end else begin
                        // ----- wall placement: basic checks now, path check next -----
                        if (wall_ok_basic) begin
                            t_hw <= hw | (orient_v ? 64'b0 : (64'b1 << wi));
                            t_vw <= vw | (orient_v ? (64'b1 << wi) : 64'b0);
                            pc_start <= 1'b1;
                            state <= S_CHECK;
                        end else begin
                            err_p <= 1'b1;
                        end
                    end
                end
            end

            S_MOVE_CHECK: begin
                // Phase 2: select a bit from the registered legal move mask.
                // Separates move generation and 81-way mux across cycles.
                move_valid <= (req_r <= 4'd8 && req_c <= 4'd8)
                              && legal_snapshot[req_idx];
                state <= S_MOVE_COMMIT;
            end

            S_MOVE_COMMIT: begin
                // Phase 3: commit using only the registered decision.
                if (move_valid) begin
                    if (!turn) begin
                        p1r <= req_r; p1c <= req_c;
                        if (req_r == 4'd0) begin
                            winner <= 2'd1;
                            state <= S_WIN;
                        end else begin
                            turn <= 1'b1;
                            cur_r <= p2r; cur_c <= p2c;
                            state <= S_PLAY;
                        end
                    end else begin
                        p2r <= req_r; p2c <= req_c;
                        if (req_r == 4'd8) begin
                            winner <= 2'd2;
                            state <= S_WIN;
                        end else begin
                            turn <= 1'b0;
                            cur_r <= p1r; cur_c <= p1c;
                            state <= S_PLAY;
                        end
                    end
                end else begin
                    err_p <= 1'b1;
                    state <= S_PLAY;
                end
            end

            S_CHECK: begin
                if (pc_done) begin
                    if (pc_ok) begin
                        hw <= t_hw;
                        vw <= t_vw;
                        if (!turn) begin
                            walls1 <= walls1 - 4'd1;
                            cur_r <= p2r; cur_c <= p2c;     // hand the cursor to P2
                        end else begin
                            walls2 <= walls2 - 4'd1;
                            cur_r <= p1r; cur_c <= p1c;     // hand the cursor to P1
                        end
                        turn <= ~turn;
                    end else begin
                        err_p <= 1'b1;
                    end
                    state <= S_PLAY;
                end
            end

            S_WIN: begin
                if (btn_c_p) new_game;
            end

            default: state <= S_PLAY;
            endcase
        end
    end
endmodule
