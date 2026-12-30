; Circles, ellipses and arcs by the GDC. Circles: in pieces of up to 45 degrees.
; For ellipses see ellipse.asm.
;
; Each piece starts where the circle crosses an axis and goes away from there.
; The GDC counts the pixels along the longer way: that is radius * sin(angle),
; with the angle from this axis. Pixels before DM are left out, DC is the last.
;
; DM and DC also cut off what is outside the viewport, see clip_arc.

; For each GDC direction: the start in radii from the centre, the smallest
; angle of the piece, whether the angles go up from the start, and whether the
; coordinates on this side are rounded up, as Borland rounds them down
ARC_ENTRY equ 6
arc_pieces:
    db -1,  0, 1, 1
    dw 180                      ; from the left end, down
    db  0, -1, 0, 0
    dw 45                       ; from the top, to the right
    db  0,  1, 1, 0
    dw 270                      ; from the bottom, to the right
    db -1,  0, 0, 0
    dw 135                      ; from the left end, up
    db  1,  0, 1, 0
    dw 0                        ; from the right end, up
    db  0,  1, 0, 1
    dw 225                      ; from the bottom, to the left
    db  0, -1, 1, 1
    dw 90                       ; from the top, to the left
    db  1,  0, 0, 1
    dw 315                      ; from the right end, down

sine_table:                     ; * 32768, 0 to 90 degrees
    dw     0,   572,  1144,  1715,  2286,  2856,  3425,  3993,  4560,  5126
    dw  5690,  6252,  6813,  7371,  7927,  8481,  9032,  9580, 10126, 10668
    dw 11207, 11743, 12275, 12803, 13328, 13848, 14365, 14876, 15384, 15886
    dw 16384, 16877, 17364, 17847, 18324, 18795, 19261, 19720, 20174, 20622
    dw 21063, 21498, 21926, 22348, 22763, 23170, 23571, 23965, 24351, 24730
    dw 25102, 25466, 25822, 26170, 26510, 26842, 27166, 27482, 27789, 28088
    dw 28378, 28660, 28932, 29197, 29452, 29698, 29935, 30163, 30382, 30592
    dw 30792, 30983, 31164, 31336, 31499, 31651, 31795, 31928, 32052, 32166
    dw 32270, 32365, 32449, 32524, 32588, 32643, 32688, 32723, 32748, 32763
    dw 32768

ARC_FUNCTION equ 0x14           ; its place in the table of the driver

arc_start       dw 0
arc_end         dw 0
arc_radius      dw 0            ; the one that is being used
arc_rx          dw 0
arc_ry          dw 0
arc_shift       dw 0            ; 0 or 360: an arc may go on beyond 360 degrees
arc_dir         db 0
arc_add         dw 0            ; adds a piece of a circle or of an ellipse
arc_clip        db 0            ; 1 = a part of it may be outside the viewport

; Larger ones are left to the kernel
MAX_CIRCLE  equ 4095            ; D2 has 14 bits
MAX_ELLIPSE equ 511             ; plan_ellipse computes with 16 bits
MAX_CENTRE  equ 8192            ; the farthest centre, to either side

; Commands for one piece
ARC_FIGS equ 10                 ; offsets
ARC_FIGD equ 24
ARC_SIZE equ 26
ARC_MAX  equ 18                 ; 16, and 1 more if start and end are in one arc
arc_list:   times ARC_SIZE * ARC_MAX + 2 db 0

kernel_record:  dw 0, 0         ; where the kernel notes the latest arc

arc: ; (ax,bx) = start and end angle, (cx,dx) = radii, the centre is the c.p.
    cmp WORD [lineWidth], 1
    jne arc_emulate
    or cx, cx
    jle arc_emulate
    cmp cx, MAX_CIRCLE
    jg arc_emulate
    cmp cx, dx
    je arc_round
    cmp cx, MIN_RADIUS
    jl arc_emulate
    cmp dx, MIN_RADIUS
    jl arc_emulate
    cmp cx, MAX_ELLIPSE
    jg arc_emulate
    cmp dx, MAX_ELLIPSE
    jg arc_emulate
