;  SNAKE GAME (FULL GRAPHICS VERSION)
;  Assembler : MASM 6.11 (8086 real mode, run in DOSBox)
;  Build     : ml SNAKEG.ASM
;  EVERYTHING now runs in VGA graphics mode 13h: 320 x 200 pixels,
;  256 colors, video memory at A000h. This includes the main menu,
;  the difficulty menu and the help screen.
;  The screen is split into a grid of 8 x 8 pixel cells, so the grid is
;  40 columns x 25 rows. Text is printed on the same 40 x 25 grid.
;  Services used
;    INT 21h AH=02h  print one character
;    INT 21h AH=09h  print a '$' string
;    INT 21h AH=0Bh  check if a key is waiting (does NOT stop the game)
;    INT 21h AH=07h  read a key without showing it
;    INT 21h AH=0Ch  clear the keyboard buffer, then read
;    INT 10h AX=0003h  text mode (only used when exiting to DOS)
;    INT 10h AX=0013h  graphics mode 320x200, 256 colors (whole program)
;    INT 10h AH=02h  move text cursor
;    INT 1Ah         BIOS timer (18.2 ticks/sec): speed and random seed
;    Direct writes to video memory (segment A000h) draw the pictures

.MODEL SMALL
.STACK 200h

; constants
; grid of 8x8 pixel cells: columns 0..39, rows 0..24
BOX_LEFT    EQU 4           ; columns of the side walls
BOX_RIGHT   EQU 35
BOX_TOP     EQU 2           ; rows of the top and bottom walls
BOX_BOTTOM  EQU 23
AREA_W      EQU 30          ; playable columns 5..34
AREA_H      EQU 20          ; playable rows    3..22

MAX_LEN     EQU 60          ; size of the snake arrays
WIN_LEN     EQU 53          ; 3 starting cells + 50 foods = win

; colors (default VGA palette)
COL_BG      EQU 0           ; black
COL_WALL    EQU 9           ; light blue
COL_BODY    EQU 2           ; green
COL_HEAD    EQU 14          ; yellow
COL_FOOD    EQU 12          ; light red

; opposite directions differ only in bit 0 (used by XOR)
DIR_UP      EQU 0
DIR_DOWN    EQU 1
DIR_LEFT    EQU 2
DIR_RIGHT   EQU 3

.DATA
; game state
snakeX      DB MAX_LEN DUP(0)   ; column of each segment, [0] = head
snakeY      DB MAX_LEN DUP(0)   ; row of each segment
snakeLen    DW 3
curDir      DB DIR_RIGHT        ; direction of the last move
nextDir     DB DIR_RIGHT        ; direction chosen by the player
newX        DB 0                ; where the head wants to go
newY        DB 0
foodX       DB 0
foodY       DB 0
ate         DB 0                ; 1 = food eaten in this step
quitFlag    DB 0                ; 1 = player pressed Q or ESC
score       DW 0
highScore   DW 0
delayTicks  DW 3                ; 4 = easy, 3 = medium, 2 = hard
seed        DW 1                ; pseudo-random seed

; pictures: 8 bytes = 8 rows, 1 = color, 0 = black
sprBody     DB 01111110b,11111111b,11100111b,11000011b
            DB 11000011b,11100111b,11111111b,01111110b
sprHead     DB 00111100b,01111110b,11011011b,11011011b
            DB 11111111b,11111111b,01111110b,00111100b
sprApple    DB 00001000b,00010000b,01101100b,11111110b
            DB 11111110b,11111110b,01111100b,00101000b
sprBrick    DB 11101111b,11101111b,11101111b,00000000b
            DB 11111110b,11111110b,11111110b,00000000b

;  messages (max 38 characters: the screen is 40 columns wide)
msgTitle    DB '===== SNAKE GAME =====$'
msgOpt1     DB '1. Start Game$'
msgOpt2     DB '2. Instructions$'
msgOpt3     DB '3. Exit$'
msgChoice   DB 'Enter choice (1-3): $'
msgInvalid  DB 'Invalid choice, try again.$'
msgBest     DB 'High score: $'

msgLvl      DB 'Select difficulty$'
msgLvl1     DB '1. Easy$'
msgLvl2     DB '2. Medium$'
msgLvl3     DB '3. Hard$'

