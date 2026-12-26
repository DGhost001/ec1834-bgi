; Circles and arcs by the GDC, in pieces of up to 45 degrees
;
; Each piece starts where the circle crosses an axis and goes away from there.
; The GDC counts the pixels along the longer way: that is radius * sin(angle),
; with the angle from this axis. Pixels before DM are left out, DC is the last.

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
arc_radius      dw 0
arc_shift       dw 0            ; 0 or 360: an arc may go on beyond 360 degrees
arc_dir         db 0

; Commands for one piece
ARC_FIGS equ 10                 ; offsets
ARC_FIGD equ 24
ARC_SIZE equ 26
ARC_MAX  equ 10                 ; 8, and 1 more if start and end are in one piece
arc_list:   times ARC_SIZE * ARC_MAX + 2 db 0

kernel_record:  dw 0, 0         ; where the kernel notes the latest arc

arc: ; (ax,bx) = start and end angle, (cx,dx) = radii, the centre is the c.p.
    cmp cx, dx
    jne arc_emulate
    cmp WORD [lineWidth], 1
    jne arc_emulate
    or cx, cx
    jle arc_emulate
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
    push si                     ; all of the circle has to be in the viewport
    mov si, [curX]
    sub si, cx
    cmp si, [clipLeft]
    jl arc_clipped
    add si, cx
    add si, cx
    cmp si, [clipRight]
    jg arc_clipped
    mov si, [curY]
    sub si, cx
    cmp si, [clipTop]
    jl arc_clipped
    add si, cx
    add si, cx
    cmp si, [clipBottom]
    jle arc_draw
arc_clipped:
    pop si
arc_emulate:                    ; with all registers as they came
    jmp EMULATE

arc_draw:
    pop si
    push ax
    push bx
    push cx
    mov BYTE [$stat], grOk
    cmp bx, ax
    ja arc_sorted
    add bx, 360
arc_sorted:
    mov [arc_start], ax
    mov [arc_end], bx
    mov [arc_radius], cx
    mov BYTE [arc_dir], 0
    mov di, arc_list
    mov si, arc_pieces
    arc_piece:
        mov WORD [arc_shift], 0
        call add_piece
        mov WORD [arc_shift], 360
        call add_piece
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
    pop cx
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
    mov dx, cx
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
    mov ax, cx
    add ax, 90
    call coordinate
    add ax, [es:si]
    stosw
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
    push si
    mov si, di
    call set_cursor
    pop si
    add di, ARC_SIZE
add_piece_none:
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
