; Filled rectangles

SOLID_FILL equ 1

fill_style:         dw WRITE_NEC_PRAM_64bit | 8, 0, 0, 0, 0
                    dw CMD_END

fill_sequence:
fill_param:         dw SET_GDC_GCHAR_PARAM, 0b00010110, 0, 0, 0 ; from right to left
fill_cursor:        dw SET_NEC_CURSOR, 0, 0
                    dw SET_NEC_MASK_REGISTER, 0
                    dw CMD_END

patbar: ; pattern bar without outline, (ax,bx,cx,dx) = x0,y0,x1,y1
    mov BYTE [$stat], grOk
    cmp ax, cx
    jge patbar_x_sorted
    xchg ax, cx
patbar_x_sorted:            ; ax = right, cx = left
    cmp bx, dx
    jle patbar_y_sorted
    xchg bx, dx
patbar_y_sorted:            ; bx = top, dx = bottom
    cmp BYTE [curFillStyle], SOLID_FILL
    ja patbar_pattern
    push ax
    mov al, [curFillColor]
    je patbar_solid
    mov al, 0               ; EMPTY_FILL: the background
patbar_solid:
    mov [solid_colour], al
    pop ax
    jmp solid_bar

patbar_pattern:
    neg cx
    add cx, ax
    inc cx
    sub dx, bx
    mov si, fill_param
    mov [si + 3], dx        ; DC = rows - 1
    mov [si + 5], cx        ; D  = pixels in a row
    mov [si + 7], cx        ; D2 = D

    ; The GDC takes the pattern from its last byte to the first for the rows
    ; from top to bottom, and bit 0 for the first pixel, at the right edge. The
    ; pattern is aligned to the screen, with bit 7 for the leftmost pixel.
    push ax
    push bx
    mov cl, al
    not cl
    and cl, 7               ; 7 - right edge
    mov al, [curFillStyle]
    xor ah, ah
    times 3 shl ax, 1
    add ax, default_fill_styles
    mov si, ax
    mov di, fill_style + 2 + 7
    patbar_row:
        and bx, 7
        mov al, [bx + si]
        ror al, cl
        mov [di], al
        inc bx
        dec di
        cmp di, fill_style + 2
        jae patbar_row
    pop bx
    pop ax
    mov si, fill_cursor
    call set_cursor         ; the upper right corner

    mov dl, [curFillColor]
    mov si, fill_sequence
    mov di, fill_style
    mov bx, solid_pattern   ; gaps get the colour 0
    mov ax, MODE_REPLACE << 8 | GCHRD
    jmp draw_planes
