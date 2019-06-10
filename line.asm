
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
line_dir_invers:db 4,5,6,7,0,1,2,3

%macro dublicatePlane 2
    mov si, %1
    mov di, %2
    mov cx, 11
    rep movsw
%endmacro

%macro dublicatePlaneInverse 2
    mov si, %1
    mov di, %2
    mov cx, 6
    rep movsw
    mov al,[%2+2]
    mov ah, al
    and ah, 0xf8
    and al, 0x03
    mov bx,line_dir_invers
    xlatb
    or al,ah
    mov [%2+2],al


%endmacro


%macro enablePlane 3
    test %1, (1<<(%2-1))
    jnz %%select
        mov WORD [%3], SET_NEC_CLEAR_MODE
        jmp %%done
    %%select:
        mov WORD [%3], SET_NEC_MASK_MODE
    %%done:
%endmacro

line_nec_sequence:
                            ;--- In oposite to the manual, you have to clear and draw each color plane
                            ;    individual or you will get color bands when drawing different colors
                            ;    at points where different colors touch at non 8bit aligned positions.
                            ;    This is dueto the RMW cycle of the NEC, that simply does not know whats
                            ;    going on in the color planes that it can not read.
                            ;--- Clear Phase ----
                            ; Not required when drawing into all planes !!
                            ;--- Draw Phase
                            ;--- Plane 1
                            dw CMD_DFI<<8
line_draw_plane_1:          dw SET_GDC_LINE_PARAM, 0, 0, 0, 0, 0
line_draw_move_1:           dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
line_draw_mode_1:           dw SET_NEC_MASK_MODE
line_draw_style:            dw WRITE_NEC_PRAM_16bit | 8,0x0
                            dw SET_GDC_COLOR_PLANE_1
                            dw START_NEC_DRAWING
                            dw CMD_DFI<<8

                            ;--- Plane 2
line_draw_plane_2:          dw SET_GDC_LINE_PARAM, 0, 0, 0, 0, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
line_draw_mode_2:           dw SET_NEC_MASK_MODE
                            dw SET_GDC_COLOR_PLANE_2
                            dw START_NEC_DRAWING
                            dw CMD_DFI<<8

                            ;--- Plane 3
line_draw_plane_3:          dw SET_GDC_LINE_PARAM, 0, 0, 0, 0, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
line_draw_mode_3:           dw SET_NEC_MASK_MODE
                            dw SET_GDC_COLOR_PLANE_3
                            dw START_NEC_DRAWING
                            dw CMD_DFI<<8

                            ;--- Plane 4
line_draw_plane_4:          dw SET_GDC_LINE_PARAM, 0, 0, 0, 0, 0
                            dw SET_NEC_CURSOR,0,0     ; Move cursor to back to start
                            dw SET_NEC_MASK_REGISTER, 0x0
line_draw_mode_4:           dw SET_NEC_MASK_MODE
                            dw SET_GDC_COLOR_PLANE_4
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
    push ds
    pop es
    mov WORD [$stat], grOk ;All ok for now
    push WORD [curX] ; Backup the current x pos
    push WORD [curY] ; Backup the current y pos

    mov si, line_draw_plane_1
    call line_p

    pop bx
    pop ax
    push WORD [curX] ; Backup the current x pos
    push WORD [curY] ; Backup the current y pos
;    push bx
;    push ax
;
;   mov si, line_draw_plane_2
;    call line_p

;    pop ax
;    pop bx

    mov si, line_draw_move_1

    call move_p

    pop WORD [curY] ; Restore the y pos
    pop WORD [curX] ; Restore the x pos

    ; Copy the line and the mov pos into the other planes ...
    dublicatePlane line_draw_plane_1, line_draw_plane_2
    dublicatePlane line_draw_plane_1, line_draw_plane_3
    dublicatePlane line_draw_plane_2, line_draw_plane_4
    mov dl, [curColor]
    enablePlane dl, 1, line_draw_mode_1
    enablePlane dl, 2, line_draw_mode_2
    enablePlane dl, 3, line_draw_mode_3
    enablePlane dl, 4, line_draw_mode_4

    mov ax,[lineStyle]
    mov [line_draw_style+2], ax

    mov si, line_nec_sequence
    call nec_cmd_exec
    ret

vect:
    mov WORD [$stat], grOk ;All ok for now
    push WORD [curX] ; Backup the current x pos
    push WORD [curY] ; Backup the current y pos
    mov [curX], ax
    mov [curY], bx
    mov ax, cx
    mov bx, dx
    call line ; Draw the line to the target
    pop WORD [curY]
    pop WORD [curX]
    ret
