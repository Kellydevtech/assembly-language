title Maze Game (EXE)
;=============================================================================;
;                              M A Z E   G A M E                              ;
;-----------------------------------------------------------------------------;
;  Platform : EMU8086 (Intel 8086, MASM syntax, real-mode DOS/BIOS services)  ;
;  Goal     : Guide the player '@' from the start point to the exit 'X'       ;
;             without touching the roaming enemies 'E'.                       ;
;  Controls : Arrow keys or W/A/S/D to move, ESC to quit.                     ;
;                                                                             ;
;  Techniques demonstrated:                                                   ;
;    - BIOS video services (int 10h): set cursor, write char+attribute,       ;
;      read char+attribute, scroll/fill window, hide cursor                   ;
;    - BIOS keyboard service (int 16h): blocking key read (ASCII + scan code) ;
;    - DOS services (int 21h): print string, program termination              ;
;    - BIOS timer  (int 1Ah): seeding a pseudo-random number generator        ;
;    - Macros, procedures, a data-driven maze map, collision detection by     ;
;      reading characters directly from video memory                          ;
;=============================================================================;

;-----------------------------------------------------------------------------;
; MACRO: setcur row,col - place the hardware cursor at (row,col), page 0      ;
;-----------------------------------------------------------------------------;
setcur macro row,col
    mov ah,02h
    mov bh,00h
    mov dh,row
    mov dl,col
    int 10h
endm

;-----------------------------------------------------------------------------;
; MACRO: print str - print a '$'-terminated string at the cursor (DOS 09h)    ;
;-----------------------------------------------------------------------------;
print macro msg
    mov ah,09h
    mov dx,offset msg
    int 21h
endm

;-----------------------------------------------------------------------------;
; MACRO: putch char,attr - write char+colour at the cursor (does not move it) ;
;-----------------------------------------------------------------------------;
putch macro chr,attr
    mov ah,09h
    mov bh,00h
    mov cx,0001h
    mov bl,attr
    mov al,chr
    int 10h
endm

;-----------------------------------------------------------------------------;
; MACRO: fillbox r1,c1,r2,c2,attr - fill a screen rectangle with a colour     ;
;-----------------------------------------------------------------------------;
fillbox macro r1,c1,r2,c2,attr
    mov ah,06h
    mov al,00h
    mov bh,attr
    mov ch,r1
    mov cl,c1
    mov dh,r2
    mov dl,c2
    int 10h
endm

;=============================================================================;

.model small
.stack 100h

;---------------------------- game constants --------------------------------;
MZROWS equ 15                   ; maze height in cells
MZCOLS equ 40                   ; maze width in cells
MZTOP  equ 5                    ; screen row where the maze starts
MZLEFT equ 20                   ; screen column where the maze starts

WALLCH equ 0DBh                 ; solid block character used for walls

.data
;---------------------------- player state ----------------------------------;
prow    db 18                   ; player screen row    (maze cell 13,2)
pcol    db 22                   ; player screen column

;---------------------------- enemy state -----------------------------------;
e1row   db 12                   ; enemy 1 screen row   (maze cell 7,12)
e1col   db 32                   ; enemy 1 screen column
e2row   db 16                   ; enemy 2 screen row   (maze cell 11,25)
e2col   db 45                   ; enemy 2 screen column

caught  db 0                    ; set to 1 when an enemy steps onto the player
seed    dw 0                    ; pseudo-random number generator state

;---------------------------- text strings ----------------------------------;
msg_title  db 'M A Z E   G A M E $'
msg_intro1 db 'Welcome to the MAZE GAME $'
msg_intro2 db 'Guide the green @ from the bottom-left corner $'
msg_intro3 db 'to the X exit in the top-right corner. $'
msg_intro4 db 'Avoid the red E enemies - they roam the maze! $'
msg_intro5 db 'Controls : Arrow keys or W A S D  -  ESC quits $'
msg_intro6 db 'Press any key to start ... $'
msg_hint1  db 'Move: Arrows / WASD     Quit: ESC $'
msg_hint2  db '@ = You    E = Enemy    X = Exit $'
msg_win    db 'YOU WIN! You escaped the maze! $'
msg_lose   db 'GAME OVER! An enemy caught you! $'
msg_bye    db 'Press any key to exit ... $'

