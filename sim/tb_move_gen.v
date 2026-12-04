// Unit test for move_gen: straight moves, walls, jumps, diagonal side steps.
module tb_move_gen;
    reg  [3:0]  prow, pcol, orow, ocol;
    reg  [63:0] hw, vw;
    wire [80:0] legal;
    integer errors = 0;

    move_gen dut (.prow(prow), .pcol(pcol), .orow(orow), .ocol(ocol), .hw(hw), .vw(vw), .legal(legal));

    function [80:0] sq;
        input integer r, c;
        begin
            sq = 81'b1 << (r*9 + c);
        end
    endfunction

    task check;
        input [255:0] name;
        input [80:0]  expected;
        integer i;
        begin
            #1;
            if (legal !== expected) begin
                errors = errors + 1;
                $display("FAIL %0s", name);
                for (i = 0; i < 81; i = i + 1)
                    if (legal[i] !== expected[i])
                        $display("     cell (%0d,%0d): got %b expected %b", i/9, i%9, legal[i], expected[i]);
            end else
                $display("pass %0s", name);
        end
    endtask

    initial begin
        // 1. Start position, P1 to move
        prow=8; pcol=4; orow=0; ocol=4; hw=0; vw=0;
        check("start position", sq(7,4)|sq(8,3)|sq(8,5));

        // 2. Opponent directly ahead -> straight jump
        prow=4; pcol=4; orow=3; ocol=4; hw=0; vw=0;
        check("straight jump", sq(2,4)|sq(5,4)|sq(4,3)|sq(4,5));

        // 3. Wall behind opponent -> both diagonals
        hw = 64'b1 << (2*8+4);          // H wall under (2,4),(2,5)
        check("wall behind -> diagonals", sq(3,3)|sq(3,5)|sq(5,4)|sq(4,3)|sq(4,5));

        // 4. Same, plus a vertical wall closing the right diagonal (and P's right move)
        vw = 64'b1 << (3*8+4);          // V wall right of (3,4),(4,4)
        check("one diagonal walled", sq(3,3)|sq(5,4)|sq(4,3));

        // 5. Board edge behind opponent -> diagonals
        prow=1; pcol=4; orow=0; ocol=4; hw=0; vw=0;
        check("edge behind -> diagonals", sq(0,3)|sq(0,5)|sq(2,4)|sq(1,3)|sq(1,5));

        // 6. Wall directly in front blocks the step (wall slot (7,3) covers cols 3 and 4)
        prow=8; pcol=4; orow=0; ocol=4; hw = 64'b1 << (7*8+3); vw=0;
        check("wall blocks step", sq(8,3)|sq(8,5));

        // 7. Corner
        prow=0; pcol=0; orow=8; ocol=8; hw=0; vw=0;
        check("corner", sq(1,0)|sq(0,1));

        // 8. Opponent to the left, wall behind it -> up/down diagonals
        prow=4; pcol=4; orow=4; ocol=3; hw=0; vw = 64'b1 << (4*8+2);   // V wall right of (4,2),(5,2)
        check("side jump -> vertical diagonals",
              sq(3,3)|sq(5,3)|sq(3,4)|sq(5,4)|sq(4,5));

        // 9. Opponent at edge, wall also on one diagonal side
        prow=4; pcol=1; orow=4; ocol=0; hw = 64'b1 << (3*8+0); vw=0;  // H wall above (4,0),(4,1)
        check("edge + wall on one diagonal", sq(5,0)|sq(5,1)|sq(4,2));

        if (errors == 0) $display("ALL move_gen TESTS PASSED");
        else             $display("%0d move_gen TEST(S) FAILED", errors);
        $finish;
    end
endmodule
