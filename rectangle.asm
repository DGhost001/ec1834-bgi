; This file implements the rectangle drawing and filling with the NEC controller


rectangle:
                            dw CMD_DFI<<8
rect_draw_plane_1:          dw SET_GDC_RECT_PARAM, 3, 0, 0, 0xFFFF, 0
rect_draw_move_1:           dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
rect_draw_mode_1:           dw SET_NEC_MASK_MODE
rect_draw_style:            dw WRITE_NEC_PRAM_16bit | 8,0x0
                            dw SET_GDC_COLOR_PLANE_1
                            dw START_NEC_DRAWING
                            dw CMD_CPY <<8 | 11, rect_draw_plane_2, rect_draw_plane_1
                            dw CMD_DFI<<8

rect_draw_plane_2:          dw SET_GDC_RECT_PARAM, 3, 0, 0, 0xFFFF, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
rect_draw_mode_2:           dw SET_NEC_MASK_MODE
                            dw SET_GDC_COLOR_PLANE_2
                            dw START_NEC_DRAWING
                            dw CMD_CPY <<8 | 11, rect_draw_plane_3, rect_draw_plane_1
                            dw CMD_DFI<<8

rect_draw_plane_3:          dw SET_GDC_RECT_PARAM, 3, 0, 0, 0xFFFF, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
rect_draw_mode_3:           dw SET_NEC_MASK_MODE
                            dw SET_GDC_COLOR_PLANE_3
                            dw START_NEC_DRAWING
                            dw CMD_CPY <<8 | 11, rect_draw_plane_4, rect_draw_plane_1
                            dw CMD_DFI<<8

rect_draw_plane_4:          dw SET_GDC_RECT_PARAM, 3, 0, 0, 0xFFFF, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
rect_draw_mode_4:           dw SET_NEC_MASK_MODE
                            dw SET_GDC_COLOR_PLANE_4
                            dw START_NEC_DRAWING
                            dw CMD_EOF<<8

filledArea:
                            dw CMD_DFI<<8
                            dw CMD_WFI<<8
fill_draw_plane_1:          dw SET_GDC_GCHAR_PARAM, 0b00010110, 0, 0, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
fill_mode_1:                dw SET_NEC_MASK_MODE
fill_style:                 dw WRITE_NEC_PRAM_64bit | 8,0xffff, 0xffff, 0xffff, 0xffff
                            dw SET_GDC_COLOR_PLANE_1
                            dw START_NEC_FILLING
                            dw CMD_CPY <<8 | 10, fill_draw_plane_2, fill_draw_plane_1

                            dw CMD_DFI<<8
fill_draw_plane_2:          dw SET_GDC_GCHAR_PARAM, 0b00010110, 0, 0, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
fill_mode_2:                dw SET_NEC_MASK_MODE
                            dw CMD_WFI<<8
                            dw SET_GDC_COLOR_PLANE_2
                            dw START_NEC_FILLING
                            dw CMD_CPY <<8 | 10, fill_draw_plane_3, fill_draw_plane_1

                            dw CMD_DFI<<8
fill_draw_plane_3:          dw SET_GDC_GCHAR_PARAM, 0b00010110, 0, 0, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
fill_mode_3:                dw SET_NEC_MASK_MODE
                            dw CMD_WFI<<8
                            dw SET_GDC_COLOR_PLANE_3
                            dw START_NEC_FILLING
                            dw CMD_CPY <<8 | 10, fill_draw_plane_4, fill_draw_plane_1

                            dw CMD_DFI<<8
fill_draw_plane_4:          dw SET_GDC_GCHAR_PARAM, 0b00010110, 0, 0, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
fill_mode_4:                dw SET_NEC_MASK_MODE
                            dw CMD_WFI<<8
                            dw SET_GDC_COLOR_PLANE_4
                            dw START_NEC_FILLING
                            dw CMD_EOF<<8

rect_p:
    push dx
    push ax
    push bx
    sub ax, [curX]
    dec ax
    sub bx, [curY]
    dec bx
    xor dx,dx
    test ax,0x8000
    jz rect_dir_1
       or dx, 0x4
       neg ax
    rect_dir_1:
    test bx,0x8000
    jz rect_dir_2
       or dx, 0x2
       neg bx
       xchg ax,bx
    rect_dir_2:
    or dl, 0b1000000 ; Enable rectangle drawing
    mov [si+2], dl
    mov [si+5], bx
    mov [si+7], ax
    mov [si+9], bx
    pop bx
    pop ax
    pop dx
    mov [curX], ax
    mov [curY], bx
    ret

fill_p:
    push ax
    push bx
    cmp ax, [curX]
    jge fill_p_ge_x
        xchg ax, [curX]
    fill_p_ge_x:
    cmp bx, [curY]
    jle fill_p_le_y
        xchg bx, [curY]
    fill_p_le_y:
    push ax
    push bx
    sub ax, [curX] ; Always positiv
    sub bx, [curY] ; Always negativ
    neg bx
    dec bx
    test bx,0x8000
    jz fill_p_not_zero
       xor bx,bx ; In case there is a 0 pixel high fill area ... in this case draw a line of one pixel
    fill_p_not_zero:
    mov [si+3], bx
    mov [si+5], ax
    mov [si+7], ax
    add si,10
    pop bx
    pop ax
    call move_p
    pop bx
    pop ax
    mov [curX], ax
    mov [curY], bx
    ret

patbar:
    push ds
    pop es
    mov WORD [$stat], grOk ;All ok for now
    xchg ax, cx
    xchg bx, dx
    xchg [curX], cx
    xchg [curY], dx
    push cx
    push dx

    mov si, fill_draw_plane_1
    call fill_p
    mov dl, [curFillColor]
    enablePlaneSet dl, 1, fill_mode_1
    enablePlaneSet dl, 2, fill_mode_2
    enablePlaneSet dl, 3, fill_mode_3
    enablePlaneSet dl, 4, fill_mode_4
    mov al,[curFillStyle]
    xor ah,ah
    times 3 shl ax,1
    mov di, fill_style
    mov si, default_fill_styles
    add di, 2
    add si, ax
    times 4 movsw
    mov si,  filledArea
    call nec_cmd_exec
    pop dx
    pop cx
    mov [curY], dx
    mov [curX], cx
    ret
