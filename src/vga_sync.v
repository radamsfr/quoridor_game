`timescale 1ns / 1ps
// 640x480 @ 60 Hz VGA timing. Runs on the 100 MHz clock with a 25 MHz
// pixel enable (pix_en), so the whole design stays in one clock domain.
module vga_sync (
    input            clk,
    input            rst,
    output reg       pix_en,
    output reg [9:0] x, y,
    output           hsync, vsync,
    output           video_on
);
    localparam H_VIS = 640, H_FP = 16, H_SYNC = 96, H_BP = 48, H_TOT = 800;
    localparam V_VIS = 480, V_FP = 10, V_SYNC = 2,  V_BP = 33, V_TOT = 525;

    reg [1:0] div;
    always @(posedge clk) begin
        if (rst) begin
            div <= 2'd0; pix_en <= 1'b0;
            x <= 10'd0; y <= 10'd0;
        end else begin
            div    <= div + 2'd1;
            pix_en <= (div == 2'd3);
            if (pix_en) begin
                if (x == H_TOT - 1) begin
                    x <= 10'd0;
                    y <= (y == V_TOT - 1) ? 10'd0 : y + 10'd1;
                end else begin
                    x <= x + 10'd1;
                end
            end
        end
    end

    assign hsync    = ~((x >= H_VIS + H_FP) && (x < H_VIS + H_FP + H_SYNC));
    assign vsync    = ~((y >= V_VIS + V_FP) && (y < V_VIS + V_FP + V_SYNC));
    assign video_on = (x < H_VIS) && (y < V_VIS);
endmodule
