
; Dir lookup table
; 0: |dy|>|dx| && dy > 0 && dx > 0 | 0 0 0
; 1: |dy|<|dx| && dy > 0 && dx > 0 | 1 0 0
; 2: |dy|<|dx| && dy < 0 && dx > 0 | 1 1 0
; 3: |dy|>|dx| && dy < 0 && dx > 0 | 0 1 0
; 4: |dy|>|dx| && dy < 0 && dx < 0 | 0 1 1
; 5: |dy|<|dx| && dy < 0 && dx < 0 | 1 1 1
; 6: |dy|<|dx| && dy > 0 && dx < 0 | 1 0 1
; 7: |dy|>|dx| && dy > 0 && dx < 0 | 0 0 1
line_dir_table: db 0,7,3,4,1,6,2,5

line_nec_sequence:
                            dw CMD_COL << 8  | 9<<8 | FIGS, 0, 0, 0, 0, 0
line_nec_sequence_style:    dw WRITE_NEC_PRAM_16bit | 8,0 ; Set line style
                            dw SET_GDC_COLOR_PLANE_ALL
                            dw SET_NEC_CLEAR_MODE
                            dw START_NEC_DRAWING
                            ;--- Second pass
line_nec_sequence_moveback: dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
                            dw SET_NEC_SET_MODE
line_nec_sequence_color1:   dw SET_GDC_COLOR_PLANE
                            dw START_NEC_DRAWING
                            ;--- third pass
line_nec_sequence_moveback2: dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
line_nec_sequence_color2:   dw SET_GDC_COLOR_PLANE
                            dw START_NEC_DRAWING
                            dw CMD_EOF << 8

line_p:
    push ax
    push bx
    sub ax, [curX]
    sub bx, [curY]


    ; Compute the dir and the abs(ax) and abs(bx)
    compute_dir: ; ax = delta x, bx = delta y; return dl = dir; ax=abs(idepAxis) bx=abs(ddepAxis)
    xor dx,dx
    test ax, 0x8000
    jz compute_dir_1
    or dx, 1
    neg ax
    compute_dir_1:
    test bx, 0x8000
    jz compute_dir_2
    or dx, 2
    neg bx
    compute_dir_2:
    cmp bx,ax
    jg compute_dir_3
    or dx, 4
    jmp compute_dir_4
    compute_dir_3:
    xchg bx,ax
    compute_dir_4:
    push ax
    push bx
    mov al, dl
    mov bx, line_dir_table
    xlatb ; Load ds:[bx + al]
    mov dl, al
    pop bx
    pop ax
    or  dl, 0b1000 ; enable line drawing
    mov [si+2], dl
    mov [si+3], ax
    mov dx, bx
    sal dx,1
    mov [si+9], dx
    sub dx, ax
    mov [si+5], dx
    sub bx, ax
    sal bx,1
    mov [si+7], bx
    pop bx
    pop ax
    mov [curX], ax
    mov [curY], bx
    ret

line:
    mov WORD [$stat], grOk ;All ok for now
    push WORD [curX] ; Backup the current x pos
    push WORD [curY] ; Backup the current y pos
    mov si, line_nec_sequence
    call line_p

    mov ax,[lineStyle]
    mov [line_nec_sequence_style+2], ax
    mov si,line_nec_sequence_color1
    mov dl,[curColor]
    call write_color_select_low
    mov si,line_nec_sequence_color2
    call write_color_select_hi
    pop bx
    pop ax
    push WORD [curX] ; Backup the current x pos
    push WORD [curY] ; Backup the current y pos
    mov si,line_nec_sequence_moveback
    call move_p
    pop WORD [curY] ; Restore the y pos
    pop WORD [curX] ; Restore the x pos
    mov di, line_nec_sequence_moveback2
    ; Copy the move back for the third pass
    movsw
    movsw
    movsw
    movsw
    movsw

    mov si, line_nec_sequence
    call nec_cmd_exec
    ret

vect:
    mov WORD [$stat], grOk ;All ok for now
    push WORD [curX] ; Backup the current x pos
    push WORD [curY] ; Backup the current y pos
    push cx ; Backup the X2
    push dx ; Backup the Y2
    call move ; Move to start pos
    pop bx ; Was target Y in cx
    pop ax ; Was target Y in dx
    call line ; Draw the line to the target
    pop bx ; Restore original cursor pos
    pop ax
    jmp move ; Move the cursor back to the original pos and return
