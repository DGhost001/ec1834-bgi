; Drawing in a colour: one pass of the GDC for each set of planes
;
; The GDC reads and writes the two planes of a group as one word. Planes of a
; group whose colour bits are equal are therefore drawn in one pass. A colour
; takes 2 to 4 passes. The groups need a pass each: the GDC does not read the
; other group and would damage its neighbour pixels.

DRAW_CALL equ 0

; For the two colour bits of a group: planes to set and planes to clear
pass_table:
    db 0,           PLANES_BOTH     ; 00
    db PLANE_LOW,   PLANE_HIGH      ; 01
    db PLANE_HIGH,  PLANE_LOW       ; 10
    db PLANES_BOTH, 0               ; 11

pass_figure         dw 0
pass_set_pattern    dw 0
pass_clear_pattern  dw 0
pass_pattern        dw 0            ; the one the GDC has now
pass_call           dw 0
pass_start          db 0
pass_set_mode       db 0

; Draw a figure in the colour DL.
;   SI  command sequence that sets up the figure. It is sent for each pass, as
;       FIGS, CURS and MASK are used up by drawing.
;   DI  command sequence with the pattern for the planes to set
;   BX  the same for the planes to clear, 0 = leave them alone
;   AL  FIGD, GCHRD, or DRAW_CALL to call CX for each pass, with the
;       planes selected and WDAT + drawing mode in CL
;   AH  drawing mode for the planes to set: MODE_SET leaves the picture in the
;       gaps of the pattern, MODE_REPLACE clears it there. MODE_XOR
;       needs no pass for the planes to clear, so BX = 0
; Changes AX, BX, CX, DX, SI.
draw_planes:
    mov [pass_figure], si
    mov [pass_set_pattern], di
    mov [pass_clear_pattern], bx
    mov WORD [pass_pattern], 0
    or ah, WDAT
    mov [pass_start], al
    mov [pass_call], cx
    mov [pass_set_mode], ah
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
    mov bx, [bx + pass_table]
    mov al, bl              ; planes to set
    mov cl, [pass_set_mode]
    mov si, [pass_set_pattern]
    call draw_pass
    mov al, bh              ; planes to clear
    mov cl, WDAT | MODE_CLEAR
    mov si, [pass_clear_pattern]
    or si, si
    jz draw_pass_none

; Planes in AL, group in AH, drawing mode in CL, pattern sequence SI.
; Keeps AH and BX.
draw_pass:
    or al, al
    jz draw_pass_none
    push ax
    push bx
    push cx
    or al, ah
    push ax
    call gdc_fence          ; before the planes change
    pop ax
    mov dx, colCtrlPort
    out dx, al
    cmp si, [pass_pattern]
    je draw_pass_figure
    mov [pass_pattern], si
    call nec_cmd_exec
draw_pass_figure:
    mov si, [pass_figure]
    call nec_cmd_exec
    pop cx
    cmp BYTE [pass_start], DRAW_CALL
    jne draw_pass_start
    call [pass_call]
    jmp draw_pass_end
draw_pass_start:
    mov al, cl
    call gdc_command
    mov al, [pass_start]
    call gdc_command
draw_pass_end:
    pop bx
    pop ax
draw_pass_none:
    ret
