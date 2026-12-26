; Lines

; GDC direction. Index: bit 0 = to the left, bit 1 = up, bit 2 = x is the
; longer way
line_dir_table: db 0,7,3,4,1,6,2,5

line_style:         dw WRITE_NEC_PRAM_16bit | 8, 0
                    dw CMD_END

line_sequence:
line_param:         dw SET_GDC_LINE_PARAM, 0, 0, 0, 0, 0
line_cursor:        dw SET_NEC_CURSOR, 0, 0
                    dw SET_NEC_MASK_REGISTER, 0
                    dw CMD_END

line: ; draw to (ax,bx) = (x,y) and move the c.p. there
    mov cx, ax
    mov dx, bx
    xchg ax, [curX]
    xchg bx, [curY]

vect: ; (ax,bx,cx,dx) = x0,y0,x1,y1
    mov BYTE [$stat], grOk
    push ax
    push bx
    sub cx, ax              ; cx = way in x, dx = way in y
    sub dx, bx
    xor bx, bx              ; bx = index of the direction
    or cx, cx
    jns line_right
    neg cx
    or bl, 1
line_right:
    or dx, dx
    jns line_down
    neg dx
    or bl, 2
line_down:
    cmp dx, cx
    jg line_steep
    or bl, 4
    xchg cx, dx
line_steep:                 ; now dx is the longer way, cx the shorter
    mov al, [bx + line_dir_table]
    or al, 0b1000           ; a line
    mov si, line_param
    mov [si + 2], al
    mov [si + 3], dx        ; DC = long
    shl cx, 1
    mov [si + 9], cx        ; D1 = 2 * short
    sub cx, dx
    mov ax, cx              ; D  = 2 * short - long
    shr bl, 1
    shr bl, 1               ; carry: upwards
    sbb ax, 0               ; exactly between two pixels, a line and the same
    mov [si + 5], ax        ; line drawn backwards take the same one
    sub cx, dx
    mov [si + 7], cx        ; D2 = 2 * short - 2 * long
    pop bx
    pop ax
    mov si, line_cursor
    call set_cursor
    mov ax, [lineStyle]
    mov [line_style + 2], ax

    mov dl, [curColor]
    mov si, line_sequence
    mov di, line_style
    mov bx, di
    mov ax, MODE_SET << 8 | FIGD
    jmp draw_planes
