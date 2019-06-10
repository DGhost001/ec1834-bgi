init:
    mov WORD [$stat], grOk ;All ok for now
    mov ah, 0
    mov al, 8
    int 0x10
    ret

post:
    mov WORD [$stat], grOk ;All ok for now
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
    mov WORD [$stat], grOk ;All ok for now
    mov si, clearNecSequencePrepare
    call nec_cmd_exec
    mov cx,480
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
