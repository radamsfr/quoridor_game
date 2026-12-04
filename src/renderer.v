`timescale 1ns / 1ps
// Draws the Quoridor board on a 640x480 VGA screen.
// Board: 9x9 cells of 40 px with 10 px wall grooves, top-left at (100,20).
// Left panel = P1 (red): turn light + remaining walls. Right panel = P2 (blue).
// Three pixel-enable pipeline stages: geometry, draw flags, color.
// HSync/VSync and video_on travel through the same pipeline as RGB.
module renderer (
    input             clk,
    input             pix_en,
    input      [9:0]  x, y,
    input             video_on, hsync_in, vsync_in,
    // game state
    input      [3:0]  p1r, p1c, p2r, p2c,
    input      [63:0] hw, vw,
    input      [3:0]  walls1, walls2,
    input             turn,
    input      [3:0]  cur_r, cur_c,
    input      [1:0]  winner,
    input      [80:0] legal,
    input             mode_wall, orient_v, wall_ok_basic,
    input             err_flash,
    output reg [11:0] rgb,          // {R[3:0], G[3:0], B[3:0]}
    output reg        hsync, vsync
);
    localparam X0 = 100, Y0 = 20, PER = 50, CELL = 40, BOARD = 440;

    // ---- colors ----
    localparam [11:0] C_BG      = 12'h112, C_BG_ERR  = 12'h500,
                      C_BG_W1   = 12'h411, C_BG_W2   = 12'h114,
                      C_CELL    = 12'hDB8, C_GOAL1   = 12'hEA9, C_GOAL2 = 12'hABD,
                      C_LEGAL   = 12'h9D8, C_GROOVE  = 12'h532,
                      C_WALL    = 12'hFD3, C_PRE_OK  = 12'h5F5, C_PRE_BAD = 12'hF33,
                      C_P1      = 12'hE22, C_P1_EDGE = 12'h800,
                      C_P2      = 12'h37F, C_P2_EDGE = 12'h025,
                      C_CURSOR  = 12'hFF0,
                      C_P1_ON   = 12'hF44, C_P1_OFF  = 12'h411,
                      C_P2_ON   = 12'h48F, C_P2_OFF  = 12'h114;

    // q = floor(v / 50) for v in 0..449, without a divider
    function [3:0] div50;
        input [9:0] v;
        begin
            div50 = (v >= 50) + (v >= 100) + (v >= 150) + (v >= 200)
                  + (v >= 250) + (v >= 300) + (v >= 350) + (v >= 400);
        end
    endfunction

    // ---------------- stage 1: geometry ----------------
    wire [9:0] bx = x - X0;
    wire [9:0] by = y - Y0;
    wire       inb_w = (x >= X0) && (x < X0 + BOARD) && (y >= Y0) && (y < Y0 + BOARD);
    wire [3:0] qx_w = div50(bx);
    wire [3:0] qy_w = div50(by);

    reg        s1_on, s1_hs, s1_vs, s1_inb;
    reg  [9:0] s1_x, s1_y;
    reg  [3:0] qx, qy;
    reg  [5:0] rx, ry;

    always @(posedge clk) begin
        if (pix_en) begin
            s1_on  <= video_on;
            s1_hs  <= hsync_in;
            s1_vs  <= vsync_in;
            s1_x   <= x;
            s1_y   <= y;
            s1_inb <= inb_w;
            qx     <= qx_w;
            qy     <= qy_w;
            rx     <= bx - qx_w * PER;
            ry     <= by - qy_w * PER;
        end
    end

    // ---------------- stage 2: color ----------------
    wire in_cell = (rx < CELL) && (ry < CELL);
    wire hgap    = (rx < CELL) && (ry >= CELL);   // groove below a cell
    wire vgap    = (rx >= CELL) && (ry < CELL);   // groove right of a cell
    wire xgap    = (rx >= CELL) && (ry >= CELL);  // groove crossing

    wire [6:0] slot   = qy * 4'd8 + qx;            // wall slot index (valid when qx,qy <= 7)
    wire [6:0] cell_i = qy * 4'd9 + qx;

    // walls already on the board (a groove is covered by the wall in its own
    // slot or by the neighbouring slot's wall, which is 2 cells long)
    wire wall_h = hgap && ((qx <= 7 && hw[slot]) || (qx >= 1 && hw[slot - 7'd1]));
    wire wall_v = vgap && ((qy <= 7 && vw[slot]) || (qy >= 1 && vw[slot - 7'd8]));
    wire wall_x = xgap && (hw[slot] || vw[slot]);
    wire wall_here = wall_h || wall_v || wall_x;

    // previewed wall at the cursor slot
    wire [3:0] wr = (cur_r > 7) ? 4'd7 : cur_r;
    wire [3:0] wc = (cur_c > 7) ? 4'd7 : cur_c;
    wire pre_h = !orient_v && (
                    (hgap && qy == wr && (qx == wc || qx == wc + 1)) ||
                    (xgap && qy == wr && qx == wc));
    wire pre_v =  orient_v && (
                    (vgap && qx == wc && (qy == wr || qy == wr + 1)) ||
                    (xgap && qy == wr && qx == wc));
    wire playing  = (winner == 2'd0);
    wire show_pre = playing && mode_wall && (pre_h || pre_v);

    // pawns: circle of radius 14 centred in the cell, 2 px darker edge
    wire signed [6:0] dx = $signed({1'b0, rx}) - 7'sd20;
    wire signed [6:0] dy = $signed({1'b0, ry}) - 7'sd20;
    wire [9:0] d2 = dx * dx + dy * dy;
    wire in_disc = in_cell && (d2 < 10'd196);
    wire in_edge = d2 >= 10'd144;
    wire on_p1 = (qy == p1r) && (qx == p1c);
    wire on_p2 = (qy == p2r) && (qx == p2c);

    wire on_cursor = playing && !mode_wall && in_cell && (qy == cur_r) && (qx == cur_c)
                     && (rx < 3 || rx > CELL - 4 || ry < 3 || ry > CELL - 4);
    wire show_legal = playing && !mode_wall && in_cell && legal[cell_i];

    // side panels: header light (y 20..59) and one bar per remaining wall
    wire [9:0] py   = s1_y - 10'd100;
    wire [4:0] bar_k = py[8:5];                 // (y-100) / 32
    wire in_bars    = (s1_y >= 100) && (s1_y < 420) && (py[4:0] < 5'd12);
    wire in_hdr     = (s1_y >= 20) && (s1_y < 60);
    wire left_pan   = (s1_x >= 20)  && (s1_x < 80);
    wire right_pan  = (s1_x >= 560) && (s1_x < 620);

    // ---------------- stage 2: register drawing decisions ----------------
    // This stage deliberately captures the result of legal[cell_i], which
    // depends on the active player and can have a long/high-fanout path.
    // Stage 3 only chooses a color from these registered decisions.
    reg        s2_on, s2_hs, s2_vs;
    reg        s2_inb, s2_incell;
    reg        s2_left_pan, s2_right_pan, s2_in_hdr;
    reg        s2_bar1, s2_bar2, s2_hdr_p1_on, s2_hdr_p2_on;
    reg        s2_wall_here, s2_show_pre, s2_pre_ok;
    reg        s2_show_legal, s2_p1, s2_p2, s2_edge;
    reg        s2_cursor, s2_cursor_err;
    reg [11:0] s2_bg_color, s2_cell_color;

    always @(posedge clk) begin
        if (pix_en) begin
            s2_on           <= s1_on;
            s2_hs           <= s1_hs;
            s2_vs           <= s1_vs;
            s2_inb          <= s1_inb;
            s2_incell       <= in_cell;
            s2_left_pan     <= left_pan;
            s2_right_pan    <= right_pan;
            s2_in_hdr       <= in_hdr;
            s2_bar1         <= in_bars && bar_k < walls1;
            s2_bar2         <= in_bars && bar_k < walls2;
            s2_hdr_p1_on    <= !turn || winner == 2'd1;
            s2_hdr_p2_on    <=  turn || winner == 2'd2;
            s2_wall_here    <= wall_here;
            s2_show_pre     <= show_pre;
            s2_pre_ok       <= wall_ok_basic && !err_flash;
            s2_show_legal   <= show_legal;
            s2_p1           <= in_disc && on_p1;
            s2_p2           <= in_disc && on_p2;
            s2_edge         <= in_edge;
            s2_cursor       <= on_cursor;
            s2_cursor_err   <= err_flash;
            s2_bg_color     <= winner == 2'd1 ? C_BG_W1 :
                               winner == 2'd2 ? C_BG_W2 :
                               err_flash ? C_BG_ERR : C_BG;
            s2_cell_color   <= qy == 0 ? C_GOAL1 :
                               qy == 8 ? C_GOAL2 : C_CELL;
        end
    end

    // ---------------- stage 3: short color priority mux ----------------
    reg [11:0] color;
    always @(*) begin
        color = s2_bg_color;
        if (s2_inb) begin
            if (s2_incell) begin
                color = s2_cell_color;
                if (s2_show_legal) color = C_LEGAL;
                if (s2_p1)         color = s2_edge ? C_P1_EDGE : C_P1;
                if (s2_p2)         color = s2_edge ? C_P2_EDGE : C_P2;
                if (s2_cursor)     color = s2_cursor_err ? C_PRE_BAD : C_CURSOR;
            end else begin
                color = s2_wall_here ? C_WALL : C_GROOVE;
                if (s2_show_pre)   color = s2_pre_ok ? C_PRE_OK : C_PRE_BAD;
            end
        end else if (s2_left_pan) begin
            if (s2_in_hdr)
                color = s2_hdr_p1_on ? C_P1_ON : C_P1_OFF;
            else if (s2_bar1)
                color = C_P1;
        end else if (s2_right_pan) begin
            if (s2_in_hdr)
                color = s2_hdr_p2_on ? C_P2_ON : C_P2_OFF;
            else if (s2_bar2)
                color = C_P2;
        end
    end

    always @(posedge clk) begin
        if (pix_en) begin
            rgb   <= s2_on ? color : 12'h000;
            hsync <= s2_hs;
            vsync <= s2_vs;
        end
    end
endmodule