;---------------------------- the maze map -----------------------------------;
; '#' = wall, ' ' = floor, 'X' = exit.  15 rows x 40 columns, stored           ;
; contiguously so cell (r,c) lives at mazeMap + r*40 + c.                      ;
; The layout was checked with a breadth-first search: the exit IS reachable.   ;
mazeMap db '########################################'
        db '#      #        #          #        # X#'
        db '#  ##  #  ####  #  ######  #  ####  #  #'
        db '#  ##  #     #  #       #  #  #  #  #  #'
        db '#  ##  ####  #  ######  #  #  #  #  #  #'
        db '#  ##     #  #       #  #  #  #  #     #'
        db '#  #####  #  ######  #  #  #  #  ##### #'
        db '#         #          #  #     #        #'
        db '#  ########  #########  ##########  #  #'
        db '#  #      #  #       #           #  #  #'
        db '#  #  ##  #  #  ###  ##########  #  #  #'
        db '#  #  ##  #  #    #           #  #  #  #'
        db '#  #  ##  #  ###  ###########  ##   #  #'
        db '#     ##          #                 #  #'
        db '########################################'

;=============================================================================;
.code
main proc far
    mov ax,@data                ; make DS point at our data segment
    mov ds,ax

    mov ah,01h                  ; hide the blinking hardware cursor
    mov cx,2000h
    int 10h

    mov ah,00h                  ; read the BIOS tick counter (CX:DX)
    int 1ah
    mov seed,dx                 ; use the low word to seed the RNG

    call DrawIntro              ; welcome screen, waits for a key
    call DrawBoard              ; maze, player, enemies, hints

;---------------------------- main game loop --------------------------------;
game_loop:
    mov ah,00h                  ; BIOS: wait for a key press
    int 16h                     ; returns AH = scan code, AL = ASCII
    cmp al,1Bh                  ; ESC pressed?
    jne not_esc
    jmp quit_game
not_esc:
    mov dh,prow                 ; DH/DL = candidate new position,
    mov dl,pcol                 ; starting from where the player is now
    cmp ah,48h                  ; scan code: up arrow
    je go_up
    cmp ah,50h                  ; scan code: down arrow
    je go_down
    cmp ah,4Bh                  ; scan code: left arrow
    je go_left
    cmp ah,4Dh                  ; scan code: right arrow
    je go_right
    or al,20h                   ; fold letters to lowercase
    cmp al,'w'
    je go_up
    cmp al,'s'
    je go_down
    cmp al,'a'
    je go_left
    cmp al,'d'
    je go_right
    jmp game_loop               ; any other key: ignore it

go_up:
    dec dh
    jmp try_move
go_down:
    inc dh
    jmp try_move
go_left:
    dec dl
    jmp try_move
go_right:
    inc dl

;---------------------------------------------------------------------------;
; Collision detection: read the character already on screen at the target    ;
; cell and decide what happens. The screen itself is our collision map.      ;
;---------------------------------------------------------------------------;
try_move:
    call ReadCellDX             ; AL = character at (DH,DL)
    cmp al,'X'                  ; reached the exit?
    jne chk_enemy
    jmp win_game
chk_enemy:
    cmp al,'E'                  ; walked into an enemy?
    jne chk_wall
    jmp lose_game
chk_wall:
    cmp al,WALLCH               ; solid wall?
    jne do_move
    jmp move_enemies            ; blocked: stay put, but enemies still move

do_move:
    push dx                     ; remember the new position
    mov dh,prow                 ; erase the player from the old cell
    mov dl,pcol
    call SetCurDX
    putch 20h,07h               ; 20h = space: wipe the old cell
    pop dx
    mov prow,dh                 ; commit the new position
    mov pcol,dl
    call SetCurDX               ; draw the player at the new cell
    putch '@',0Ah

;---------------------------- enemy turns -----------------------------------;
move_enemies:
    lea si,e1row                ; SI -> (row,col) pair of enemy 1
    call MoveEnemy
    lea si,e2row                ; SI -> (row,col) pair of enemy 2
    call MoveEnemy
    cmp caught,1                ; did an enemy step onto the player?
    jne keep_playing
    jmp lose_game
keep_playing:
    jmp game_loop

;---------------------------- end screens -----------------------------------;
win_game:
    fillbox 0,0,24,79,2Fh       ; white on green
    setcur 11,24
    print msg_win
    jmp farewell

lose_game:
    fillbox 0,0,24,79,4Fh       ; white on red
    setcur 11,24
    print msg_lose

farewell:
    setcur 13,27
    print msg_bye
    mov ah,00h                  ; wait for one last key press
    int 16h

quit_game:
    fillbox 0,0,24,79,07h       ; leave the screen clean
    mov ah,01h                  ; restore the normal cursor shape
    mov cx,0607h
    int 10h
    mov ax,4c00h                ; return to DOS
    int 21h
main endp

;=============================================================================;
;                               PROCEDURES                                    ;
;=============================================================================;

;-----------------------------------------------------------------------------;
; SetCurDX - move the cursor to row DH, column DL (page 0). Preserves DX.     ;
;-----------------------------------------------------------------------------;
SetCurDX proc near
    mov ah,02h
    mov bh,00h
    int 10h
    ret
