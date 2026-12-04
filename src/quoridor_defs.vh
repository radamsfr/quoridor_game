// Shared board helpers for Quoridor.
// Board: 9x9 cells, row 0 at the top. Cell index = r*9 + c.
// Walls: 8x8 slots, slot index = r*8 + c.
//   hw[slot] = horizontal wall under cells (r,c) and (r,c+1):
//              blocks moves between rows r and r+1 in columns c and c+1.
//   vw[slot] = vertical wall right of cells (r,c) and (r+1,c):
//              blocks moves between columns c and c+1 in rows r and r+1.
// Directions: 0 = up, 1 = down, 2 = left, 3 = right.

// Is the step between (r,c) and (r+1,c) blocked? (r in 0..7, c in 0..8)
function blk_down;
    input [63:0] hw;
    input integer r, c;
    begin
        blk_down = ((c <= 7) && hw[r*8 + c]) || ((c >= 1) && hw[r*8 + c - 1]);
    end
endfunction

// Is the step between (r,c) and (r,c+1) blocked? (r in 0..8, c in 0..7)
function blk_right;
    input [63:0] vw;
    input integer r, c;
    begin
        blk_right = ((r <= 7) && vw[r*8 + c]) || ((r >= 1) && vw[(r-1)*8 + c]);
    end
endfunction

// Can a pawn step one cell from (r,c) in direction d (board edge and walls only)?
function can_step;
    input [63:0] hw, vw;
    input integer r, c, d;
    begin
        case (d)
            0: can_step = (r > 0) && !blk_down(hw, r - 1, c);
            1: can_step = (r < 8) && !blk_down(hw, r, c);
            2: can_step = (c > 0) && !blk_right(vw, r, c - 1);
            default: can_step = (c < 8) && !blk_right(vw, r, c);
        endcase
    end
endfunction

function integer dr;
    input integer d;
    begin
        dr = (d == 0) ? -1 : (d == 1) ? 1 : 0;
    end
endfunction

function integer dc;
    input integer d;
    begin
        dc = (d == 2) ? -1 : (d == 3) ? 1 : 0;
    end
endfunction