msgHelp1    DB 'HOW TO PLAY$'
msgHelp2    DB 'Move: W A S D or arrow keys$'
msgHelp3    DB 'Eat red food: +10 points$'
msgHelp4    DB 'Do not hit walls or yourself$'
msgHelp5    DB 'Eat 50 pieces of food to win$'
msgHelp6    DB 'Q or ESC = back to menu$'
msgAnyKey   DB 'Press any key to return...$'

msgScore    DB 'Score: $'
msgKeys     DB 'W/A/S/D or arrows = move    Q = menu$'
msgOver     DB '  GAME OVER  $'
msgWin      DB '  YOU WIN!  $'
msgFinal    DB ' Final score: $'
msgAgain    DB ' R = restart    M = main menu $'

.CODE
; MAIN - main menu loop
MAIN PROC
    mov  ax, @data
    mov  ds, ax

MenuLoop:
    call ShowMenu
ReadChoice:
    call GetKey
    cmp  al, '1'
    je   StartChosen
    cmp  al, '2'
    je   HelpChosen
    cmp  al, '3'
    je   ExitChosen
    mov  dh, 16                 ; anything else is rejected
    mov  dl, 7
    mov  bx, OFFSET msgInvalid
    call PrintAt
    jmp  ReadChoice

StartChosen:
    call ChooseLevel
PlayAgain:
    call PlayGame               ; returns AL = 1 to restart
    cmp  al, 1
    je   PlayAgain
    jmp  MenuLoop

HelpChosen:
    call ShowHelp
    jmp  MenuLoop

ExitChosen:
    mov  ax, 0003h              ; back to text mode (also clears screen)
    int  10h
    mov  ax, 4C00h              ; return to DOS
    int  21h
MAIN ENDP
; SCREEN HELPERS

; Graphics mode: switch to 320x200, 256 colours (also clears)
ClearGraphics PROC
    push ax
    mov  ax, 0013h
    int  10h
    pop  ax
    ret
ClearGraphics ENDP

; Menu background: clear screen, draw blue frame and a small snake
ClearScreen PROC
    push ax
    push cx
    push dx
    call ClearGraphics

    mov  al, COL_WALL           ; frame: columns 1..38, rows 1..23
    mov  dl, 1
    mov  cx, 38
FrameTB:
    mov  dh, 1
    call DrawCell
    mov  dh, 23
    call DrawCell
    inc  dl
    loop FrameTB
    mov  dh, 2
    mov  cx, 21
FrameSides:
    mov  dl, 1
    call DrawCell
    mov  dl, 38
    call DrawCell
    inc  dh
    loop FrameSides

    mov  dh, 19                 ; decoration: snake heading for food
    mov  al, COL_BODY
    mov  dl, 12
    mov  cx, 7
DecoBody:
    call DrawCell
    inc  dl
    loop DecoBody
    mov  al, COL_HEAD           ; head (DL = 19 here)
    call DrawCell
    mov  dl, 22
    mov  al, COL_FOOD
    call DrawCell

    pop  dx
    pop  cx
    pop  ax
    ret
ClearScreen ENDP

; Move cursor to row DH, column DL
GotoXY PROC
    push ax
    push bx
    mov  ah, 02h
    mov  bh, 0
    int  10h
    pop  bx
    pop  ax
    ret
GotoXY ENDP

; Fill one 8x8 pixel cell with colour AL at row DH, column DL.
; Pixel address = 0A000h:(row * 8 * 320 + column * 8)
DrawCell PROC
    push ax
    push bx
    push cx
    push dx
    push di
    push es
    mov  bh, dl                 ; BH = column
    mov  bl, al                 ; BL = colour
    mov  al, dh
    xor  ah, ah                 ; AX = row
    mov  cx, 2560               ; 8 pixel rows x 320 bytes
    mul  cx                     ; AX = row * 2560
    mov  di, ax
    mov  al, bh
    xor  ah, ah                 ; AX = column
    mov  cl, 3
    shl  ax, cl                 ; column * 8
    add  di, ax                 ; DI = top-left pixel of the cell
    mov  ax, 0A000h             ; video memory segment
    mov  es, ax
    mov  al, bl                 ; AL = colour
    mov  dx, 8                  ; 8 pixel rows
    cld
