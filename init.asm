mode0InitSequence:
    dw CMD_END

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
    dw CMD_END

Mode0PageTable:
    times 16 dd 0x0

Mode1PageTable:
    times 4  dd 0x0, 0x50*350

ModeTable:
    dw mode0InitSequence, Mode0PageTable, 640-1, 480-1
    dw mode1InitSequence, Mode1PageTable, 640-1, 350-1

; Offset of the page AX in the current mode, returned in DX:AX. Changes BX.
getPageOffset:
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
    mov [pageOffset], ax
    mov [pageOffset + 2], ax

    ret

post:
    call gdc_fence
    mov BYTE [$stat], grOk ;All ok for now
    xor ah,0
    mov al,3
    int 0x10
    ret

CLEAR_WORDS equ 16000       ; the GDC's counter has 14 bits

clear_sequence:             ; whole words, so all planes can be written at once
                    dw CMD_FENCE
                    dw SET_GDC_COLOR_PLANE_ALL
clear_cursor:       dw SET_NEC_CURSOR, 0, 0
                    dw SET_NEC_MASK_REGISTER, 0xffff
                    dw CMD_END

clear_block:        dw CMD_NEC | 3<<8 | FIGS
                    db 2                        ; along the line
clear_count:        dw 0                        ; words - 1
                    db 0                        ; fills up the last word
                    dw CMD_NEC | 2<<8 | WDAT | MODE_CLEAR, 0xffff
                    dw CMD_END

clear:
    mov BYTE [$stat], grOk
    xor ax, ax
    mov [curX], ax
    mov [curY], ax
    mov ax, [pageOffset]
    mov [clear_cursor + 2], ax
    mov ax, [pageOffset + 2]
    mov [clear_cursor + 4], ax
    mov si, clear_sequence
    call nec_cmd_exec
    mov ax, [$yres]
    inc ax
    mov dx, 80
    mul dx                  ; words of a page
    clear_next:
        mov cx, CLEAR_WORDS
        cmp ax, cx
        jae clear_send
        mov cx, ax
    clear_send:
        sub ax, cx
        push ax
        dec cx
        mov [clear_count], cx
        mov si, clear_block
        call nec_cmd_exec
        pop ax
        or ax, ax
        jnz clear_next
    ret
