# Quoridor on the Basys 3 (CS M152A Final Project)
*Ryu Adams, David Zhang*

Two-player Quoridor in Verilog for the Digilent Basys 3 (Artix-7 XC7A35T, 100 MHz), drawn on a VGA monitor.

![Screens from simulation](docs/screens.png)

*Left: P1 to move, legal moves in green, cursor in yellow. Middle: wall mode, legal wall preview (green). Right: illegal wall preview (red, it would cross an existing wall).*

## Rules implemented

- 9x9 board. P1 (red) starts bottom-centre and wins by reaching the top row; P2 (blue) starts top-centre and wins by reaching the bottom row.
- On a turn a player either moves their pawn one cell or places one wall. Each player has 10 walls.
- Pawns cannot pass through walls. If the opponent is directly adjacent, you jump straight over it; if a wall or the board edge is behind the opponent, you may step diagonally to either side of it instead.
- Walls are 2 cells long, cannot overlap or cross another wall, and **may not completely cut off either player from their goal row** (checked in hardware by a flood fill).

## Controls

| Input | Action |
| --- | --- |
| btnU / btnD / btnL / btnR | Move the cursor |
| btnC | Confirm: move pawn / place wall / start a new game after a win |
| sw[0] | 0 = move pawn, 1 = place wall |
| sw[1] | Wall orientation: 0 = horizontal, 1 = vertical |
| sw[15] | Reset (flip up and down to clear the game) |

| Output | Meaning |
| --- | --- |
| VGA | Board, pawns, walls, cursor, legal moves (green), wall preview (green = OK, red = not allowed). Side panels: lit square = whose turn, bars = walls left (P1 left, P2 right). Background turns red-tinted briefly on an illegal action, and red/blue after a win. |
| 7-segment | Walls left: P1 on the left pair, P2 on the right pair; the decimal point marks whose turn it is. Shows `-P1-` or `-P2-` after a win. |
| led[0] / led[15] | P1 / P2 to move (or the winner) |
| led[7:1] | Flash on an illegal move or wall |

In wall mode, the cursor picks a wall *slot*: a horizontal wall at slot (r, c) lies under cells (r, c) and (r, c+1); a vertical wall at slot (r, c) lies to the right of cells (r, c) and (r+1, c).

## Building in Vivado

1. Create an RTL project for part **xc7a35tcpg236-1** (Basys 3).
2. Add every file in `src/` as design sources, **including `quoridor_defs.vh`** (it is `include`d by `move_gen.v`).
3. Add `constraints/Basys3_quoridor.xdc` as a constraint file. Compare the pins with your course's Basys 3 master XDC if anything doesn't respond.
4. Set `quoridor_top` as the top module, then Generate Bitstream and program the board.
5. Plug a monitor into the VGA port; the game starts with P1 to move.

## Files

| File | Purpose |
| --- | --- |
| `src/quoridor_top.v` | Top level: reset, debouncers, game, VGA, 7-segment, LEDs |
| `src/game_ctrl.v` | Game state machine: turns, cursor, pawn moves, wall placement, win |
| `src/move_gen.v` | Combinational legal-move generator (steps, jumps, diagonals) |
| `src/path_check.v` | Flood fill that verifies both players still have a path (≤ 81 cycles) |
| `src/quoridor_defs.vh` | Shared wall/step helper functions |
| `src/renderer.v` | VGA drawing (2-stage pipeline) |
| `src/vga_sync.v` | 640x480 @ 60 Hz timing using a 25 MHz pixel enable |
| `src/seg7.v` | 7-segment display driver |
| `src/debounce.v` | Button synchronizer, debouncer and edge detector |
| `sim/tb_move_gen.v` | 9 movement cases incl. jumps and diagonal side steps |
| `sim/tb_game.v` | 21 rule checks: legal/illegal moves, overlap, crossing, path blocking, wall supply, jump, win, restart |
| `sim/tb_frame.v` | Whole-system sim through the real buttons; dumps VGA frames and checks sync timing |
| `sim/frame_to_png.py` | Turns a frame dump into a PNG |

## Design notes

- **One clock domain.** Everything runs at 100 MHz; VGA uses a 1-in-4 pixel enable instead of a derived clock.
- **Path check.** When a wall is confirmed, the tentative wall set goes to `path_check`, which grows a "reachable" bitmap for both pawns in parallel (every cell updates every clock). It stops when both goal rows are reached or nothing changes; the wall is committed only if both players still have a path.
- **Resources.** A Yosys synthesis pass for 7-series reports roughly 3.9k LUTs and 720 flip-flops, under 20% of the XC7A35T, with no latches.