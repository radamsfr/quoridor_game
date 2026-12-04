`timescale 1ns / 1ps
// Basys 3 4-digit 7-segment display (segments and anodes active low).
// During play:  [P1 walls, 2 digits][P2 walls, 2 digits]; the decimal point
//               lights on the side of the player to move.
// After a win:  "-P1-" or "-P2-".
module seg7 (
    input            clk,
    input            rst,
    input      [3:0] walls1, walls2,
    input            turn,
    input      [1:0] winner,
    output reg [6:0] seg,   // seg[0] = CA ... seg[6] = CG
    output reg       dp,
    output reg [3:0] an
);
    localparam G_BLANK = 5'd16, G_DASH = 5'd17, G_P = 5'd18;

    reg [17:0] refresh;      // ~380 Hz per digit at 100 MHz
    always @(posedge clk) refresh <= rst ? 18'd0 : refresh + 18'd1;
    wire [1:0] sel = refresh[17:16];

    // glyph per digit position (3 = leftmost)
    reg [4:0] g;
    always @(*) begin
        if (winner != 2'd0) begin
            case (sel)
                2'd3: g = G_DASH;
                2'd2: g = G_P;
                2'd1: g = {3'b0, winner};
                default: g = G_DASH;
            endcase
        end else begin
            case (sel)
                2'd3: g = (walls1 >= 10) ? 5'd1 : G_BLANK;
                2'd2: g = (walls1 >= 10) ? {1'b0, walls1 - 4'd10} : {1'b0, walls1};
                2'd1: g = (walls2 >= 10) ? 5'd1 : G_BLANK;
                default: g = (walls2 >= 10) ? {1'b0, walls2 - 4'd10} : {1'b0, walls2};
            endcase
        end
    end

    // active-high pattern {g,f,e,d,c,b,a}
    reg [6:0] pat;
    always @(*) begin
        case (g)
            5'd0: pat = 7'b0111111;  5'd1: pat = 7'b0000110;
            5'd2: pat = 7'b1011011;  5'd3: pat = 7'b1001111;
            5'd4: pat = 7'b1100110;  5'd5: pat = 7'b1101101;
            5'd6: pat = 7'b1111101;  5'd7: pat = 7'b0000111;
            5'd8: pat = 7'b1111111;  5'd9: pat = 7'b1101111;
            G_DASH: pat = 7'b1000000;
            G_P:    pat = 7'b1110011;
            default: pat = 7'b0000000;
        endcase
    end

    always @(posedge clk) begin
        seg <= ~pat;
        an  <= ~(4'b0001 << sel);
        // DP after the P1 pair (digit 2) when P1 moves, after the P2 pair (digit 0) when P2 moves
        dp  <= ~((winner == 2'd0) && ((sel == 2'd2 && !turn) || (sel == 2'd0 && turn)));
    end
endmodule
