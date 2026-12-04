`timescale 1ns / 1ps
// Integration test for game_ctrl (+ move_gen + path_check).
// Drives the button pulses directly (no debouncing) and checks the rules.
module tb_game;
    reg clk = 0, rst = 1;
    reg bu = 0, bd = 0, bl = 0, br = 0, bc = 0;
    reg mode_wall = 0, orient_v = 0;

    wire [3:0]  p1r, p1c, p2r, p2c, walls1, walls2, cur_r, cur_c;
    wire [63:0] hw, vw;
    wire        turn, err_p, checking, wall_ok_basic;
    wire [1:0]  winner;
    wire [80:0] legal;

    game_ctrl dut (
        .clk(clk), .rst(rst),
        .btn_u_p(bu), .btn_d_p(bd), .btn_l_p(bl), .btn_r_p(br), .btn_c_p(bc),
        .mode_wall(mode_wall), .orient_v(orient_v),
        .p1r(p1r), .p1c(p1c), .p2r(p2r), .p2c(p2c),
        .hw(hw), .vw(vw), .walls1(walls1), .walls2(walls2),
        .turn(turn), .cur_r(cur_r), .cur_c(cur_c), .winner(winner),
        .err_p(err_p), .checking(checking), .legal(legal),
        .wall_ok_basic(wall_ok_basic)
    );

    always #5 clk = ~clk;

    integer errors = 0, n_err = 0;
    always @(posedge clk) if (err_p) n_err = n_err + 1;

    task pulse_u; begin @(negedge clk) bu = 1; @(negedge clk) bu = 0; @(negedge clk); end endtask
    task pulse_d; begin @(negedge clk) bd = 1; @(negedge clk) bd = 0; @(negedge clk); end endtask
    task pulse_l; begin @(negedge clk) bl = 1; @(negedge clk) bl = 0; @(negedge clk); end endtask
    task pulse_r; begin @(negedge clk) br = 1; @(negedge clk) br = 0; @(negedge clk); end endtask
    task confirm;
        begin
            @(negedge clk) bc = 1; @(negedge clk) bc = 0;
            repeat (3) @(negedge clk);
            while (checking) @(negedge clk);
            @(negedge clk);
        end
    endtask

    task goto;
        input integer r, c;
        begin
            while (cur_r > r) pulse_u;
            while (cur_r < r) pulse_d;
            while (cur_c > c) pulse_l;
            while (cur_c < c) pulse_r;
        end
    endtask

    // Move the pawn of the player to move to (r,c).
    task move;
        input integer r, c;
        begin
            mode_wall = 0; @(negedge clk); @(negedge clk);
            goto(r, c);
            confirm;
        end
    endtask

    // Place a wall for the player to move at slot (r,c); v = 1 vertical.
    task wall;
        input integer r, c, v;
        begin
            mode_wall = 1; orient_v = v; @(negedge clk); @(negedge clk); @(negedge clk);
            goto(r, c);
            confirm;
            mode_wall = 0;
        end
    endtask

    task check_expect;
        input [255:0] name;
        input         cond;
        begin
            if (cond) $display("pass %0s", name);
            else begin errors = errors + 1; $display("FAIL %0s", name); end
        end
    endtask

    task reset_game;
        begin
            rst = 1; repeat (3) @(negedge clk); rst = 0; @(negedge clk);
        end
    endtask

    integer e0;

    initial begin
        reset_game;
        check_expect("start: P1 at (8,4), P2 at (0,4)", p1r==8 && p1c==4 && p2r==0 && p2c==4);
        check_expect("start: 10 walls each, P1 to move", walls1==10 && walls2==10 && turn==0);

        // ---- illegal pawn move (two cells) ----
        e0 = n_err;
        move(6, 4);
        check_expect("illegal 2-cell move rejected", n_err == e0+1 && p1r==8 && turn==0);

        // ---- legal moves ----
        move(7, 4);
        check_expect("P1 moves to (7,4), turn passes", p1r==7 && p1c==4 && turn==1);
        move(1, 4);
        check_expect("P2 moves to (1,4), turn passes", p2r==1 && p2c==4 && turn==0);

        // ---- walls ----
        wall(3, 3, 0);
        check_expect("P1 places H wall at (3,3)", hw[3*8+3] && walls1==9 && turn==1);

        e0 = n_err;
        wall(3, 3, 0);
        check_expect("same slot rejected", n_err==e0+1 && walls2==10 && turn==1);
        e0 = n_err;
        wall(3, 4, 0);
        check_expect("overlapping H wall rejected", n_err==e0+1 && walls2==10 && turn==1);
        e0 = n_err;
        wall(3, 3, 1);
        check_expect("crossing V wall rejected", n_err==e0+1 && walls2==10 && turn==1);

        wall(3, 5, 0);
        check_expect("H wall at (3,5) accepted", hw[3*8+5] && walls2==9 && turn==0);

        // ---- path blocking: try to seal P2 in rows 0-1 (needs P2 back on row 0) ----
        reset_game;
        // P1: H walls along under row 0 at cols 0..7; P2: harmless V walls near the bottom.
        wall(0, 0, 0); wall(6, 0, 1);
        wall(0, 2, 0); wall(6, 2, 1);
        wall(0, 4, 0); wall(6, 4, 1);
        wall(0, 6, 0); wall(4, 0, 1);
        check_expect("4 H walls + 4 V walls placed", walls1==6 && walls2==6 && turn==0);
        e0 = n_err;
        wall(0, 7, 1);    // would close col 8 -> P2 trapped in row 0
        check_expect("path-blocking wall rejected", n_err==e0+1 && !vw[0*8+7] && walls1==6 && turn==0);
        wall(2, 7, 1);    // harmless elsewhere
        check_expect("other wall then accepted", vw[2*8+7] && walls1==5 && turn==1);

        // ---- jump ----
        reset_game;
        move(7,4); move(1,4); move(6,4); move(2,4); move(5,4); move(3,4);
        move(4,4);                       // P1 (4,4), P2 (3,4): adjacent
        check_expect("pawns adjacent", p1r==4 && p2r==3 && turn==1);
        check_expect("P2 may jump to (5,4)", legal[5*9+4] && !legal[4*9+4]);
        move(5,4);
        check_expect("P2 jumped over P1", p2r==5 && p2c==4);

        // ---- win ----
        reset_game;
        move(7,4); move(0,5);
        move(6,4); move(0,6);
        move(5,4); move(0,5);
        move(4,4); move(0,6);
        move(3,4); move(0,5);
        move(2,4); move(0,6);
        move(1,4); move(0,5);
        move(0,4);
        check_expect("P1 reaches row 0 and wins", winner==2'd1 && p1r==0);
        e0 = cur_r;
        pulse_d;
        check_expect("board frozen after the win", cur_r==e0 && p1r==0 && winner==2'd1);
        @(negedge clk) bc = 1; @(negedge clk) bc = 0; repeat (3) @(negedge clk);
        check_expect("btnC starts a new game", winner==0 && p1r==8 && p2r==0 && walls1==10);

        // ---- wall supply runs out ----
        reset_game;
        wall(0,0,0); wall(7,0,0);
        wall(0,2,0); wall(7,2,0);
        wall(0,4,0); wall(7,4,0);
        wall(2,0,0); wall(5,0,0);
        wall(2,2,0); wall(5,2,0);
        wall(2,4,0); wall(5,4,0);
        wall(2,6,1); wall(5,6,1);
        wall(4,0,1); wall(3,7,1);
        wall(0,7,1); wall(6,7,1);
        wall(4,4,1); wall(3,2,1);
        check_expect("both players used all 10 walls", walls1==0 && walls2==0);
        e0 = n_err;
        wall(1,4,1);
        check_expect("11th wall rejected", n_err==e0+1 && walls1==0 && turn==0);

        if (errors == 0) $display("ALL game_ctrl TESTS PASSED");
        else             $display("%0d game_ctrl TEST(S) FAILED", errors);
        $finish;
    end

    initial begin #20000000; $display("TIMEOUT"); $finish; end
endmodule
