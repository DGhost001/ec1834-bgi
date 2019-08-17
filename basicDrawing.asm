move_nec_cmd:
    dw SET_NEC_CURSOR,0,0     ; Move cursor to 0,0
    dw SET_NEC_MASK_REGISTER, 0x0
    dw CMD_EOF << 8

putpixel_nec_seq:       dw CMD_DFI << 8 ; Wait for the GDC to finish the previous operation
move_put_pixel_nec_cmd: dw SET_NEC_CURSOR,0,0     ; Move cursor to 0,0
                        dw SET_NEC_MASK_REGISTER, 0x0
                        dw CMD_COL << 8  | 0<<8 | FIGS
                        dw SET_GDC_COLOR_PLANE_1
put_pixel_draw_mode_1:  dw SET_NEC_SET_MODE
                        dw START_NEC_DRAWING
                        dw CMD_CPY <<8 | 5, move_put_pixel_p2, move_put_pixel_nec_cmd
                        ;--- Plane 2
                        dw CMD_DFI<< 8
move_put_pixel_p2:      dw SET_NEC_CURSOR,0,0     ; Move cursor to 0,0
                        dw SET_NEC_MASK_REGISTER, 0x0
put_pixel_draw_mode_2:  dw SET_NEC_SET_MODE
                        dw SET_GDC_COLOR_PLANE_2
                        dw START_NEC_DRAWING
                        dw CMD_CPY <<8 | 5, move_put_pixel_p3, move_put_pixel_nec_cmd
                        ;--- Plane 3
                        dw CMD_DFI<< 8
move_put_pixel_p3:      dw SET_NEC_CURSOR,0,0     ; Move cursor to 0,0
                        dw SET_NEC_MASK_REGISTER, 0x0
put_pixel_draw_mode_3:  dw SET_NEC_SET_MODE
                        dw SET_GDC_COLOR_PLANE_3
                        dw START_NEC_DRAWING
                        dw CMD_CPY <<8 | 5, move_put_pixel_p4, move_put_pixel_nec_cmd
                        ;--- Plane 4
                        dw CMD_DFI<< 8
move_put_pixel_p4:      dw SET_NEC_CURSOR,0,0     ; Move cursor to 0,0
                        dw SET_NEC_MASK_REGISTER, 0x0
put_pixel_draw_mode_4:  dw SET_NEC_SET_MODE
                        dw SET_GDC_COLOR_PLANE_4
                        dw START_NEC_DRAWING

                        dw CMD_EOF << 8

move_p: ; set c.p. (ax,bx) = (x,y)
    mov [curX], ax
    mov [curY], bx
    mov dx,ax
    and dx,7
    mov cl, 4
    shl dl, cl
    dec cl
    shr ax, cl
    ; At this point dx contains the in word pixel address
    ; an ax contains the word in row address
    xchg ax,bx
    push dx
    mov dx,80
    mul dx ; Now DX:AX contain the begin of row word address
    add ax,bx ; Now DX:AX contain the Pixel Word address
    pop bx
    and dl,3
    add bl, dl; The upper part of the Pixel word is now combined with the pixel address
    mov [si+2], ax
    mov [si+4], bx
    mov cl,4
    shr bl,cl
    mov cl,bl
    mov ax,0x0101 ; A Good pixel mask for the first pixel
    shl ax,cl     ; Move the mask to the correct pixel
    mov [si+8], ax

    mov ax, [activePage]
    call getCurrentDrawOffset ; Now get the current draw offset
    add [si+2], ax
    add [si+4], dx

    ret

move:
    mov BYTE [$stat], grOk ;All ok for now
    mov si, move_nec_cmd
    call move_p
    call nec_cmd_exec
    ret


putpix: ; put (dl) to pixel @(ax,bx)
    push ds
    pop es
    mov BYTE [$stat], grOk ;All ok for now
    mov si, move_put_pixel_nec_cmd
    call move_p

    mov dl, [curColor]
    enablePlane dl, 1, put_pixel_draw_mode_1
    enablePlane dl, 2, put_pixel_draw_mode_2
    enablePlane dl, 3, put_pixel_draw_mode_3
    enablePlane dl, 4, put_pixel_draw_mode_4

    mov si, move_put_pixel_nec_cmd
    call nec_cmd_exec
    ret
