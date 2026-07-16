# Assembly Language — Maze Game (EMU8086)

A complete maze game written in Intel 8086 assembly language, built to the
same specification as the reference project
([Jevxtn/Assembly-Language-Projects → Maze-Game](https://github.com/Jevxtn/Assembly-Language-Projects/tree/main/Maze-Game)):
edit the code anywhere (we use **VS Code**), run it on **EMU8086**.

```
assembly-language/
├── README.md                          <- you are here (setup + guide)
├── docs/
│   └── CODE-WALKTHROUGH.md            <- line-by-line explanation of the code
└── Maze-Game/
    ├── README.md                      <- game description, features, controls
    └── Maze/
        ├── maze.asm                   <- the complete game (single file)
        └── How to Run the code.txt    <- quick run steps
```

---

## 1. What you need

| Tool | Why | Where |
|------|-----|-------|
| **EMU8086** | Assembles AND runs the game (8086 emulator + IDE) | <https://emu8086-microprocessor-emulator.en.softonic.com/> or any mirror of `emu8086 v4.08` |
| **VS Code** | Comfortable editor with syntax highlighting | <https://code.visualstudio.com/> |
| **Git** | Version control / submitting your work | <https://git-scm.com/> |

> EMU8086 is a Windows program. On macOS/Linux, run it through Wine, or use
> DOSBox + MASM/TASM as an alternative (the code is standard MASM syntax).

## 2. Set up VS Code for assembly

1. Install VS Code and open this folder: **File → Open Folder → `assembly-language`**.
2. Install a syntax-highlighting extension: open Extensions (`Ctrl+Shift+X`),
   search **"x86 and x86_64 Assembly"** (by *13xforever*) and install it.
3. `.asm` files now get colour highlighting. You edit in VS Code, you *run*
   in EMU8086 — VS Code does not execute 8086 code by itself.

## 3. Set up EMU8086

1. Download and install EMU8086 (default options are fine).
2. Open it once to confirm it starts — you'll see a small code editor with
   **emulate / compile** buttons in the toolbar.

## 4. Run the game

1. In EMU8086: **File → Open** → select `Maze-Game/Maze/maze.asm`.
2. Click **emulate** (F5). The emulator window opens.
3. Click **run**. The game screen appears (click the **screen** button if it
   doesn't pop up by itself).
4. Play:
   - **Any key** — leave the welcome screen
   - **Arrow keys / W A S D** — move the green `@`
   - **`X`** (top-right) — reach it to win
   - **Red `E`** — enemies; touch one and it's game over
   - **ESC** — quit

The edit/run cycle: change the code in VS Code → save → in EMU8086 press
**emulate** again (it reloads the file from disk) → **run**.

## 5. How the game works (short version)

- The maze is a 15×40 map of `#`, spaces, and one `X`, stored as data.
  `DrawMaze` paints it to the screen cell by cell using BIOS `int 10h`.
- **The screen itself is the collision map**: before any move, the game reads
  the character at the target cell (`int 10h`, function `08h`). A `#` block
  means blocked, `X` means win, `E` means lose, a space means walk.
- Input comes from BIOS `int 16h` (returns ASCII + scan code, which is how
  arrow keys are detected).
- Enemies pick a random direction every turn using a linear congruential
  generator seeded from the BIOS clock (`int 1Ah`).

Full explanation with register-level detail: [`docs/CODE-WALKTHROUGH.md`](docs/CODE-WALKTHROUGH.md).

## 6. Ideas for extra credit

- A move counter or timer on the HUD
- More enemies, or enemies that chase the player
- Multiple levels (swap in a second `mazeMap`)
- Sound on win/lose (`int 10h`/port `61h` speaker tricks)
- Collectible keys required before the exit opens
