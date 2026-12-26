; Text in the default font, 8x8 pixels, enlarged 1 to 10 times by the GDC.
; Characters 0 to 127 are in the ROM BIOS. Interrupt vector 1Fh points to the
; others, as on every PC; without it they are left out.

ROM_FONT_SEG equ 0xf000
ROM_FONT_OFS equ 0xfa6e
HIGH_FONT    equ 0x1f * 4       ; address of the vector

textZoom     db 1
textSize     dw 8               ; pixels of a character box
textVertical db 0
clipLeft     dw 0
clipTop      dw 0
clipRight    dw 0
clipBottom   dw 0

text_zoom:          dw CMD_NEC | 1<<8 | ZOOM
text_zoom_value:    dw 0
                    dw CMD_END

text_pattern:       dw WRITE_NEC_PRAM_64bit | 8, 0, 0, 0, 0
                    dw CMD_END

text_sequence:
                    dw SET_GDC_GCHAR_PARAM
text_direction:     db 0
                    dw 8 - 1, 8, 8          ; rows - 1, pixels in a row
                    db 0
text_cursor:        dw SET_NEC_CURSOR, 0, 0
                    dw SET_NEC_MASK_REGISTER, 0
                    dw CMD_END

setclip: ; (ax,bx)-(cx,dx) = viewport, or the screen if clipping is off
    mov BYTE [$stat], grOk
    mov [clipLeft], ax
    mov [clipTop], bx
    mov [clipRight], cx
    mov [clipBottom], dx
    ret

tstyle: ; (ah) = 1: upwards, (bx,cx) = size. Returns the size used in bx, cx
    mov BYTE [$stat], grOk
    mov [textVertical], ah
    mov ax, cx
    mov cl, 3
    shr ax, cl
    jnz tstyle_not_zero
    inc ax
tstyle_not_zero:
    cmp ax, 16              ; the most the GDC can do
    jbe tstyle_not_big
    mov ax, 16
tstyle_not_big:
    mov [textZoom], al
    shl ax, cl
    mov [textSize], ax
    mov bx, ax
    mov cx, ax
    ret

textsize: ; es:[bx] = text of (cx) characters. Returns width and height in bx, cx
    mov BYTE [$stat], grOk
    mov ax, [textSize]
    mul cx
    mov bx, ax
    mov cx, [textSize]
    ret

text: ; es:[bx] = text of (cx) characters, the c.p. is the upper left corner
    mov BYTE [$stat], grOk
    jcxz text_nothing
    push bx
    push cx
    mov al, [textZoom]
    dec al
    call text_set_zoom
    pop cx
    pop si
    mov ax, [curX]
    mov bx, [curY]
    mov BYTE [text_direction], 0b00010110   ; from right to left
    cmp BYTE [textVertical], 0
    je text_char
    mov BYTE [text_direction], 0b00010000   ; downwards
    push ax
    mov ax, cx              ; the first character is the lowest
    dec ax
    mul WORD [textSize]
    add bx, ax
    pop ax
    text_char:              ; (ax,bx) = upper left corner of the character
        push ax
        push bx
        push cx
        push si
        push es
        call draw_char
        pop es
        pop si
        pop cx
        pop bx
        pop ax
        inc si
        mov dx, [textSize]
        cmp BYTE [textVertical], 0
        jne text_up
        add ax, dx
        loop text_char
        jmp text_end
    text_up:
        sub bx, dx
        loop text_char
text_end:
    xor al, al
text_set_zoom:
    mov [text_zoom_value], al
    mov si, text_zoom
    call nec_cmd_exec
text_nothing:
    ret

; Draw the character es:[si] at (ax,bx), if all of it is inside the viewport
draw_char:
    mov dx, [textSize]
    dec dx
    cmp ax, [clipLeft]
    jl text_nothing
    cmp bx, [clipTop]
    jl text_nothing
    mov cx, ax
    add cx, dx
    cmp cx, [clipRight]
    jg text_nothing
    add dx, bx
    cmp dx, [clipBottom]
    jg text_nothing
    cmp BYTE [textVertical], 0
    jne draw_char_corner
    mov ax, cx              ; starts in the upper right corner
draw_char_corner:           ; upwards: in the upper left
    push ax
    push bx

    es lodsb
    mov ah, 0
    mov si, ROM_FONT_OFS
    mov dx, ROM_FONT_SEG
    cmp al, 128
    jb draw_char_rom
    sub al, 128
    xor dx, dx
    mov es, dx
    les si, [es:HIGH_FONT]
    mov dx, es
draw_char_rom:
    or dx, dx
    jz draw_char_empty
    mov es, dx
    times 3 shl ax, 1
    add si, ax
    mov di, text_pattern + 2 + 7
    mov cx, 8
    xor ah, ah
    draw_char_row:
        es lodsb
        mov [di], al
        or ah, al
        dec di
        loop draw_char_row
    or ah, ah
    jz draw_char_empty
    pop bx
    pop ax
    mov si, text_cursor
    call set_cursor
    mov dl, [curColor]
    mov si, text_sequence
    mov di, text_pattern
    mov bx, di
    mov ax, MODE_SET << 8 | GCHRD
    jmp draw_planes
draw_char_empty:
    pop bx
    pop ax
    ret
