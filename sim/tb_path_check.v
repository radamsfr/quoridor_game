`timescale 1ns / 1ps

module tb_path_check;
    reg clk = 0;
    always #5 clk = ~clk;

    reg rst = 1;
    reg start = 0;
    reg [63:0] hw = 0, vw = 0;
    reg [3:0] p1r = 8, p1c = 4, p2r = 0, p2c = 4;
    wire busy, done, ok;

    integer passed = 0;
    integer failed = 0;
    integer cycles;

    path_check dut (
        .clk(clk), .rst(rst), .start(start),
        .hw(hw), .vw(vw),
        .p1r(p1r), .p1c(p1c), .p2r(p2r), .p2c(p2c),
        .busy(busy), .done(done), .ok(ok)
    );

    // Apply reset and begin a completely new search for each test.
    task run_case;
        input [8*80-1:0] name;
        input expected_ok;
        reg finished;
        begin
            @(negedge clk);
            rst = 1;
            start = 0;
            @(negedge clk);
            rst = 0;
            start = 1;
            @(negedge clk);
            start = 0;

            if (busy !== 1'b1) begin
                $display("FAIL: %0s (busy not asserted)", name);
                failed = failed + 1;
            end

            finished = 0;
            cycles = 0;
            while (!finished && cycles < 100) begin
                @(posedge clk);
                #1;
                cycles = cycles + 1;
                if (done === 1'b1)
                    finished = 1;
            end

            if (!finished) begin
                $display("FAIL: %0s (timed out after 100 cycles)", name);
                failed = failed + 1;
            end else if (ok !== expected_ok || busy !== 1'b0) begin
                $display("FAIL: %0s (expected ok=%b, got ok=%b, busy=%b)",
                         name, expected_ok, ok, busy);
                failed = failed + 1;
            end else begin
                $display("PASS: %0s (ok=%b, cycles=%0d)", name, ok, cycles);
                passed = passed + 1;
            end

            // The done output is documented as a single-cycle pulse.
            @(posedge clk);
            #1;
            if (done !== 1'b0) begin
                $display("FAIL: %0s (done remained high)", name);
                failed = failed + 1;
            end
        end
    endtask

    initial begin
        // Defaults: P1 starts at bottom (goal row 0),
        // P2 starts at top (goal row 8).
        hw = 0; vw = 0;
        p1r = 8; p1c = 4;
        p2r = 0; p2c = 4;
        run_case("empty board", 1'b1);

        // Single horizontal wall blocks the direct route but not detours.
        hw[4*8+3] = 1;
        run_case("single wall permits detour", 1'b1);

        // One player already on its goal row.
        hw = 0; vw = 0;
        p1r = 0; p1c = 4;
        run_case("P1 already on goal", 1'b1);

        // Form a valid wall ring around the 2x2 cells at rows 3..4,
        // columns 3..4. No wall anchors overlap or intersect.
        hw = 0; vw = 0;
        hw[2*8+3] = 1; // above the 2x2 region
        hw[4*8+3] = 1; // below the region
        vw[3*8+2] = 1; // left of region
        vw[3*8+4] = 1; // right of region

        p1r = 3; p1c = 3; // P1 trapped, cannot reach row 0
        p2r = 0; p2c = 4;
        run_case("P1 enclosed by walls", 1'b0);

        // Same enclosure, now P2 is the player without a path.
        p1r = 8; p1c = 4;
        p2r = 3; p2c = 3; // P2 trapped, cannot reach row 8
        run_case("P2 enclosed by walls", 1'b0);

        // If neither player can get to its goal, reject as well.
        p1r = 3; p1c = 3;
        p2r = 3; p2c = 4;
        run_case("both players enclosed", 1'b0);

        // Clear walls to make sure the checker is reusable.
        hw = 0; vw = 0;
        p1r = 8; p1c = 0;
        p2r = 0; p2c = 8;
        run_case("reset walls and corner starts", 1'b1);

        $display("\nResults: %0d passed, %0d failed", passed, failed);
        if (failed != 0)
            $fatal(1, "path_check tests failed");
        $display("ALL path_check TESTS PASSED");
        $finish;
    end
endmodule
