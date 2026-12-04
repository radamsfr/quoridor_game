
module quoridor_top (
    input  wire CLK100MHZ,

    output wire Hsync,
    output wire Vsync,
    output wire [3:0] vgaRed,
    output wire [3:0] vgaGreen,
    output wire [3:0] vgaBlue
);

    wire [9:0] pixel_x;
    wire [9:0] pixel_y;
    wire video_on;

    // VGA timing generator
    vga_sync vga (
        .clk(CLK100MHZ),
        .reset(1'b0),

        .pixel_x(pixel_x),
        .pixel_y(pixel_y),

        .hsync(Hsync),
        .vsync(Vsync),
        .video_on(video_on)
    );

    // Draw Quoridor board
    board_renderer renderer (
        .pixel_x(pixel_x),
        .pixel_y(pixel_y),
        .video_on(video_on),

        .red(vgaRed),
        .green(vgaGreen),
        .blue(vgaBlue)
    );

endmodule