SetCurDX endp

;-----------------------------------------------------------------------------;
; ReadCellDX - return in AL the character shown at row DH, column DL          ;
;              (AH receives its colour attribute). Preserves DX.              ;
;-----------------------------------------------------------------------------;
ReadCellDX proc near
    call SetCurDX
    mov ah,08h
    mov bh,00h
    int 10h
    ret
ReadCellDX endp

;-----------------------------------------------------------------------------;
; Random - linear congruential generator: seed = seed * 25173 + 13849.        ;
;          Returns AX = new pseudo-random value. Clobbers CX and DX.          ;
;-----------------------------------------------------------------------------;
Random proc near
    mov ax,seed
    mov cx,25173
    mul cx
    add ax,13849
    mov seed,ax
    ret
Random endp

;-----------------------------------------------------------------------------;
; MoveEnemy - SI points at a (row,col) byte pair. Picks a random direction,   ;
;             moves one step if the target cell is open floor, stays put if   ;
;             blocked, and raises the 'caught' flag if it reaches the player. ;
;-----------------------------------------------------------------------------;
MoveEnemy proc near
    call Random
    and al,03h                  ; keep 2 bits -> a direction 0..3
    mov dh,[si]                 ; DH/DL = candidate position
    mov dl,[si+1]
    cmp al,0
    je me_up
    cmp al,1
    je me_down
    cmp al,2
    je me_left
    inc dl                      ; 3 = right
    jmp me_try
me_up:
    dec dh
    jmp me_try
me_down:
    inc dh
    jmp me_try
me_left:
    dec dl
me_try:
    call ReadCellDX             ; AL = what is at the target cell
    cmp al,'@'                  ; the player!
    je me_caught
    cmp al,' '                  ; anything but open floor blocks the enemy
    jne me_done                 ; (walls, the exit, the other enemy)
    push dx
    mov dh,[si]                 ; erase the enemy from its old cell
    mov dl,[si+1]
    call SetCurDX
    putch 20h,07h               ; 20h = space: wipe the old cell
    pop dx
    mov [si],dh                 ; commit the new position
    mov [si+1],dl
    call SetCurDX
    putch 'E',0Ch               ; redraw the enemy
me_done:
    ret
me_caught:
    mov caught,1
    ret
MoveEnemy endp

;-----------------------------------------------------------------------------;
; DrawIntro - welcome screen with the rules, waits for any key.               ;
;-----------------------------------------------------------------------------;
DrawIntro proc near
    fillbox 0,0,24,79,1Fh       ; white on blue backdrop
    fillbox 6,14,17,65,3Fh      ; white on cyan panel
    setcur 8,27
    print msg_intro1
    setcur 10,17
    print msg_intro2
    setcur 11,17
    print msg_intro3
    setcur 12,17
    print msg_intro4
    setcur 14,17
    print msg_intro5
    setcur 16,26
    print msg_intro6
    mov ah,00h                  ; wait for any key
    int 16h
    ret
DrawIntro endp

;-----------------------------------------------------------------------------;
; DrawBoard - clear the screen, draw the title, the maze, the hint lines,     ;
;             then place the player and both enemies.                         ;
;-----------------------------------------------------------------------------;
DrawBoard proc near
    fillbox 0,0,24,79,07h       ; clean black screen
    setcur 2,31
    print msg_title
    call DrawMaze
    setcur 21,23
    print msg_hint1
    setcur 22,23
    print msg_hint2
    setcur prow,pcol            ; place the player ...
    putch '@',0Ah               ; bright green @
    setcur e1row,e1col          ; ... and the enemies
    putch 'E',0Ch               ; bright red E
    setcur e2row,e2col
    putch 'E',0Ch
    ret
DrawBoard endp

;-----------------------------------------------------------------------------;
; DrawMaze - walk the 15x40 map in memory and paint every cell on screen:     ;
;            '#' -> blue solid block, 'X' -> exit marker, else open floor.    ;
;-----------------------------------------------------------------------------;
DrawMaze proc near
    lea si,mazeMap
    mov dh,MZTOP
dm_row:
    mov dl,MZLEFT
dm_col:
    call SetCurDX
    mov al,[si]
    cmp al,'#'
    je dm_wall
    cmp al,'X'
    je dm_exit
    putch 20h,07h               ; open floor (20h = space)
    jmp dm_next
dm_wall:
    putch WALLCH,09h            ; bright blue solid block
    jmp dm_next
dm_exit:
    putch 'X',4Eh               ; yellow X on red - the goal
dm_next:
    inc si
    inc dl
    cmp dl,MZLEFT+MZCOLS
    jb dm_col
    inc dh
    cmp dh,MZTOP+MZROWS
    jb dm_row
    ret
DrawMaze endp

end main
