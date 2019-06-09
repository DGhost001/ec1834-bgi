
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

line:
; TODO Set Color and Line Style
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

    push bp
    sub sp, 12
    mov bp, sp

    or  dl, 0b1000 ; enable line drawing
    mov WORD [ss:bp+0], 0x0900 | FIGS
    mov [ss:bp+2], dl
    mov [ss:bp+3], ax
    mov dx, bx
    sal dx,1
    mov [ss:bp+9], dx
    sub dx, ax
    mov [ss:bp+5], dx
    sub bx, ax
    sal bx,1
    mov [ss:bp+7], bx
    call sendNecCommand
    call startNecDrawing
    pop bp
    pop bx
    pop ax
    mov [curX], ax
    mov [curY], bx
    ret

vect:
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
