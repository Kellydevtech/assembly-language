# Maze Game

## Platform
`EMU8086`

## About
A classic maze game written in Intel 8086 assembly language. Guide the
green `@` from the bottom-left corner of the maze to the red/yellow `X`
exit in the top-right corner while dodging two red `E` enemies that roam
the corridors randomly.

## Features
- Welcome screen with instructions
- 40 x 15 maze drawn from a data-driven map (verified solvable)
- Player movement with arrow keys **or** W/A/S/D
- Wall collision detection (read straight from video memory)
- Two randomly-moving enemies with their own wall collision
- Win screen, game-over screen, and ESC to quit

## Controls
| Key                | Action     |
|--------------------|------------|
| Arrow keys / WASD  | Move       |
| ESC                | Quit       |
| Any key            | Start game |

## Files
| File                  | Purpose                          |
|-----------------------|----------------------------------|
| `Maze/maze.asm`       | Complete game source code        |
| `Maze/How to Run the code.txt` | Quick run instructions  |

## How to Run
Open `Maze/maze.asm` in **EMU8086**, press **Emulate**, then **Run**.
Full setup instructions (including editing in VS Code) are in the
[main README](../README.md).
