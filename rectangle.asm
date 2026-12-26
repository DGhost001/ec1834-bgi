; Filled rectangles

fill_sequence:
fill_style:         dw WRITE_NEC_PRAM_64bit | 8, 0, 0, 0, 0
fill_repeat:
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
    neg cx
    add cx, ax
    sub dx, bx
    dec dx
    jns patbar_high
    xor dx, dx
patbar_high:
    mov si, fill_param
    mov [si + 3], dx        ; DC = rows - 1
    mov [si + 5], cx        ; D  = pixels in a row
    mov [si + 7], cx        ; D2 = D
    mov si, fill_cursor
    call set_cursor         ; the upper right corner

    push es
    push ds
    pop es
    mov al, [curFillStyle]
    xor ah, ah
    times 3 shl ax, 1
    add ax, default_fill_styles
    mov si, ax
    mov di, fill_style + 2
    times 4 movsw
    pop es

    mov dl, [curFillColor]
    mov si, fill_sequence
    mov di, fill_repeat
    mov al, GCHRD
    jmp draw_planes
