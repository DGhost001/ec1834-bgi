; Filled rectangles

SOLID_FILL equ 1

fill_style:         dw WRITE_NEC_PRAM_64bit | 8, 0, 0, 0, 0
                    dw CMD_END

; In graphics mode the GDC draws an area pixel by pixel, with one bit of the
; pattern at a time. In mixed mode it writes all 16 bits of the pattern register
; at once, as far as the mask allows: then an area is made of whole words, with 8
; pixels of two planes. SYNC with only its first byte changes the mode, and
; nothing else. The real EC 1834 shows a steady picture meanwhile, 86Box does not
; (ticket 26).
MIXED_MODE equ SYNC_MODE & ~2
fill_mixed:         dw CMD_NEC | 1<<8 | SYNC, MIXED_MODE, CMD_END
fill_graphics:      dw CMD_FENCE
                    dw CMD_NEC | 1<<8 | SYNC, SYNC_MODE, CMD_END

; A bar has up to three areas: the words at the left and at the right edge, if
; they are not all inside, and those between. The mask turns when the GDC goes to
; the left or right, so an area with a mask must not be wider than one word. The
; edges also need a pass for each group of planes, see planes.asm; whole words may
; be written to all planes at once.
AREA_CURSOR equ 2                   ; offsets
AREA_MASK   equ 8
AREA_ROWS   equ 13
AREA_WIDTH  equ 15
AREA_WIDTH2 equ 17
AREA_SIZE   equ 22
fill_edges:         times AREA_SIZE * 2 + 2 db 0
fill_middle:        times AREA_SIZE + 2 db 0

; Bars with fewer pixels are drawn pixel by pixel: that takes fewer commands
MIN_WORD_FILL equ 128
fill_sequence:
fill_param:         dw SET_GDC_GCHAR_PARAM, 0b00010110, 0, 0, 0 ; from right to left
fill_cursor:        dw SET_NEC_CURSOR, 0, 0
                    dw SET_NEC_MASK_REGISTER, 0
                    dw CMD_END
fill_rows           dw 0            ; rows - 1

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
    sub dx, bx
    mov [fill_rows], dx
    cmp dx, MIN_WORD_FILL
    jae patbar_large
    push ax
    push cx
    push dx
    neg cx
    add cx, ax
    inc cx                      ; CX = pixels in a row
    mov ax, dx
    inc ax
    mul cx
    or dx, dx
    jnz patbar_many
    cmp ax, MIN_WORD_FILL
patbar_many:
    pop dx
    pop ax                      ; left
    jae patbar_not_small
    pop ax                      ; right
    jmp patbar_pixels
patbar_not_small:
    mov cx, ax
    pop ax
patbar_large:
    push ax
    push bx
    push cx

    ; The GDC takes the pattern from its last byte to the first for the rows from
    ; top to bottom. In the video RAM bit 0 is the leftmost pixel, in the pattern
    ; it is bit 7.
    mov al, [curFillStyle]
    xor ah, ah
    times 3 shl ax, 1
    add ax, default_fill_styles
    mov si, ax
    mov di, fill_style + 2 + 7
    patbar_row:
        and bx, 7
        mov al, [bx + si]
        mov cx, 8
        patbar_turn:
            shr al, 1
            rcl ah, 1
            loop patbar_turn
        mov [di], ah
        inc bx
        dec di
        cmp di, fill_style + 2
        jae patbar_row
    pop dx                      ; left
    pop bx
    pop ax                      ; right

    mov cl, al
    not cl
    and cl, 7
    mov ch, 0xff
    shr ch, cl                  ; CH = pixels in the last word
    push cx
    mov cl, dl
    and cl, 7
    mov ch, 0xff
    shl ch, cl                  ; CH = pixels in the first word
    mov si, cx
    mov cl, 3
    shr ax, cl
    shr dx, cl
    sub ax, dx
    mov bp, ax                  ; BP = words - 1
    mov ax, dx
    times 3 shl ax, 1
    call word_address           ; AX = the first word
    pop cx                      ; CH = last, DH = first mask
    mov dx, si
    mov di, fill_edges
    or bp, bp
    jnz patbar_words
    and ch, dh                  ; both edges are in one word
    mov dh, 0xff
    jmp patbar_right