arc_round:
    cmp ax, 360
    ja arc_emulate
    cmp bx, 360
    ja arc_emulate
    cmp ax, bx
    je arc_emulate
    or bx, bx                   ; 360 to 0 is nothing for the kernel
    jz arc_emulate
    call find_record
    jne arc_emulate
    push si
    mov si, [curX]
    add si, MAX_CENTRE
    cmp si, 2 * MAX_CENTRE
    jae arc_far
    mov si, [curY]
    add si, MAX_CENTRE
    cmp si, 2 * MAX_CENTRE
    jae arc_far
    mov BYTE [arc_clip], 0      ; is all of the circle in the viewport?
    mov si, [curX]
    sub si, cx
    cmp si, [clipLeft]
    jl arc_clipped
    add si, cx
    add si, cx
    cmp si, [clipRight]
    jg arc_clipped
    mov si, [curY]
    sub si, dx
    cmp si, [clipTop]
    jl arc_clipped
    add si, dx
    add si, dx
    cmp si, [clipBottom]
    jle arc_draw
arc_clipped:
    mov BYTE [arc_clip], 1
    jmp arc_draw
arc_far:
    pop si
arc_emulate:                    ; with all registers as they came
    jmp EMULATE

arc_draw:
    pop si
    cmp cx, dx
    je arc_planned
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    call plan_ellipse
    pop di
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    jc arc_emulate              ; too flat for the GDC
arc_planned:
    push ax
    push bx
    mov BYTE [$stat], grOk
    cmp bx, ax
    ja arc_sorted
    add bx, 360
arc_sorted:
    mov [arc_start], ax
    mov [arc_end], bx
    mov [arc_radius], cx
    mov [arc_rx], cx
    mov [arc_ry], dx
    mov BYTE [arc_dir], 0
    mov di, arc_list
    mov si, arc_pieces
    mov WORD [arc_add], add_piece
    cmp cx, dx
    je arc_piece
    mov WORD [arc_add], add_ellipse_piece
    arc_piece:
        mov WORD [arc_shift], 0
        call [arc_add]
        mov WORD [arc_shift], 360
        call [arc_add]
        add si, ARC_ENTRY
        inc BYTE [arc_dir]
        cmp BYTE [arc_dir], 8
        jb arc_piece
    mov WORD [di], CMD_END
    mov dl, [curColor]
    mov si, empty_sequence
    mov di, pixel_pattern
    mov bx, di
    mov cx, draw_arcs
    mov ax, MODE_SET << 8 | DRAW_CALL
    call draw_planes            ; never by XOR, as in Borland's driver
    pop bx
    pop ax

; GetArcCoords is answered by the kernel, from its own record of the latest arc,
; relative to the viewport. The driver does not know the origin of the viewport.
; So first have the kernel emulate an arc of 0 degrees: this draws nothing and
; notes the centre. EMULATE returns for the whole driver, so this goes through
; the entry of the driver.
    push ax
    push bx
    xor ax, ax
    xor bx, bx
    mov cx, [arc_rx]
    mov dx, [arc_ry]
    mov si, ARC_FUNCTION
    push cs
    call ec1834Col
    pop dx                      ; end
    pop cx                      ; start
    les di, [kernel_record]
    mov si, di
    add di, 4
    call store_point
    mov cx, dx

; Store the point at the angle CX at es:di, es:si = the centre. Keeps DX.
store_point:
    push dx
    mov ax, [arc_rx]
    mov [arc_radius], ax
    mov ax, cx
    add ax, 90
    call coordinate
    add ax, [es:si]
    stosw
    mov ax, [arc_ry]
    mov [arc_radius], ax
    mov ax, cx
    call coordinate
    neg ax
    add ax, [es:si + 2]
    stosw
    pop dx
    ret

; Find the kernel's record. The kernel calls the driver's arc function in only
; one place. The code that hands out the record is right behind it:
;     pop [cp.y] / pop [cp.x] / jmp exit / push cs / pop es / mov bx, record
; Returns Z = found. Keeps all other registers.
find_record:
    push bp
    mov bp, sp
    push es
    push bx
    les bx, [bp + 10]           ; behind bp, two near returns, bp and ds
    cmp WORD [es:bx], 0x068f
    jne find_record_end
    cmp WORD [es:bx + 11], 0x070e
    jne find_record_end
    cmp BYTE [es:bx + 13], 0xbb
    jne find_record_end
    mov bx, [es:bx + 14]
    mov [kernel_record], bx
    mov [kernel_record + 2], es
    cmp bx, bx