PixelRow:
    mov  cx, 8
    push di
    rep  stosb                  ; 8 pixels in this row
    pop  di
    add  di, 320                ; next pixel row
    dec  dx
    jnz  PixelRow
    pop  es
    pop  di
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
DrawCell ENDP

; Draw picture BX in colour AL at row DH, column DL
DrawSprite PROC
    push ax
    push bx
    push cx
    push dx
    push di
    push es
    push ax                     ; save the colour
    mov  al, dh
    xor  ah, ah
    mov  cx, 2560
    push dx                     ; MUL changes DX
    mul  cx
    pop  dx
    mov  di, ax                 ; start of the row
    mov  al, dl
    xor  ah, ah
    mov  cl, 3
    shl  ax, cl                 ; column * 8
    add  di, ax
    mov  ax, 0A000h
    mov  es, ax
    pop  ax                     ; colour back in AL
    mov  cx, 8                  ; 8 rows
SRow:
    mov  ah, [bx]               ; bits of this row
    mov  dh, 8
SBit:
    mov  dl, COL_BG
    shl  ah, 1                  ; next bit goes into carry
    jnc  SPut
    mov  dl, al
SPut:
    mov  es:[di], dl
    inc  di
    dec  dh
    jnz  SBit
    add  di, 312                ; next pixel row
    inc  bx
    loop SRow
    pop  es
    pop  di
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
DrawSprite ENDP

; Print the '$' string at offset BX, at row DH, column DL
PrintAt PROC
    push ax
    push dx
    call GotoXY
    mov  dx, bx
    mov  ah, 09h
    int  21h
    pop  dx
    pop  ax
    ret
PrintAt ENDP

; Print the unsigned number in AX at the cursor
PrintNum PROC
    push ax
    push bx
    push cx
    push dx
    mov  bx, 10
    xor  cx, cx                 ; CX = number of digits
SplitDigit:
    xor  dx, dx
    div  bx                     ; AX = quotient, DX = last digit
    push dx                     ; stack reverses the digit order
    inc  cx
    cmp  ax, 0
    jne  SplitDigit
ShowDigit:
    pop  dx
    add  dl, '0'
    mov  ah, 02h
    int  21h
    loop ShowDigit
    pop  dx
    pop  cx
    pop  bx
    pop  ax
    ret
PrintNum ENDP

; Empty the keyboard buffer and wait for a key. Returns AL.
; Special keys (arrows, F-keys) return AL = 0.
GetKey PROC
    mov  ax, 0C07h
    int  21h
    cmp  al, 0
    jne  GetKeyDone
    mov  ah, 07h                ; throw away the scan code
    int  21h
    xor  al, al
GetKeyDone:
    ret
GetKey ENDP
; MENUS (graphics mode)
ShowMenu PROC
    call ClearScreen
    mov  dh, 5
    mov  dl, 9
    mov  bx, OFFSET msgTitle
    call PrintAt
    mov  dh, 8
    mov  dl, 13
    mov  bx, OFFSET msgOpt1
    call PrintAt
    mov  dh, 9
    mov  bx, OFFSET msgOpt2
    call PrintAt
    mov  dh, 10
    mov  bx, OFFSET msgOpt3
    call PrintAt
    mov  dh, 12
    mov  bx, OFFSET msgBest
    call PrintAt
    mov  ax, highScore
    call PrintNum
    mov  dh, 14
    mov  dl, 10
    mov  bx, OFFSET msgChoice
    call PrintAt
    ret
ShowMenu ENDP

ShowHelp PROC
    call ClearScreen
    mov  dl, 14
    mov  dh, 5
    mov  bx, OFFSET msgHelp1
    call PrintAt
    mov  dl, 5
    mov  dh, 7
    mov  bx, OFFSET msgHelp2
    call PrintAt
    mov  dh, 8
    mov  bx, OFFSET msgHelp3
    call PrintAt
    mov  dh, 9
    mov  bx, OFFSET msgHelp4
    call PrintAt
    mov  dh, 10
    mov  bx, OFFSET msgHelp5
    call PrintAt
    mov  dh, 11
    mov  bx, OFFSET msgHelp6
    call PrintAt
    mov  dh, 14
    mov  dl, 6
    mov  bx, OFFSET msgAnyKey
    call PrintAt
    call GetKey
    ret
