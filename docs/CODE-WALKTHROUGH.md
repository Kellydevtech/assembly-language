# `maze.asm` — Code Walkthrough

This is the document to study before a demo or viva. It explains every part
of the game in the order it appears in the file.

---

## 1. The big picture

The whole game is one `.asm` file with three layers:

1. **Macros** — tiny reusable code stamps for the BIOS/DOS calls we use
   constantly (set cursor, print string, write char, fill rectangle).
2. **Data** — player/enemy positions, message strings, and the maze map.
3. **Code** — `main` (the game loop) plus six small procedures.

The core trick, inherited from the reference project: **we never keep a
collision grid in memory — we read the screen.** Whatever character is
already displayed at the cell you're moving into tells you what happens:

| Character on screen | Meaning | Result |
|---|---|---|
| `█` (`0DBh`) | wall | move is cancelled |
| `X` | exit | **you win** |
| `E` | enemy | **you lose** |
| `@` | player (checked by enemies) | **you lose** |
| space | open floor | move happens |

## 2. The macros

```asm
setcur macro row,col      ; int 10h / AH=02h — move cursor to (row,col)
print  macro str          ; int 21h / AH=09h — print '$'-terminated string
putch  macro char,attr    ; int 10h / AH=09h — write char + colour at cursor
fillbox macro r1,c1,r2,c2,attr  ; int 10h / AH=06h — fill a rectangle
```

Colour attributes are one byte: high nibble = background, low nibble =
foreground. Examples used: `0Ah` bright green on black (player), `0Ch`
bright red on black (enemy), `4Eh` yellow on red (exit), `09h` bright blue
(walls), `2Fh`/`4Fh` white on green/red (win/lose screens).

## 3. The data segment

```asm
prow db 18      pcol db 22      ; player (screen coordinates)
e1row db 12     e1col db 32     ; enemy 1
e2row db 16     e2col db 45     ; enemy 2
caught db 0                     ; flag: enemy stepped onto player
seed   dw 0                     ; RNG state
```

Positions are stored as **screen** coordinates. The maze is drawn with its
top-left at screen row 5, column 20 (`MZTOP`/`MZLEFT`), so maze cell
*(r, c)* sits at screen *(5 + r, 20 + c)*.

The maze itself is fifteen `db` lines of exactly 40 characters. Because
they're contiguous in memory, `DrawMaze` can walk them with one pointer.
The layout was verified solvable with a breadth-first search before being
hard-coded.

## 4. Program start

```asm
mov ax,@data / mov ds,ax   ; point DS at our data
mov ah,01h / mov cx,2000h / int 10h   ; hide the blinking cursor
mov ah,00h / int 1ah / mov seed,dx    ; seed RNG from the BIOS tick count
call DrawIntro             ; rules screen, waits for a key
call DrawBoard             ; maze + HUD + player + enemies
```

Seeding from `int 1Ah` (ticks since midnight, ~18.2/second) means each run
gets a different enemy movement pattern.

## 5. The game loop

```asm
game_loop:
    mov ah,00h / int 16h   ; BLOCK until a key: AH=scan code, AL=ASCII
```

`int 16h` is used instead of DOS input because arrow keys have **no ASCII
code** — they are identified by scan code (`48h` up, `50h` down, `4Bh`
left, `4Dh` right). Letters are folded to lowercase with `or al,20h` so
both `W` and `w` work. ESC is ASCII `1Bh`.

The chosen direction adjusts a candidate position in `DH`/`DL`
(`go_up` … `go_right`), then:

```asm
try_move:
    call ReadCellDX        ; AL = character at the candidate cell
    cmp al,'X'  -> win_game
    cmp al,'E'  -> lose_game
    cmp al,0DBh -> blocked (skip the move)
    ; otherwise: erase '@' at old cell, draw '@' at new cell
```

Note the pattern `jne skip / jmp far_label / skip:` — conditional jumps on
the 8086 only reach ±127 bytes, so long hops go through an unconditional
`jmp`.

After the player's turn, both enemies move (`move_enemies`), and if either
raised the `caught` flag, it's game over. **Even a blocked player move
still lets enemies move** — hugging a wall doesn't freeze them.

## 6. The procedures

### `SetCurDX` / `ReadCellDX`
Cursor positioning and screen reading with the position already in
`DH`/`DL` (registers, not macro arguments — needed when the position is
computed at runtime). `ReadCellDX` is BIOS `int 10h` function `08h`:
*read character and attribute at cursor* → `AL` = char, `AH` = colour.

### `Random`
A 16-bit linear congruential generator:

```
seed = seed × 25173 + 13849
```

Overflow is deliberately ignored (`mul` wraps in `AX`), which is exactly
what an LCG wants. Constants are the classic Turbo Pascal pair.

### `MoveEnemy`
Called with `SI` pointing at an enemy's `(row, col)` byte pair — the same
procedure serves both enemies (this is 8086-style "pass by reference").

1. `Random`, keep 2 bits → direction 0–3.
2. Compute the candidate cell, `ReadCellDX` it.
3. `@` there → set `caught`. Anything that isn't a space (wall, exit,
   other enemy) → stay put this turn. Open floor → erase old `E`, draw new.

Enemies deliberately **cannot** enter the `X` cell, so the exit is never
camped.

### `DrawIntro`, `DrawBoard`, `DrawMaze`
Pure presentation. `DrawMaze` walks the 600-byte map with `SI`, and for
each byte paints wall/exit/floor at screen `(MZTOP + row, MZLEFT + col)`.

## 7. Exit paths

Win and lose both fill the screen (green or red), print their message,
and wait for a key. All paths funnel into `quit_game`, which clears the
screen, restores the normal cursor shape (`AH=01h`, `CX=0607h`), and
terminates cleanly with DOS `int 21h` / `AX=4C00h`.

## 8. Questions you might be asked (and the answers)

- **Why `int 16h` and not `int 21h` for input?** Arrow keys have no ASCII
  code; `int 16h` returns the scan code in `AH`. (`int 21h/AH=08h` can work
  but needs two reads for extended keys — messier.)
- **Where is the collision array?** There isn't one — BIOS function
  `int 10h/AH=08h` reads the character straight from video memory, so the
  screen *is* the data structure.
- **Why do enemies use `SI`?** So one procedure handles any number of
  enemies: the caller passes the *address* of the enemy's state.
- **What does `mul cx` do in `Random`?** Unsigned multiply `AX × CX` →
  `DX:AX`. We keep only `AX`, i.e. arithmetic modulo 65536.
- **What is `.model small`?** One code segment + one data segment — code
  ≤64 KB, data ≤64 KB. Plenty for this program.
