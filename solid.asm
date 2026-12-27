; Solid areas: 8 pixels at a time, by writing whole words

; What to write for each colour: first most planes, and then those that are
; different. Up to 3 times the planes and the mode, 0 = end. Whole words may be
; written to both groups at once, but only to all four planes: the EC 1834
; writes nothing with one plane of both groups (2Dh, 2Eh), and all four with none
; (2Ch). 86Box is different there.
P_ALL  equ 0x2f
P0     equ PLANES_01 | PLANE_LOW
P1     equ PLANES_01 | PLANE_HIGH
P01    equ PLANES_01 | PLANES_BOTH
P2     equ PLANES_23 | PLANE_LOW
P3     equ PLANES_23 | PLANE_HIGH
P23    equ PLANES_23 | PLANES_BOTH
C      equ WDAT | MODE_CLEAR
S      equ WDAT | MODE_SET
BLOCK_ENTRY equ 6
block_passes:
    db P_ALL, C, 0, 0, 0, 0         ; 0
    db P_ALL, C, P0, S, 0, 0
    db P_ALL, C, P1, S, 0, 0
    db P01, S, P23, C, 0, 0
    db P_ALL, C, P2, S, 0, 0
    db P_ALL, C, P0, S, P2, S       ; 5
    db P_ALL, C, P1, S, P2, S
    db P_ALL, S, P3, C, 0, 0
    db P_ALL, C, P3, S, 0, 0
    db P_ALL, C, P0, S, P3, S
    db P_ALL, C, P1, S, P3, S       ; 10
    db P_ALL, S, P2, C, 0, 0
    db P01, C, P23, S, 0, 0
    db P_ALL, S, P1, C, 0, 0
    db P_ALL, S, P0, C, 0, 0
    db P_ALL, S, 0, 0, 0, 0         ; 15

BLOCK_MAX equ 16000             ; words at once, the GDC's counter has 14 bits

block_mask:     dw SET_NEC_CURSOR, 0, 0
                dw SET_NEC_MASK_REGISTER, 0xffff
                dw CMD_END

block_run:      dw CMD_NEC | 2<<8 | CURS    ; 2 bytes: this keeps the mask
block_adr:      dw 0
                dw CMD_NEC | 3<<8 | FIGS
block_dir:      db 0                        ; 0 = down, 2 = to the right
block_count:    dw 0                        ; words - 1
                db 0
block_write:    dw CMD_NEC | 2<<8, 0xffff
                dw CMD_END

block_start     dw 0
block_step      dw 0            ; from one run to the next
block_runs      dw 0
block_rest      dw 0            ; words of a further run, for large blocks

; Fill the CX words from AX on in BX rows with the colour DL.
; Changes AX, BX, CX, DX, SI, DI.
solid_block:
    mov [block_start], ax
    mov WORD [block_rest], 0
    cmp cx, ROW_WORDS
    je block_whole_rows
    cmp cx, bx
    ja block_wide
    mov BYTE [block_dir], 0     ; column by column
    mov WORD [block_step], 1
    mov [block_runs], cx
    dec bx
    mov [block_count], bx
    jmp block_colour
block_wide:                     ; row by row
    mov BYTE [block_dir], 2
    mov WORD [block_step], ROW_WORDS
    mov [block_runs], bx
    dec cx
    mov [block_count], cx
    jmp block_colour
block_whole_rows:               ; one row goes on in the next
    mov BYTE [block_dir], 2
    mov ax, ROW_WORDS
    push dx
    mul bx
    xor dx, dx
    mov cx, BLOCK_MAX
    mov [block_step], cx
    div cx                      ; AX = full runs, DX = rest
    mov [block_runs], ax
    mov [block_rest], dx
    pop dx
    dec cx
    mov [block_count], cx