ShowHelp ENDP

; Ask for difficulty and set delayTicks
ChooseLevel PROC
    call ClearScreen
    mov  dl, 12
    mov  dh, 7
    mov  bx, OFFSET msgLvl
    call PrintAt
    mov  dl, 14
    mov  dh, 9
    mov  bx, OFFSET msgLvl1
    call PrintAt
    mov  dh, 10
    mov  bx, OFFSET msgLvl2
    call PrintAt
    mov  dh, 11
    mov  bx, OFFSET msgLvl3
    call PrintAt
    mov  dl, 10
    mov  dh, 13
    mov  bx, OFFSET msgChoice
    call PrintAt
LevelKey:
    call GetKey
    cmp  al, '1'
    jb   LevelBad
    cmp  al, '3'
    ja   LevelBad
    sub  al, '0'                ; AL = 1, 2 or 3
    mov  bl, 5
    sub  bl, al                 ; ticks = 4, 3 or 2
    xor  bh, bh
    mov  delayTicks, bx
    ret
LevelBad:
    mov  dh, 15
    mov  dl, 7
    mov  bx, OFFSET msgInvalid
    call PrintAt
    jmp  LevelKey
ChooseLevel ENDP
; PLAYGAME - one full round
; Returns AL = 1 (restart) or AL = 0 (main menu)
PlayGame PROC
    call InitGame

GameLoop:
    call WaitTicks              ; controls the speed
    call ReadInput
    cmp  quitFlag, 1
    je   ToMenu
    call MoveSnake              ; AL = 1 if the snake crashed
    cmp  al, 1
    je   Lost
    cmp  snakeLen, WIN_LEN
    je   Won
    jmp  GameLoop

Lost:
    mov  bx, OFFSET msgOver
    jmp  ShowResult
Won:
    mov  bx, OFFSET msgWin
ShowResult:
    call EndScreen              ; AL = 1 restart, 0 menu
    ret
ToMenu:
    call SaveHighScore
    xor  al, al
    ret
PlayGame ENDP

; Reset everything and draw the first screen
InitGame PROC
    mov  snakeLen, 3
    mov  score, 0
    mov  curDir, DIR_RIGHT
    mov  nextDir, DIR_RIGHT
    mov  quitFlag, 0

    mov  snakeX[0], 20          ; head
    mov  snakeX[1], 19
    mov  snakeX[2], 18
    mov  snakeY[0], 12
    mov  snakeY[1], 12
    mov  snakeY[2], 12

    mov  ah, 00h                ; seed = current timer tick
    int  1Ah
    mov  seed, dx

    call ClearGraphics          ; switch to graphics mode 13h
    call DrawWalls
    call DrawSnake
    call PlaceFood
    call DrawScore
    mov  dh, 24
    mov  dl, 2
    mov  bx, OFFSET msgKeys
    call PrintAt

    mov  ax, 0C00h              ; forget keys pressed earlier
    int  21h
    ret
InitGame ENDP
; DRAWING
DrawWalls PROC
    mov  al, 6                  ; brown
    mov  bx, OFFSET sprBrick
    mov  dl, BOX_LEFT
    mov  cx, BOX_RIGHT - BOX_LEFT + 1
TopBottom:
    mov  dh, BOX_TOP
    call DrawSprite
    mov  dh, BOX_BOTTOM
    call DrawSprite
    inc  dl
    loop TopBottom

    mov  dh, BOX_TOP + 1
    mov  cx, AREA_H
Sides:
    mov  dl, BOX_LEFT
    call DrawSprite
    mov  dl, BOX_RIGHT
    call DrawSprite
    inc  dh
    loop Sides
    ret
DrawWalls ENDP

DrawSnake PROC
    xor  si, si                 ; SI = segment index
    mov  cx, snakeLen
    mov  al, COL_HEAD           ; first segment is the head
    mov  bx, OFFSET sprHead
NextPart:
    mov  dl, snakeX[si]
    mov  dh, snakeY[si]
    call DrawSprite
    mov  al, COL_BODY           ; the rest is body
    mov  bx, OFFSET sprBody
    inc  si
    loop NextPart
    ret
DrawSnake ENDP

