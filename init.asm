mode0InitSequence:
    dw CMD_EOF << 8

mode1InitSequence:
    dw SET_SYNC_SETTINGS ; 640x350 @ 70Hz - VGA Standard Timing
        db 0x02, ; Graphics, no DRAM refresh
        db 0x26, ; Active Horz Words - 640 Pixel
        db 0x45, ; HS-1 = 5; VS = 2
        db 0x04, ; HFP-1 = 1
        db 0x01, ; HBP-1 = 1
        db 0x25, ; VFP = 37
        db 0x5e, ; AL = 350
        db 0x79  ; VBP = 60
    dw SET_PITCH_SETTINGS,0x50
    dw CMD_EOF << 8

Mode0PageTable:
    times 16 dd 0x0

Mode1PageTable:
    times 4  dd 0x0, (350*640*4) / 8

ModeTable:
    dw mode0InitSequence, Mode0PageTable, 640-1, 480-1
    dw mode1InitSequence, Mode1PageTable, 640-1, 350-1

; Function computes the current draw offset.
; Pass the page number in ax
; The offset is returned in dx:ax.
getCurrentDrawOffset:
    mov bl, BYTE [modeToUse]
    xor bh,bh
    times 3 shl bx, 1
    add bx, ModeTable
    mov bx, [bx+2] ; Load the address of the PageTable for the current mode
    times 2 shl ax, 1
    add bx, ax
    mov ax, [bx]
    mov dx, [bx+2]
    and dx, 0x3
    ret

init:
    push ds
    pop es

    mov BYTE [$stat], grOk ;All ok for now
    mov ah, 0
    mov al, 8
    int 0x10

    mov bl, [modeToUse]
    xor bh,bh
    times 3 shl bx,1
    add bx, ModeTable
    mov si, [bx]


    push bx
    call  nec_cmd_exec
    pop bx

    mov ax, [bx + 4]
    mov WORD [$xres], ax
    mov WORD [$xefres], ax
    mov ax, [bx + 6]
    mov WORD [$yres], ax
    mov WORD [$yefres],ax
    xor ax,ax
    mov [activePage], ax

    ret

post:
    mov BYTE [$stat], grOk ;All ok for now
    xor ah,0
    mov al,3
    int 0x10
    ret

clearNecSequencePrepare:
    ;@TODO: Set Color is missing here
    dw SET_NEC_CURSOR,0,0     ; Move cursor to 0,0
    dw SET_NEC_MASK_REGISTER, 0xffff
    dw CMD_EOF << 8

clearNecClearLine:
    dw CMD_COL << 8  | 2<<8 | FIGS
    db 2 ; LR, TB
    dw 15 ; 15 Words
    db 0 ; Align
    dw CMD_COL << 8 | 15<<8 | WDAT | 2, 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

    dw CMD_COL << 8  | 2<<8 | FIGS
    db 2 ; LR, TB
    dw 15 ; 15 Words
    db 0 ; Align
    dw CMD_COL << 8 | 15<<8 | WDAT | 2, 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

    dw CMD_COL << 8  | 2<<8 | FIGS
    db 2 ; LR, TB
    dw 15 ; 15 Words
    db 0 ; Align
    dw CMD_COL << 8 | 15<<8 | WDAT | 2, 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

    dw CMD_COL << 8  | 2<<8 | FIGS
    db 2 ; LR, TB
    dw 15 ; 15 Words
    db 0 ; Align
    dw CMD_COL << 8 | 15<<8 | WDAT | 2, 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

    dw CMD_COL << 8  | 2<<8 | FIGS
    db 2 ; LR, TB
    dw 15 ; 15 Words
    db 0 ; Align
    dw CMD_COL << 8 | 15<<8 | WDAT | 2, 1,1,1,1,1,1,1,1,1,1,1,1,1,1,1

    dw CMD_COL << 8  | 2<<8 | FIGS
    db 2 ; LR, TB
    dw 5 ; 8 Words
    db 0 ; Align
    dw CMD_COL << 8 | 5<<8 | WDAT | 2, 0,0,0,0,0

    dw CMD_EOF << 8
clearNecSequenceFinish:
    dw SET_NEC_CURSOR,0,0     ; Move cursor to 0,0
    dw SET_NEC_MASK_REGISTER, 0x0101
    dw CMD_EOF << 8

clear:
    mov BYTE [$stat], grOk ;All ok for now
    mov si, clearNecSequencePrepare
    call nec_cmd_exec
    mov cx,[$yres]
    add cx, 1
    clear_LineLoop:
        push cx
        mov si, clearNecClearLine
        call nec_cmd_exec
        pop cx
    loop clear_LineLoop
    mov si, clearNecSequenceFinish
    call nec_cmd_exec
    xor ax,ax
    mov [curX], ax
    mov [curY], ax
    ret