block_colour:
    mov al, BLOCK_ENTRY
    mul dl
    add ax, block_passes
    mov di, ax
    mov cx, BLOCK_ENTRY / 2
    block_pass:
        push cx
        call gdc_fence          ; before the planes change
        mov al, [di]
        mov dx, colCtrlPort
        out dx, al
        mov al, [di + 1]
        mov [block_write], al
        mov si, block_mask
        call nec_cmd_exec
        mov ax, [block_start]
        mov [block_adr], ax
        mov cx, [block_runs]
        jcxz block_last
        block_next:
            push cx
            mov si, block_run
            call nec_cmd_exec
            mov ax, [block_step]
            add [block_adr], ax
            pop cx
            loop block_next
    block_last:
        cmp WORD [block_rest], 0
        je block_pass_end
        push WORD [block_count]
        mov ax, [block_rest]
        dec ax
        mov [block_count], ax
        mov si, block_run
        call nec_cmd_exec
        pop WORD [block_count]
    block_pass_end:
        pop cx
        inc di
        inc di
        cmp BYTE [di], 0
        loopne block_pass
    ret

; The words at the left and right edge that are only partly in the bar
edge_left:          dw SET_NEC_CURSOR
edge_left_adr:      dw 0, 0
                    dw SET_NEC_MASK_REGISTER
edge_left_mask:     dw 0                    ; 0 = there is none
                    dw CMD_NEC | 3<<8 | FIGS
                    db 0                    ; down
edge_left_rows:     dw 0
                    db 0
edge_left_write:    dw CMD_NEC | 2<<8, 0xffff
                    dw CMD_END
edge_right:         dw SET_NEC_CURSOR
edge_right_adr:     dw 0, 0
                    dw SET_NEC_MASK_REGISTER
edge_right_mask:    dw 0
                    dw CMD_NEC | 3<<8 | FIGS
                    db 0
edge_right_rows:    dw 0
                    db 0
edge_right_write:   dw CMD_NEC | 2<<8, 0xffff
                    dw CMD_END

; Called by draw_pass, with the planes selected and the drawing mode in CL
draw_edges:
    mov [edge_left_write], cl
    mov [edge_right_write], cl
    cmp WORD [edge_left_mask], 0
    je draw_edges_right
    mov si, edge_left
    call nec_cmd_exec
draw_edges_right:
    cmp WORD [edge_right_mask], 0
    je draw_edges_end
    mov si, edge_right
    call nec_cmd_exec
draw_edges_end:
    ret

solid_colour    db 0

; Fill from (CX,BX) to (AX,DX) = right, bottom, sorted, with the colour in
; solid_colour. Changes all registers but ES and BP.
solid_bar:
    sub dx, bx
    mov [edge_left_rows], dx
    mov [edge_right_rows], dx
    inc dx
    push dx                     ; rows
    push cx
    mov di, ax
    mov cl, al
    not cl
    and cl, 7
    mov al, 0xff
    shr al, cl
    mov ah, al
    mov si, ax                  ; SI = pixels in the last word
    pop ax
    mov cl, al
    and cl, 7
    mov dl, 0xff
    shl dl, cl
    mov dh, dl                  ; DX = pixels in the first word
    mov cl, 3
    shr di, cl
    push dx
    mov dx, ax
    shr dx, cl
    sub di, dx                  ; DI = words - 1
    call word_address
    pop dx
    pop bx                      ; BX = rows
    mov cx, di
    inc cx                      ; CX = words, AX = address of the first
    mov [edge_left_adr], ax
    add di, ax
    mov [edge_right_adr], di
    cmp cx, 1
    jne solid_two_words
    and dx, si
    mov si, dx
solid_two_words:
    xor di, di
    mov [edge_left_mask], di
    mov [edge_right_mask], di
    cmp dx, 0xffff
    je solid_left_full
    mov [edge_left_mask], dx
    inc ax
    dec cx
    jz solid_edges
solid_left_full:
    cmp si, 0xffff
    je solid_right_full
    mov [edge_right_mask], si
    dec cx
    jz solid_edges
solid_right_full:
    mov dl, [solid_colour]
    call solid_block
solid_edges:
    mov ax, [edge_left_mask]
    or ax, [edge_right_mask]
    jz solid_end
    mov dl, [solid_colour]
    mov si, empty_sequence
    mov di, si
    mov bx, si
    mov cx, draw_edges
    mov ax, MODE_SET << 8 | DRAW_CALL
    jmp draw_planes
solid_end:
    ret

empty_sequence: dw CMD_END
