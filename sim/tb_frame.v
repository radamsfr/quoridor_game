`timescale 1ns / 1ps
// Full-system test: drives the real buttons/switches of quoridor_top
// (short debounce for simulation), plays a few turns, then dumps complete
// VGA frames to text files (one 12-bit hex pixel per line, 640x480).
// Convert with:  python3 sim/frame_to_png.py frame_move.txt frame_move.png
// Also checks the VGA sync timing (800 pixels/line, 525 lines/frame).
module tb_frame;
    reg clk = 0;
    reg btnU = 0, btnD = 0, btnL = 0, btnR = 0, btnC = 0;
    reg [15:0] sw = 16'h8000;          // start with reset switch up
    wire [15:0] led;
    wire [6:0]  seg;
    wire        dp, Hsync, Vsync;
    wire [3:0]  an, vgaRed, vgaGreen, vgaBlue;

    quoridor_top #(.DEBOUNCE_N(4), .ERR_TICKS(1000)) dut (
        .clk(clk), .btnU(btnU), .btnD(btnD), .btnL(btnL), .btnR(btnR), .btnC(btnC),
        .sw(sw), .led(led), .seg(seg), .dp(dp), .an(an),
        .vgaRed(vgaRed), .vgaGreen(vgaGreen), .vgaBlue(vgaBlue),
        .Hsync(Hsync), .Vsync(Vsync)
    );

    always #5 clk = ~clk;   // 100 MHz

    // ---------------- button helpers ----------------
    task press_u; begin btnU = 1; repeat (12) @(negedge clk); btnU = 0; repeat (12) @(negedge clk); end endtask
    task press_d; begin btnD = 1; repeat (12) @(negedge clk); btnD = 0; repeat (12) @(negedge clk); end endtask
    task press_l; begin btnL = 1; repeat (12) @(negedge clk); btnL = 0; repeat (12) @(negedge clk); end endtask
    task press_r; begin btnR = 1; repeat (12) @(negedge clk); btnR = 0; repeat (12) @(negedge clk); end endtask
    task press_c; begin btnC = 1; repeat (12) @(negedge clk); btnC = 0; repeat (200) @(negedge clk); end endtask

    task goto;
        input integer r, c;
        begin
            while (dut.cur_r > r) press_u;
            while (dut.cur_r < r) press_d;
            while (dut.cur_c > c) press_l;
            while (dut.cur_c < c) press_r;
        end
    endtask
    task move;   input integer r, c;
        begin sw[0] = 0; repeat (5) @(negedge clk); goto(r, c); press_c; end endtask
    task wall;   input integer r, c, v;
        begin sw[0] = 1; sw[1] = v; repeat (5) @(negedge clk); goto(r, c); press_c; sw[0] = 0; end endtask

    // ---------------- frame capture ----------------
    integer fd = 0, npix = 0;
    reg capturing = 0;
    always @(posedge clk) begin
        if (capturing && dut.u_draw.pix_en && dut.u_draw.s1_on) begin
            $fwrite(fd, "%03h\n", dut.u_draw.color);
            npix = npix + 1;
        end
    end

    task capture;
        input [8*32-1:0] fname;
        begin
            // wait for the start of a frame: pixel (0,0) entering stage 2
            @(posedge clk);
            while (!(dut.u_draw.pix_en && dut.u_draw.s1_x == 0 && dut.u_draw.s1_y == 0 && dut.u_draw.s1_on))
                @(posedge clk);
            fd = $fopen(fname, "w");
            npix = 0;
            capturing = 1;
            #1;
            // the always block above already sampled pixel (0,0)? sample it explicitly
            while (npix < 640*480) @(posedge clk);
            capturing = 0;
            $fclose(fd);
            $display("captured %0d pixels to %0s", npix, fname);
        end
    endtask

    // ---------------- sync timing check ----------------
    integer pe = 0, last_h = 0, hper = 0, lines = 0, vlines = 0;
    reg hs_d = 1, vs_d = 1;
    always @(posedge clk) if (dut.pix_en) begin
        pe = pe + 1;
        if (hs_d && !Hsync) begin hper = pe - last_h; last_h = pe; lines = lines + 1; end
        if (vs_d && !Vsync) begin vlines = lines; lines = 0; end
        hs_d = Hsync; vs_d = Vsync;
    end

    initial begin
        repeat (20) @(negedge clk);
        sw[15] = 0;                       // release reset
        repeat (20) @(negedge clk);

        // a few turns
        move(7, 4);          // P1
        move(1, 4);          // P2
        wall(5, 3, 0);       // P1: horizontal wall above (6,3),(6,4)
        wall(6, 5, 1);       // P2: vertical wall right of (6,5),(7,5)
        move(6, 4);          // P1
        wall(1, 4, 0);       // P2: horizontal wall under (1,4),(1,5)
        $display("state: P1=(%0d,%0d) P2=(%0d,%0d) walls %0d/%0d turn=%0d",
                 dut.p1r, dut.p1c, dut.p2r, dut.p2c, dut.walls1, dut.walls2, dut.turn);

        // P1 to move, move mode: cursor on own pawn, legal cells highlighted
        sw[0] = 0; repeat (5) @(negedge clk);
        capture("frame_move.txt");

        // wall mode, vertical preview at slot (4,2)
        sw[0] = 1; sw[1] = 1; repeat (5) @(negedge clk);
        goto(4, 2);
        capture("frame_wall.txt");

        // a wall preview that is illegal (crosses the H wall at (5,3))
        sw[1] = 1; goto(5, 3);
        capture("frame_wall_bad.txt");

        $display("sync: %0d pixel clocks per line, %0d lines per frame (expect 800, 525)", hper, vlines);
        $display("7-seg an=%b seg=%b, led0=%b led15=%b", an, seg, led[0], led[15]);
        $finish;
    end
endmodule
