; Images. The memory has the format of Borland's VGA driver: width - 1 and
; height - 1 in words, then for each row the planes 3, 2, 1, 0, in whole bytes
; with bit 7 on the left. The video RAM has bit 0 on the left.

mirror_table:                   ; a byte with its bits in reverse order
%assign i 0
%rep 256
    db (i & 1) << 7 | (i & 2) << 5 | (i & 4) << 3 | (i & 8) << 1 | (i & 16) >> 1 | (i & 32) >> 3 | (i & 64) >> 5 | (i & 128) >> 7
%assign i i + 1
%endrep

image_ptr       dd 0            ; the next row in memory
image_address   dw 0            ; its first word in the video RAM
image_rows      dw 0
image_bytes     dw 0            ; of a row and plane in memory
image_words     dw 0            ; of a row in the video RAM
image_shift     db 0            ; pixels before the image in the first word
image_first     db 0            ; bits of the image in the first word
image_last      db 0            ; and in the last
image_op        db 0            ; 0 copy, 1 XOR, 2 OR, 3 AND, 4 NOT

; Set the variables above for the image es:[bx] at (cx,dx). Carry set if it is
; wider than the screen. Changes AX, BX, CX, DX.
image_setup:
    mov [image_shift], cl
    and BYTE [image_shift], 7
    mov ax, [es:bx]
    push ax
    times 3 shr ax, 1
    inc ax
    mov [image_bytes], ax
    mov ax, [es:bx + 2]
    inc ax
    mov [image_rows], ax
    add bx, 4
    mov [image_ptr], bx
    mov [image_ptr + 2], es
    mov ax, cx
    mov bx, dx
    call word_address
    mov [image_address], ax

    pop ax
    cmp ax, 640
    jae image_too_wide
    mov cl, [image_shift]
    xor ch, ch
    add ax, cx                  ; the last pixel, from the first word on
    mov bl, 0xff
    shl bl, cl
    mov [image_first], bl
    mov cx, ax
    times 3 shr ax, 1
    inc ax
    mov [image_words], ax
    not cl
    and cl, 7
    mov bh, 0xff
    shr bh, cl
    mov [image_last], bh
    cmp ax, 1
    jne image_two_words
    and bl, bh
    mov [image_first], bl
    mov [image_last], bl
image_two_words:
    cmp ax, ROW_WORDS + 1       ; carry set if it fits
    cmc
    ret
image_too_wide:
    stc
    ret

; Next row in the video RAM. ZF set after the last one
image_next_row:
    add WORD [image_address], ROW_WORDS
    dec WORD [image_rows]
    ret

savebitmap: ; copy the pixels from (cx,dx) on to es:[bx]
    mov BYTE [$stat], grOk
    call image_setup
    jc image_error
    save_row:
        mov ax, [image_address]
        mov cx, [image_words]
        call read_row
        mov si, row_planes + 3 * ROW_WORDS
        les di, [image_ptr]
        mov cl, [image_shift]
        mov bx, mirror_table
        save_plane:
            push si
            mov dx, [image_bytes]
            save_byte:
                mov ax, [si]
                inc si
                shr ax, cl
                xlatb
                stosb
                dec dx
                jnz save_byte
            pop si
            sub si, ROW_WORDS
            cmp si, row_planes
            jae save_plane
        mov [image_ptr], di
        call image_next_row
        jnz save_row
    ret

image_error:
    mov BYTE [$stat], grError
    ret

; In graphics mode only bit 0 of the data of WDAT counts, for all its pixels.
; The picture therefore goes into the MASK register, and WDAT sets, clears or
; inverts the pixels of the mask. The GDC goes down word by word, as going to
; the right needs a full mask.

; WDAT modes and what is done with the bits, for the operations
image_modes:    db MODE_SET, MODE_XOR, MODE_SET, MODE_CLEAR, MODE_SET
image_invert:   db 0, 0, 0, 0xff, 0xff
image_clear:    db 1, 0, 0, 0, 1            ; the area is cleared first

image_mode      db 0                        ; from the tables
image_xor       dw 0
image_clears    db 0
image_start     dw 0                        ; next column in memory
column_left     dw 0                        ; words still to do in a row
column_mask     dw 0                        ; pixels of the image, both planes
column_data     dw 0
column_old_data dw 0                        ; what is in the MASK register

column_clear:
column_clear_adr:   dw SET_NEC_CURSOR, 0, 0
                    dw SET_NEC_MASK_REGISTER
