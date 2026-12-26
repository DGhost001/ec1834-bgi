; Drawing in a colour: one pass of the GDC for each set of planes
;
; The GDC reads and writes the two planes of a group as one word. Planes of a
; group whose colour bits are equal are therefore drawn in one pass. A colour
; takes 2 to 4 passes. The groups need a pass each: the GDC does not read the
; other group and would damage its neighbour pixels.

; For the two colour bits of a group: planes and drawing mode of two passes
pass_table:
    db PLANES_BOTH, WDAT | MODE_CLEAR,  0, 0                            ; 00
    db PLANE_LOW,   WDAT | MODE_SET,    PLANE_HIGH, WDAT | MODE_CLEAR   ; 01
    db PLANE_HIGH,  WDAT | MODE_SET,    PLANE_LOW,  WDAT | MODE_CLEAR   ; 10
    db PLANES_BOTH, WDAT | MODE_SET,    0, 0                            ; 11

pass_sequence   dw 0
pass_repeat     dw 0
pass_start      db 0

; Draw a figure in the colour DL.
;   SI  command sequence that sets up the figure
;   DI  where the sequence begins in the second and later passes: the commands
;       before it (the pattern) are sent once. FIGS, CURS and MASK are used up
;       by drawing.
;   AL  FIGD or GCHRD
; Changes AX, BX, CX, DX, SI.
draw_planes:
    mov [pass_sequence], si
    mov [pass_repeat], di
    mov [pass_start], al
    push dx
    mov al, dl
    mov ah, PLANES_01
    call draw_group
    pop ax
    shr al, 1
    shr al, 1
    mov ah, PLANES_23

; Two colour bits in AL, group in AH
draw_group:
    mov bx, 3
    and bl, al
    shl bl, 1
    shl bl, 1
    add bx, pass_table
    call draw_pass
    inc bx
    inc bx

; [BX] planes and drawing mode, group in AH. Keeps AX and BX.
draw_pass:
    cmp BYTE [bx], 0
    je draw_pass_none
    push ax
    push bx
    push ax
    call gdc_fence          ; before the planes change
    pop ax
    mov al, [bx]
    or al, ah
    mov dx, colCtrlPort
    out dx, al
    mov si, [pass_sequence]
    call nec_cmd_exec
    mov ax, [pass_repeat]
    mov [pass_sequence], ax
    pop bx
    mov al, [bx + 1]
    call gdc_command
    mov al, [pass_start]
    call gdc_command
    pop ax
draw_pass_none:
    ret
