
module board_renderer (
    input  wire [9:0] pixel_x,
    input  wire [9:0] pixel_y,
    input  wire video_on,

    output reg [3:0] red,
    output reg [3:0] green,
    output reg [3:0] blue
);

    localparam BOARD_X = 140;
    localparam BOARD_Y = 60;
    localparam CELL_SIZE = 40;
    localparam BOARD_SIZE = 360;

    wire inside_board =
        (pixel_x >= BOARD_X) &&
        (pixel_x < BOARD_X + BOARD_SIZE) &&
        (pixel_y >= BOARD_Y) &&
        (pixel_y < BOARD_Y + BOARD_SIZE);

    wire [9:0] local_x = pixel_x - BOARD_X;
    wire [9:0] local_y = pixel_y - BOARD_Y;

    wire [3:0] col = local_x / CELL_SIZE;
    wire [3:0] row = local_y / CELL_SIZE;

    wire [5:0] cell_x = local_x % CELL_SIZE;
    wire [5:0] cell_y = local_y % CELL_SIZE;

    // Draw thin lines between cells
    wire grid_line =
        (cell_x < 2) || (cell_y < 2);

    // Pawns at starting positions
    wire player1 =
        (row == 0) && (col == 4) &&
        (cell_x >= 10) && (cell_x < 30) &&
        (cell_y >= 10) && (cell_y < 30);

    wire player2 =
        (row == 8) && (col == 4) &&
        (cell_x >= 10) && (cell_x < 30) &&
        (cell_y >= 10) && (cell_y < 30);

    always @(*) begin
        red   = 4'h0;
        green = 4'h0;
        blue  = 4'h0;

        if (video_on) begin

            // Dark blue background
            red   = 4'h1;
            green = 4'h2;
            blue  = 4'h3;

            if (inside_board) begin

                // Light-colored tiles
                red   = 4'hC;
                green = 4'hD;
                blue  = 4'hD;

                if (grid_line) begin
                    red   = 4'h3;
                    green = 4'h4;
                    blue  = 4'h5;
                end

                // Player 1: blue
                if (player1) begin
                    red   = 4'h1;
                    green = 4'h7;
                    blue  = 4'hF;
                end

                // Player 2: red
                if (player2) begin
                    red   = 4'hF;
                    green = 4'h3;
                    blue  = 4'h2;
                end
            end
        end
    end

endmodule