find_record_end:
    pop bx
    pop es
    pop bp
    ret

; Called by draw_pass, with the planes selected and the drawing mode in CL
draw_arcs:
    mov al, cl
    call gdc_command
    mov si, arc_list
    jmp nec_cmd_exec

; Add the commands for the part of the piece SI that is in the arc at DI.
; Changes AX, BX, CX, DX, DI.
add_piece:
    mov dx, [si + 4]            ; DX = smallest angle
    add dx, [arc_shift]
    mov ax, [arc_start]
    sub ax, dx
    jns add_piece_start
    xor ax, ax
add_piece_start:                ; AX, BX = from and to in the piece
    mov bx, [arc_end]
    sub bx, dx
    cmp bx, 45
    jle add_piece_end
    mov bx, 45
add_piece_end:
    cmp ax, bx
    jge add_piece_none
    cmp BYTE [si + 2], 0
    jne add_piece_up
    neg ax
    add ax, 45
    neg bx
    add bx, 45
    xchg ax, bx
add_piece_up:
    push bx
    call arc_pixel
    mov [di + ARC_FIGS + 11], ax        ; DM
    pop ax
    call arc_pixel
    mov [di + ARC_FIGS + 3], ax         ; DC
    mov WORD [di + ARC_FIGS], CMD_NEC | 11<<8 | FIGS
    mov al, [arc_dir]
    or al, 0b00100000                   ; an arc
    mov [di + ARC_FIGS + 2], al
    mov ax, [arc_radius]
    dec ax
    mov [di + ARC_FIGS + 5], ax         ; D  = radius - 1
    shl ax, 1
    mov [di + ARC_FIGS + 7], ax         ; D2 = 2 * (radius - 1)
    mov WORD [di + ARC_FIGS + 9], -1    ; D1
    mov WORD [di + ARC_FIGD], CMD_NEC | FIGD
    mov WORD [di], SET_NEC_CURSOR
    mov WORD [di + 6], SET_NEC_MASK_REGISTER
    mov al, [si + 1]
    cbw
    imul WORD [arc_radius]
    add ax, [curY]
    mov bx, ax
    mov al, [si]
    cbw
    imul WORD [arc_radius]
    add ax, [curX]
    jmp place_arc
add_piece_none:
    ret

; Finish the commands at DI: the arc starts at the pixel (AX,BX). DI goes on to
; the next ones, or stays if nothing of the arc is in the viewport.
; Changes AX, BX, CX, DX, BP.
place_arc:
    cmp BYTE [arc_clip], 0
    je place_arc_cursor
    push si
    push ax
    push bx
    call clip_arc
    pop bx
    pop ax
    pop si
    jc add_piece_none
; As set_cursor, but the start may be outside the screen. The GDC goes from there
; to the first pixel without drawing. Its addresses have 18 bits and wrap.
place_arc_cursor:
    mov cx, ax
    times 3 sar ax, 1
    push ax
    mov ax, 80
    imul bx
    xchg ax, bx                 ; dx:bx = address of the line
    pop ax
    mov bp, dx
    cwd
    add ax, bx
    adc dx, bp
    add ax, [pageOffset]
    adc dx, 0
    mov [di + 2], ax
    and cx, 7
    mov ax, 0x0101
    shl ax, cl
    mov [di + 8], ax
    times 4 shl cl, 1
    and dl, 3
    or cl, dl
    mov [di + 4], cx
    add di, ARC_SIZE
    ret

arc_v_low       dw 0            ; the viewport along the shorter way
arc_v_high      dw 0

; Set DM and DC of the arc at DI, that starts at the pixel (AX,BX), to the part
; in the viewport. Carry = there is none.
; An arc never turns back in x or y, so this part is always in one piece. Along
; the longer way the GDC goes one pixel with each step. For the shorter way take
; the same steps as the GDC. Changes AX, BX, CX, DX, SI, BP.
clip_arc:
    mov cx, [clipLeft]          ; AX in CX..DX
    mov dx, [clipRight]
    cmp BYTE [arc_dir], 4       ; x grows in the directions 0 to 3
    jb clip_arc_x
    neg ax
    neg cx
    neg dx
    xchg cx, dx
clip_arc_x:
    sub cx, ax
    sub dx, ax
    mov si, [clipTop]           ; BX in SI..BP
    mov bp, [clipBottom]
    mov al, [arc_dir]           ; y shrinks in the directions 2 to 5
    sub al, 2
    cmp al, 4
    jae clip_arc_y
    neg bx
    neg si
    neg bp
    xchg si, bp