column_clear_mask:  dw 0
                    dw CMD_NEC | 3<<8 | FIGS
                    db 0                    ; downwards
column_clear_rows:  dw 0
                    db 0
                    dw CMD_NEC | 2<<8 | WDAT | MODE_CLEAR, 0xffff
                    dw CMD_END

column_begin:
column_adr:         dw SET_NEC_CURSOR, 0, 0
                    dw CMD_NEC | 3<<8 | FIGS
                    db 0, 0, 0, 0           ; downwards, each word once
                    dw CMD_END

restorebitmap: ; draw the image es:[bx] at (cx,dx) with the operation (al)
    mov BYTE [$stat], grOk
    cmp al, 4
    ja image_error
    mov [image_op], al
    call image_setup
    jc image_error
    mov bl, [image_op]
    xor bh, bh
    mov al, [bx + image_modes]
    or al, WDAT
    mov [image_mode], al
    mov al, [bx + image_invert]
    mov ah, al
    mov [image_xor], ax
    mov al, [bx + image_clear]
    mov [image_clears], al
    mov ax, [image_rows]
    dec ax
    mov [column_clear_rows], ax

    mov al, PLANES_23 | PLANES_BOTH
    mov si, [image_ptr]                     ; planes 3 and 2
    call restore_group
    mov al, PLANES_01 | PLANES_BOTH
    mov si, [image_bytes]
    shl si, 1
    add si, [image_ptr]                     ; planes 1 and 0

; Draw the two planes of the group AL, which are at es:[si]
restore_group:
    mov [image_start], si
    push ax
    call gdc_fence                          ; before the planes change
    pop ax
    mov dx, colCtrlPort
    out dx, al
    mov ax, [image_address]
    mov [column_adr + 2], ax
    mov ax, [image_words]
    mov [column_left], ax
    mov al, [image_first]
    restore_column:                         ; AL = pixels of the image
        cmp WORD [column_left], 1
        jne restore_not_last
        and al, [image_last]
    restore_not_last:
        mov ah, al
        mov [column_mask], ax
        cmp BYTE [image_clears], 0
        je restore_no_clear
        mov [column_clear_mask], ax
        mov ax, [column_adr + 2]
        mov [column_clear_adr + 2], ax
        mov si, column_clear
        call nec_cmd_exec
    restore_no_clear:
        mov si, column_begin
        call nec_cmd_exec
        call draw_column
        inc WORD [image_start]
        inc WORD [column_adr + 2]
        mov al, 0xff
        dec WORD [column_left]
        jnz restore_column
    ret

; Draw one column of words. The rows need up to 6 bytes each, which are sent
; at once when the FIFO is empty. Changes all registers but ES and BP.
draw_column:
    push bp
    mov si, [image_start]
    mov bp, [image_bytes]
    mov di, [image_rows]
    mov cl, [image_shift]
    mov bx, mirror_table
    mov WORD [column_old_data], 0
    column_row:
        mov ah, [es:si - 1]                 ; at the edges this may be outside
        mov al, [es:si]                     ; of the image: masked below
        shr ax, cl
        xlatb
        mov ch, al                          ; high byte, plane 3 or 1
        add si, bp
        mov ah, [es:si - 1]
        mov al, [es:si]
        shr ax, cl
        xlatb                               ; low byte, plane 2 or 0
        mov ah, ch
        add si, bp
        add si, bp
        add si, bp
        xor ax, [image_xor]
        and ax, [column_mask]
        mov [column_data], ax
        mov dx, necStatusPort
        column_wait:
            in al, dx
            test al, STATUS_FIFO_EMPTY
            jz column_wait
        mov ax, [column_data]
        or ax, ax
        jz column_send                      ; only moves on to the next row
        cmp ax, [column_old_data]
        je column_same
        mov [column_old_data], ax
        mov dl, necCmdPort & 0xff
        mov al, MASK
        out dx, al
        mov dl, necFifoInPort & 0xff
        mov al, [column_data]
        out dx, al
        mov al, ah
        out dx, al
    column_same:
        mov ah, 0xff
    column_send:
        mov dl, necCmdPort & 0xff
        mov al, [image_mode]
        out dx, al
        mov dl, necFifoInPort & 0xff
        mov al, ah
        out dx, al
        out dx, al
        dec di
        jnz column_row
    pop bp
    ret