; Top line of the screen: score on the left, high score on the right
DrawScore PROC
    mov  dl, 0                  ; black out the top row first
    mov  dh, 0
    mov  al, COL_BG
    mov  cx, 40
ClearTop:
    call DrawCell
    inc  dl
    loop ClearTop

    mov  dh, 0
    mov  dl, 2
    mov  bx, OFFSET msgScore
    call PrintAt
    mov  ax, score
    call PrintNum
    mov  dl, 22
    mov  bx, OFFSET msgBest
    call PrintAt
    mov  ax, highScore
    call PrintNum
    ret
DrawScore ENDP

; TIMING, INPUT, RANDOM
; Wait for delayTicks timer ticks
WaitTicks PROC
    mov  ah, 00h
    int  1Ah                    ; CX:DX = tick count
    mov  bx, dx                 ; BX = start time
Waiting:
    mov  ah, 00h
    int  1Ah
    sub  dx, bx                 ; ticks passed (safe on wrap-around)
    cmp  dx, delayTicks
    jb   Waiting
    ret
WaitTicks ENDP

; Read waiting keys without stopping the game.
; Stops after one valid turn, so two quick turns are both used.
; Reversing into yourself is ignored.
ReadInput PROC
NextKey:
    mov  ah, 0Bh                ; key waiting?
    int  21h
    cmp  al, 0
    je   InputDone
    mov  ah, 07h
    int  21h
    cmp  al, 0
    je   ArrowKey

    cmp  al, 27                 ; ESC
    je   WantQuit
    or   al, 20h                ; make letter lower case
    cmp  al, 'q'
    je   WantQuit
    mov  bl, DIR_UP
    cmp  al, 'w'
    je   TryTurn
    mov  bl, DIR_DOWN
    cmp  al, 's'
    je   TryTurn
    mov  bl, DIR_LEFT
    cmp  al, 'a'
    je   TryTurn
    mov  bl, DIR_RIGHT
    cmp  al, 'd'
    je   TryTurn
    jmp  NextKey                ; invalid key: ignore it

ArrowKey:
    mov  ah, 07h                ; second byte = scan code
    int  21h
    mov  bl, DIR_UP
    cmp  al, 48h
    je   TryTurn
    mov  bl, DIR_DOWN
    cmp  al, 50h
    je   TryTurn
    mov  bl, DIR_LEFT
    cmp  al, 4Bh
    je   TryTurn
    mov  bl, DIR_RIGHT
    cmp  al, 4Dh
    je   TryTurn
    jmp  NextKey

TryTurn:
    cmp  bl, curDir             ; same direction: nothing to do
    je   NextKey
    mov  al, curDir
    xor  al, 1                  ; AL = opposite direction
    cmp  bl, al
    je   NextKey
    mov  nextDir, bl
    ret

WantQuit:
    mov  quitFlag, 1
InputDone:
    ret
ReadInput ENDP

; Linear congruential generator: seed = seed * 25173 + 13849
; Returns AX = 0..255 (the high byte, which is the more random one)
Random PROC
    push dx
    mov  ax, seed
    mov  dx, 25173
    mul  dx                     ; DX:AX = AX * 25173
    add  ax, 13849
    mov  seed, ax
    mov  al, ah
    xor  ah, ah
    pop  dx
    ret
Random ENDP

; Put food on a free cell and draw it
PlaceFood PROC
TryAgain:
    call Random
    mov  bl, AREA_W
    div  bl                     ; AH = remainder 0..29
    add  ah, BOX_LEFT + 1
    mov  foodX, ah

    call Random
    mov  bl, AREA_H
    div  bl                     ; AH = remainder 0..19
    add  ah, BOX_TOP + 1
    mov  foodY, ah

    xor  si, si                 ; is the cell on the snake?
    mov  cx, snakeLen
CheckCell:
    mov  al, snakeX[si]
    cmp  al, foodX
    jne  CellOk
    mov  al, snakeY[si]
    cmp  al, foodY
    je   TryAgain
CellOk:
    inc  si
    loop CheckCell

    mov  dl, foodX
    mov  dh, foodY
    mov  al, COL_FOOD
    mov  bx, OFFSET sprApple
    call DrawSprite
    ret
PlaceFood ENDP