clip_arc_y:
    sub si, bx
    sub bp, bx
    mov al, [arc_dir]           ; x is the longer way in 1, 2, 5 and 6
    inc al
    test al, 2
    jnz clip_arc_ways
    xchg cx, si
    xchg dx, bp
clip_arc_ways:
    mov [arc_v_low], si
    mov [arc_v_high], bp
    cmp cx, [di + ARC_FIGS + 11]
    jle clip_arc_from
    mov [di + ARC_FIGS + 11], cx
clip_arc_from:
    mov bp, [di + ARC_FIGS + 3]
    cmp dx, bp
    jge clip_arc_to
    mov bp, dx
clip_arc_to:                    ; BP = the last pixel
    cmp bp, [di + ARC_FIGS + 11]
    jl clip_arc_none
    cmp WORD [arc_v_high], 0
    jl clip_arc_none

    mov ax, [di + ARC_FIGS + 5] ; D
    mov bx, [di + ARC_FIGS + 9] ; D1
    mov dx, [di + ARC_FIGS + 7] ; D2
    times 2 shl ax, 1           ; so that the sign of 14 bits is that of 16
    times 2 shl bx, 1
    times 2 shl dx, 1
    xor cx, cx
    mov si, [arc_v_low]
    or si, si
    jle clip_arc_inside
    call arc_steps
    jc clip_arc_none
    cmp cx, [di + ARC_FIGS + 11]
    jle clip_arc_entered
    mov [di + ARC_FIGS + 11], cx
clip_arc_entered:
    mov si, [arc_v_high]
    sub si, [arc_v_low]
    jmp clip_arc_leave
clip_arc_inside:
    mov si, [arc_v_high]
    cmp si, bp                  ; it can't get that far
    jge clip_arc_end
clip_arc_leave:
    inc si
    call arc_steps
    jc clip_arc_end
    dec cx                      ; the pixel before is the last one
    mov bp, cx
clip_arc_end:
    mov [di + ARC_FIGS + 3], bp
    cmp bp, [di + ARC_FIGS + 11]
    jl clip_arc_none
    clc
    ret
clip_arc_none:
    stc
    ret

; Go on from pixel CX of an arc until it has moved SI pixels along the shorter
; way. AX, BX, DX = D, D1, D2, times 4. Carry = pixel BP comes first.
arc_steps:
    cmp cx, bp
    jae arc_steps_end
    inc cx
    add ax, bx
    lea bx, [bx - 8]            ; keeps the flags
    jns arc_steps
    add ax, dx
    sub dx, 8
    dec si
    jnz arc_steps
    clc
    ret
arc_steps_end:
    stc
    ret

; Number of the pixel in the piece SI at the angle AX from the axis, in AX.
; Changes BX, DX.
arc_pixel:
    mov bx, ax
    call radius_sine
    cmp bl, 45
    je arc_pixel_middle
    cmp BYTE [si + 3], 0
    je arc_pixel_end
    add ax, 0xffff
    adc dx, 0
arc_pixel_end:
    mov ax, dx
    ret
arc_pixel_middle:               ; here two pieces meet: neither gap nor cross
    add ax, 0x8000
    adc dx, 0
    mov ax, dx
    ret

; DX = radius * sin(BX), AX = the fraction * 65536. For 0 to 90 degrees.
radius_sine:
    shl bx, 1
    mov ax, [bx + sine_table]
    shr bx, 1
    mul WORD [arc_radius]
    shl ax, 1
    rcl dx, 1
    ret

; AX = radius * sin(AX), rounded down. For 0 to 450 degrees. Changes BX, DX.
coordinate:
    cmp ax, 360
    jb coordinate_circle
    sub ax, 360
coordinate_circle:
    mov bx, ax
    cmp ax, 180
    jb coordinate_half
    sub bx, 180
coordinate_half:
    cmp bx, 90
    jbe coordinate_quarter
    neg bx
    add bx, 180
coordinate_quarter:
    cmp ax, 180
    pushf
    call radius_sine
    popf
    jb coordinate_positive
    add ax, 0xffff
    adc dx, 0
    neg dx
coordinate_positive:
    mov ax, dx
    ret
