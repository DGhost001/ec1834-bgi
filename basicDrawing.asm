; Current position and single pixels

solid_pattern:      dw WRITE_NEC_PRAM_64bit | 8, 0xffff, 0xffff, 0xffff, 0xffff
                    dw CMD_END

pixel_pattern:      dw WRITE_NEC_PRAM_16bit | 8, 0xffff
                    dw CMD_END

; All parameters are needed: the GDC still has those of a pattern before
pixel_sequence:     dw SET_GDC_DOT_PARAM, 0, 0
pixel_cursor:       dw SET_NEC_CURSOR, 0, 0
                    dw SET_NEC_MASK_REGISTER, 0
                    dw CMD_END

; Address of the pixel (AX,BX) = (x,y) of the active page in AX. Changes BX, DX.
word_address:
    times 3 shr ax, 1
    xchg ax, bx             ; bx = word in the line
    mov dx, 80
    mul dx
    add ax, bx
    add ax, [pageOffset]    ; below 65536 for every pixel of the screen
    ret

; Put the pixel (AX,BX) = (x,y) of the active page into the commands
; SET_NEC_CURSOR and SET_NEC_MASK_REGISTER at SI. Changes AX, BX, CX, DX.
set_cursor:
    mov cx, ax
    call word_address
    mov [si + 2], ax
    and cx, 7               ; pixel in the word, bit 0 is the leftmost
    mov ax, 0x0101          ; both planes
    shl ax, cl
    mov [si + 8], ax
    times 4 shl cl, 1
    mov [si + 4], cx
    ret

move: ; set c.p. (ax,bx) = (x,y)
    mov BYTE [$stat], grOk
    mov [curX], ax
    mov [curY], bx
    ret

putpix: ; put (dl) to pixel @(ax,bx)
    mov BYTE [$stat], grOk
    push dx
    mov si, pixel_cursor
    call set_cursor
    pop dx
    mov si, pixel_sequence
    mov di, pixel_pattern
    mov bx, di
    mov ax, MODE_SET << 8 | FIGD
    jmp draw_planes