; MOVEMENT AND COLLISION
; Returns AL = 1 if the snake crashed, otherwise AL = 0
MoveSnake PROC
    mov  al, nextDir
    mov  curDir, al

    ; --- 1. work out the new head position ---
    mov  bl, snakeX[0]
    mov  bh, snakeY[0]
    cmp  al, DIR_UP
    je   GoUp
    cmp  al, DIR_DOWN
    je   GoDown
    cmp  al, DIR_LEFT
    je   GoLeft
    inc  bl
    jmp  Moved
GoUp:
    dec  bh
    jmp  Moved
GoDown:
    inc  bh
    jmp  Moved
GoLeft:
    dec  bl
Moved:
    mov  newX, bl
    mov  newY, bh

    ; --- 2. wall collision ---
    cmp  bl, BOX_LEFT
    je   Crash
    cmp  bl, BOX_RIGHT
    je   Crash
    cmp  bh, BOX_TOP
    je   Crash
    cmp  bh, BOX_BOTTOM
    je   Crash

    ; --- 3. food? ---
    mov  ate, 0
    cmp  bl, foodX
    jne  NoFood
    cmp  bh, foodY
    jne  NoFood
    mov  ate, 1
    inc  snakeLen
NoFood:

    ; --- 4. self collision ---
    ; The last cell is not checked: either the tail is moving away,
    ; or it is the new slot created by eating.
    xor  si, si
    mov  cx, snakeLen
    dec  cx
SelfCheck:
    cmp  bl, snakeX[si]
    jne  NotHere
    cmp  bh, snakeY[si]
    je   Crash
NotHere:
    inc  si
    loop SelfCheck

    ; --- 5. erase the old tail if not growing ---
    mov  si, snakeLen
    dec  si                     ; SI = last index
    cmp  ate, 1
    je   ShiftBody
    mov  dl, snakeX[si]
    mov  dh, snakeY[si]
    mov  al, COL_BG             ; paint the tail cell black
    call DrawCell

    ; --- 6. every segment takes the place of the one ahead ---
ShiftBody:
    mov  al, snakeX[si-1]
    mov  snakeX[si], al
    mov  al, snakeY[si-1]
    mov  snakeY[si], al
    dec  si
    jnz  ShiftBody

    ; --- 7. store and draw the new head ---
    mov  al, newX
    mov  snakeX[0], al
    mov  al, newY
    mov  snakeY[0], al

    mov  dl, snakeX[1]          ; old head becomes body
    mov  dh, snakeY[1]
    mov  al, COL_BODY
    mov  bx, OFFSET sprBody
    call DrawSprite
    mov  dl, newX
    mov  dh, newY
    mov  al, COL_HEAD
    mov  bx, OFFSET sprHead
    call DrawSprite

    ; --- 8. scoring ---
    cmp  ate, 1
    jne  Safe
    add  score, 10
    call DrawScore
    mov  dl, 7                  ; beep
    mov  ah, 02h
    int  21h
    cmp  snakeLen, WIN_LEN
    je   Safe                   ; game is won, no more food
    call PlaceFood
Safe:
    xor  al, al
    ret
Crash:
    mov  al, 1
    ret
MoveSnake ENDP

; END OF GAME
SaveHighScore PROC
    push ax
    mov  ax, score
    cmp  ax, highScore
    jbe  KeepOld
    mov  highScore, ax
KeepOld:
    pop  ax
    ret
SaveHighScore ENDP

; BX = offset of the win or game-over message
; Returns AL = 1 (restart) or AL = 0 (menu)
EndScreen PROC
    mov  dh, 10
    mov  dl, 13
    call PrintAt
    call SaveHighScore
    mov  dh, 12
    mov  dl, 11
    mov  bx, OFFSET msgFinal
    call PrintAt
    mov  ax, score
    call PrintNum
    mov  dl, ' '
    mov  ah, 02h
    int  21h
    mov  dh, 14
    mov  dl, 5
    mov  bx, OFFSET msgAgain
    call PrintAt

AskAgain:
    call GetKey
    or   al, 20h                ; make letter lower case
    cmp  al, 'r'
    je   Restart
    cmp  al, 'm'
    je   BackToMenu
    jmp  AskAgain               ; ignore other keys
Restart:
    mov  al, 1
    ret
BackToMenu:
    xor  al, al
    ret
EndScreen ENDP

END MAIN