`timescale 1ns / 1ps
// Quoridor for the Basys 3 (Artix-7, 100 MHz) with a VGA monitor.
//
// Controls
//   btnU/btnD/btnL/btnR  move the cursor
//   btnC                 confirm: move pawn / place wall / new game after a win
//   sw[0]                0 = move pawn, 1 = place wall
//   sw[1]                wall orientation: 0 = horizontal, 1 = vertical
//   sw[15]               reset (hold up to clear the game)
// Outputs
//   VGA                  board, pawns, walls, cursor, legal moves, wall counts
//   7-segment            walls left: P1 (left pair), P2 (right pair); "-P1-"/"-P2-" on a win
//   led[0] / led[15]     P1 / P2 to move
//   led[7:1]             flash on an illegal move or wall
module quoridor_top #(
    parameter integer DEBOUNCE_N = 1000000,   // 10 ms
    parameter integer ERR_TICKS  = 30000000   // 0.3 s error flash
) (
    input         clk,
    input         btnU, btnD, btnL, btnR, btnC,
    input  [15:0] sw,
    output [15:0] led,
    output [6:0]  seg,
    output        dp,
    output [3:0]  an,
    output [3:0]  vgaRed, vgaGreen, vgaBlue,
    output        Hsync, Vsync
);
    // ---------------- reset & switches (synchronized) ----------------
    reg [1:0] rst_s = 2'b11, m_s = 2'b00, o_s = 2'b00;
    always @(posedge clk) begin
        rst_s <= {rst_s[0], sw[15]};
        m_s   <= {m_s[0], sw[0]};
        o_s   <= {o_s[0], sw[1]};
    end
    reg [3:0] por = 4'hF;                       // power-on reset
    always @(posedge clk) if (por != 0) por <= por - 1'b1;
    wire rst       = rst_s[1] | (por != 0);
    wire mode_wall = m_s[1];
    wire orient_v  = o_s[1];

    // ---------------- buttons ----------------
    wire bu, bd, bl, br, bc;
    debounce #(.N(DEBOUNCE_N)) db_u (.clk(clk), .btn(btnU), .pulse(bu));
    debounce #(.N(DEBOUNCE_N)) db_d (.clk(clk), .btn(btnD), .pulse(bd));
    debounce #(.N(DEBOUNCE_N)) db_l (.clk(clk), .btn(btnL), .pulse(bl));
    debounce #(.N(DEBOUNCE_N)) db_r (.clk(clk), .btn(btnR), .pulse(br));
    debounce #(.N(DEBOUNCE_N)) db_c (.clk(clk), .btn(btnC), .pulse(bc));

    // ---------------- game ----------------
    wire [3:0]  p1r, p1c, p2r, p2c, walls1, walls2, cur_r, cur_c;
    wire [63:0] hw, vw;
    wire        turn, err_p, checking, wall_ok_basic;
    wire [1:0]  winner;
    wire [80:0] legal;
    reg [80:0] legal_display;

    always @(posedge clk) begin
        if (rst)
            legal_display <= 81'b0;
        else
            legal_display <= legal;
    end

    game_ctrl u_game (
        .clk(clk), .rst(rst),
        .btn_u_p(bu), .btn_d_p(bd), .btn_l_p(bl), .btn_r_p(br), .btn_c_p(bc),
        .mode_wall(mode_wall), .orient_v(orient_v),
        .p1r(p1r), .p1c(p1c), .p2r(p2r), .p2c(p2c),
        .hw(hw), .vw(vw), .walls1(walls1), .walls2(walls2),
        .turn(turn), .cur_r(cur_r), .cur_c(cur_c), .winner(winner),
        .err_p(err_p), .checking(checking), .legal(legal),
        .wall_ok_basic(wall_ok_basic)
    );

    // stretch the 1-cycle error pulse into a visible flash
    reg [$clog2(ERR_TICKS+1)-1:0] err_cnt = 0;
    always @(posedge clk) begin
        if (rst)             err_cnt <= 0;
        else if (err_p)      err_cnt <= ERR_TICKS;
        else if (err_cnt != 0) err_cnt <= err_cnt - 1'b1;
    end
    wire err_flash = (err_cnt != 0);

    // ---------------- VGA ----------------
    wire       pix_en, hs_raw, vs_raw, video_on;
    wire [9:0] x, y;
    vga_sync u_sync (
        .clk(clk), .rst(rst), .pix_en(pix_en), .x(x), .y(y),
        .hsync(hs_raw), .vsync(vs_raw), .video_on(video_on)
    );

    wire [11:0] rgb;
    renderer u_draw (
        .clk(clk), .pix_en(pix_en), .x(x), .y(y),
        .video_on(video_on), .hsync_in(hs_raw), .vsync_in(vs_raw),
        .p1r(p1r), .p1c(p1c), .p2r(p2r), .p2c(p2c),
        .hw(hw), .vw(vw), .walls1(walls1), .walls2(walls2),
        .turn(turn), .cur_r(cur_r), .cur_c(cur_c), .winner(winner),
        .legal(legal_display), .mode_wall(mode_wall), .orient_v(orient_v),
        .wall_ok_basic(wall_ok_basic), .err_flash(err_flash),
        .rgb(rgb), .hsync(Hsync), .vsync(Vsync)
    );
    assign vgaRed   = rgb[11:8];
    assign vgaGreen = rgb[7:4];
    assign vgaBlue  = rgb[3:0];

    // ---------------- 7-segment & LEDs ----------------
    seg7 u_seg (
        .clk(clk), .rst(rst), .walls1(walls1), .walls2(walls2),
        .turn(turn), .winner(winner), .seg(seg), .dp(dp), .an(an)
    );

    assign led[0]    = (winner == 2'd0) ? !turn : (winner == 2'd1);
    assign led[15]   = (winner == 2'd0) ?  turn : (winner == 2'd2);
    assign led[7:1]  = {7{err_flash}};
    assign led[14:8] = 7'b0;
endmodule