patbar_words:
    cmp dh, 0xff
    je patbar_right
    mov bx, 1
    call add_area
    inc ax
    dec bp
patbar_right:
    cmp ch, 0xff
    je patbar_middle
    mov dh, ch
    mov bx, 1
    push ax
    add ax, bp
    call add_area
    pop ax
    dec bp
patbar_middle:
    mov WORD [di], CMD_END
    mov WORD [fill_middle], CMD_END
    or bp, bp
    js patbar_draw
    mov di, fill_middle
    mov dh, 0xff
    mov bx, bp
    inc bx
    add ax, bp                  ; the GDC starts at the right
    call add_area
    mov WORD [di], CMD_END

patbar_draw:
    call gdc_fence
    mov si, fill_mixed
    call nec_cmd_exec
    cmp WORD [fill_edges], CMD_END
    je patbar_whole_words
    mov dl, [curFillColor]
    mov si, empty_sequence
    mov di, fill_style
    mov bx, solid_pattern       ; gaps get the colour 0
    mov cx, draw_fill_edges
    mov ax, MODE_REPLACE << 8 | DRAW_CALL
    call draw_planes
patbar_whole_words:
    cmp WORD [fill_middle], CMD_END
    je patbar_end

    ; The passes are those of solid areas: the planes to set get the pattern, with
    ; 0 in its gaps
    mov al, BLOCK_ENTRY
    mul BYTE [curFillColor]
    add ax, block_passes
    mov di, ax
    mov cx, BLOCK_ENTRY / 2
    patbar_pass:
        push cx
        call gdc_fence          ; before the planes change
        mov al, [di]
        mov dx, colCtrlPort
        out dx, al
        mov si, fill_style
        mov al, WDAT | MODE_REPLACE
        cmp BYTE [di + 1], WDAT | MODE_SET
        je patbar_mode
        mov si, solid_pattern
        mov al, WDAT | MODE_CLEAR
    patbar_mode:
        push ax
        call nec_cmd_exec
        pop ax
        call gdc_command
        mov si, fill_middle
        call nec_cmd_exec
        pop cx
        inc di
        inc di
        cmp BYTE [di], 0
        loopne patbar_pass
patbar_end:
    mov si, fill_graphics
    jmp nec_cmd_exec

; Called by draw_pass, with the planes selected and the drawing mode in CL
draw_fill_edges:
    mov al, cl
    call gdc_command
    mov si, fill_edges
    jmp nec_cmd_exec

; Add an area at DI: BX words to the left from the address AX on, with the
; pixels DH of each word. Changes BX.
add_area:
    mov WORD [di], SET_NEC_CURSOR
    mov [di + AREA_CURSOR], ax
    mov WORD [di + AREA_CURSOR + 2], 0
    mov WORD [di + AREA_CURSOR + 4], SET_NEC_MASK_REGISTER
    mov [di + AREA_MASK], dh
    mov [di + AREA_MASK + 1], dh
    mov WORD [di + AREA_MASK + 2], SET_GDC_GCHAR_PARAM
    mov BYTE [di + AREA_ROWS - 1], 0b00010110
    mov [di + AREA_WIDTH], bx
    mov [di + AREA_WIDTH2], bx
    mov bx, [fill_rows]
    mov [di + AREA_ROWS], bx
    mov WORD [di + AREA_SIZE - 2], CMD_NEC | GCHRD
    add di, AREA_SIZE
    ret

; The same pixel by pixel: DX = rows - 1, CX = pixels in a row
patbar_pixels:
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
    patbar_pixel_row:
        and bx, 7
        mov al, [bx + si]
        ror al, cl
        mov [di], al
        inc bx
        dec di
        cmp di, fill_style + 2
        jae patbar_pixel_row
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
