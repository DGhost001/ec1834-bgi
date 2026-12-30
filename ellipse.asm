; Ellipses by the GDC, from 8 to 16 arcs of circles
;
; Each quarter has two parts: one starts at the top or bottom and goes along x,
; the other starts at a side and goes along y. They meet where the slope is 1.
; Each part takes 1 to 3 arcs. With the angle t from the start of the part, the
; radius a along its way and the other radius b, the ellipse is
;     along = a sin t, inwards = b - b cos t
; and the circle through the points at the angles t1, t2, t3 has its centre at
;     (a*a - b*b) / a * sin((t1+t2)/2) * sin((t2+t3)/2) * sin((t1+t3)/2)
;    -(a*a - b*b) / b * cos((t1+t2)/2) * cos((t2+t3)/2) * cos((t1+t3)/2)
; The GDC starts an arc anywhere on a circle, if D, D1 and D2 have the values
; that it would have there itself. With the centre (x,y) seen from the start:
;     D1 = 2x - 1, D2 = 2y - 2, D = y - 1/4 - (x*x + y*y - r*r)
; They have 14 bits. A very flat ellipse needs more (a*a/b above 4096): those,
; and only those, are left to the kernel.
;
; gdc-tests/ellipse in ~/Programmieren/x86_box has the same in C, with a test of
; all sizes: at most 0.8 pixels from the ellipse, without gaps.

RIGHT_ANGLE equ 16384
MIN_RADIUS  equ 4               ; smaller ones are fast and exact in software
MAX_D2      equ 8191

PLAN_M   equ 0                  ; first pixel: along the way
PLAN_J   equ 2                  ;              inwards
PLAN_DC  equ 4                  ; pixels - 1, negative = leave it out
PLAN_D   equ 6
PLAN_D1  equ 8
PLAN_D2  equ 10
PLAN_SIZE equ 12
PLAN_PART equ PLAN_SIZE * 3 + 6 ; the arcs, their number, end angle, radius

plan_x:  times PLAN_PART db 0   ; from the top and the bottom
plan_y:  times PLAN_PART db 0   ; from the sides
PLAN_COUNT  equ PLAN_SIZE * 3
PLAN_ANGLE  equ PLAN_COUNT + 2
PLAN_RADIUS equ PLAN_COUNT + 4

part_a      dw 0                ; radius along the way
part_b      dw 0
part_last   dw 0                ; 2 * (number of arcs - 1)
part_t      dw 0, 0, 0, 0       ; angles where the arcs meet
part_m      dw 0, 0, 0, 0       ; pixels there
part_j      dw 0, 0, 0, 0
part_failed db 0
radii_sign  db 0                ; 1 = a < b
radii_diff  dw 0, 0             ; |2 * (a*a - b*b)|
angle_1     dw 0
angle_2     dw 0
angle_mid   dw 0
centre_x    dw 0                ; doubled
centre_y    dw 0
mid_u       dw 0                ; a point of the arc from its start, * 64
mid_v       dw 0
clip_from   dw 0                ; pixels of the part that are wanted
clip_to     dw 0

sines:                          ; * 16384, 256 steps to 90 degrees
    dw     0,   101,   201,   302,   402,   503,   603,   704,   804,   904
    dw  1005,  1105,  1205,  1306,  1406,  1506,  1606,  1706,  1806,  1906
    dw  2006,  2105,  2205,  2305,  2404,  2503,  2603,  2702,  2801,  2900
    dw  2999,  3098,  3196,  3295,  3393,  3492,  3590,  3688,  3786,  3883
    dw  3981,  4078,  4176,  4273,  4370,  4467,  4563,  4660,  4756,  4852
    dw  4948,  5044,  5139,  5235,  5330,  5425,  5520,  5614,  5708,  5803
    dw  5897,  5990,  6084,  6177,  6270,  6363,  6455,  6547,  6639,  6731
    dw  6823,  6914,  7005,  7096,  7186,  7276,  7366,  7456,  7545,  7635
    dw  7723,  7812,  7900,  7988,  8076,  8163,  8250,  8337,  8423,  8509
    dw  8595,  8680,  8765,  8850,  8935,  9019,  9102,  9186,  9269,  9352
    dw  9434,  9516,  9598,  9679,  9760,  9841,  9921, 10001, 10080, 10159
    dw 10238, 10316, 10394, 10471, 10549, 10625, 10702, 10778, 10853, 10928
    dw 11003, 11077, 11151, 11224, 11297, 11370, 11442, 11514, 11585, 11656
    dw 11727, 11797, 11866, 11935, 12004, 12072, 12140, 12207, 12274, 12340
    dw 12406, 12472, 12537, 12601, 12665, 12729, 12792, 12854, 12916, 12978
    dw 13039, 13100, 13160, 13219, 13279, 13337, 13395, 13453, 13510, 13567
    dw 13623, 13678, 13733, 13788, 13842, 13896, 13949, 14001, 14053, 14104
    dw 14155, 14206, 14256, 14305, 14354, 14402, 14449, 14497, 14543, 14589
    dw 14635, 14680, 14724, 14768, 14811, 14854, 14896, 14937, 14978, 15019
    dw 15059, 15098, 15137, 15175, 15213, 15250, 15286, 15322, 15357, 15392
    dw 15426, 15460, 15493, 15525, 15557, 15588, 15619, 15649, 15679, 15707
    dw 15736, 15763, 15791, 15817, 15843, 15868, 15893, 15917, 15941, 15964
    dw 15986, 16008, 16029, 16049, 16069, 16088, 16107, 16125, 16143, 16160
    dw 16176, 16192, 16207, 16221, 16235, 16248, 16261, 16273, 16284, 16295
    dw 16305, 16315, 16324, 16332, 16340, 16347, 16353, 16359, 16364, 16369
    dw 16373, 16376, 16379, 16381, 16383, 16384, 16384
arc_tangents:                   ; for 0/256 to 256/256, 16384 = 90 degrees
    dw     0,    41,    81,   122,   163,   204,   244,   285,   326,   367
    dw   407,   448,   489,   529,   570,   610,   651,   692,   732,   773
    dw   813,   854,   894,   935,   975,  1015,  1056,  1096,  1136,  1177
    dw  1217,  1257,  1297,  1337,  1377,  1417,  1457,  1497,  1537,  1577
    dw  1617,  1656,  1696,  1736,  1775,  1815,  1854,  1894,  1933,  1973
    dw  2012,  2051,  2090,  2129,  2168,  2207,  2246,  2285,  2324,  2363
    dw  2401,  2440,  2478,  2517,  2555,  2594,  2632,  2670,  2708,  2746
    dw  2784,  2822,  2860,  2897,  2935,  2973,  3010,  3047,  3085,  3122
    dw  3159,  3196,  3233,  3270,  3307,  3344,  3380,  3417,  3453,  3490
    dw  3526,  3562,  3599,  3635,  3670,  3706,  3742,  3778,  3813,  3849
    dw  3884,  3920,  3955,  3990,  4025,  4060,  4095,  4129,  4164,  4199
    dw  4233,  4267,  4302,  4336,  4370,  4404,  4438,  4471,  4505,  4539
    dw  4572,  4605,  4639,  4672,  4705,  4738,  4771,  4803,  4836,  4869
    dw  4901,  4933,  4966,  4998,  5030,  5062,  5094,  5125,  5157,  5188
    dw  5220,  5251,  5282,  5313,  5344,  5375,  5406,  5437,  5467,  5498
    dw  5528,  5559,  5589,  5619,  5649,  5679,  5708,  5738,  5768,  5797
    dw  5826,  5856,  5885,  5914,  5943,  5972,  6000,  6029,  6058,  6086
    dw  6114,  6142,  6171,  6199,  6227,  6254,  6282,  6310,  6337,  6365
    dw  6392,  6419,  6446,  6473,  6500,  6527,  6554,  6580,  6607,  6633
    dw  6660,  6686,  6712,  6738,  6764,  6790,  6815,  6841,  6867,  6892
    dw  6917,  6943,  6968,  6993,  7018,  7043,  7068,  7092,  7117,  7141
    dw  7166,  7190,  7214,  7238,  7262,  7286,  7310,  7334,  7358,  7381
    dw  7405,  7428,  7451,  7475,  7498,  7521,  7544,  7566,  7589,  7612
    dw  7635,  7657,  7679,  7702,  7724,  7746,  7768,  7790,  7812,  7834
    dw  7856,  7877,  7899,  7920,  7942,  7963,  7984,  8005,  8026,  8047
    dw  8068,  8089,  8110,  8131,  8151,  8172,  8192

; AX = 16384 * cos(AX) or sin(AX). Changes BX.
cosine:
    neg ax
    add ax, RIGHT_ANGLE
sine:
    push cx
    mov bx, ax
    and al, 63
    mov cl, 5
    shr bx, cl
    and bl, 0xfe
    mov ah, [bx + sines + 2]    ; the steps fit into a byte
    sub ah, [bx + sines]
    mul ah
    add ax, 32
    inc cx
    shr ax, cl
    add ax, [bx + sines]
    pop cx
    ret

; AX = DX:AX / 128, unsigned
%macro shift_7 0
    shl ax, 1
    rcl dx, 1
    mov al, ah
    mov ah, dl
%endmacro

; DX = DX:AX / 16384, unsigned
%macro shift_14 0
    shl ax, 1
    rcl dx, 1
    shl ax, 1
    rcl dx, 1
%endmacro

; AX = DX:AX / CX, rounded, signed. Changes BX, DX.
divide_rounded:
    mov bx, cx
    shr bx, 1
    or dx, dx
    js divide_negative
    add ax, bx
    adc dx, 0
    div cx
    ret
divide_negative:
    neg dx
    neg ax
    sbb dx, 0
    add ax, bx
    adc dx, 0
    div cx
    neg ax
    ret

; AX = 2 * (a*a - b*b) * (AX / 16384) / CX, rounded. Sets part_failed if this is
; far too large. Changes BX, DX.
scale_diff:
    cmp ax, 16383
    jbe scale_small
    mov ax, 16383
scale_small:
    shl ax, 1
    shl ax, 1
    push ax
    mul WORD [radii_diff]
    mov bx, dx
    pop ax
    mul WORD [radii_diff + 2]
    add ax, bx
    adc dx, 0
    mov bx, cx
    shr bx, 1
    add ax, bx
    adc dx, 0
    cmp dx, cx
    jae scale_failed
    div cx
    cmp ax, 16000
    ja scale_failed
    cmp BYTE [radii_sign], 0
    je scale_end
    neg ax
scale_end:
    ret
scale_failed:
    mov BYTE [part_failed], 1
    xor ax, ax
    ret

; AX = product of the sines of angle_1, angle_2 and angle_mid, CX = the last sine.
; Changes BX, DX.
three_sines:
    mov ax, [angle_mid]
    call sine
    mov cx, ax
    mov ax, [angle_1]
    call sine
    push ax
    mov ax, [angle_2]
    call sine
    pop bx
    mul bx
    shift_14
    mov ax, dx
    mul cx
    shift_14
    mov ax, dx
    ret

; Plan one part: DI = plan_x or plan_y, AX = radius along the way, BX = the other,
; CX = number of arcs, DX = end angle. Changes all registers.
plan_part:
    mov [part_a], ax
    mov [part_b], bx
    mov [di + PLAN_RADIUS], ax
    mov [di + PLAN_COUNT], cx
    mov [di + PLAN_ANGLE], dx

    mov si, cx                  ; where the arcs meet: the error is about the same
    shl si, 1                   ; in all arcs, for ellipses of any shape
    mov [si + part_t], dx
    dec si
    dec si
    mov [part_last], si
    mov bx, dx
    cmp cl, 2
    jb plan_angles
    mov ax, 9 * 4096            ; 9/16
    je plan_two
    mov ax, 24 * 2048           ; 24/32
    mul bx
    mov [part_t + 4], dx
    mov ax, 13 * 2048           ; 13/32
plan_two:
    mul bx
    mov [part_t + 2], dx
plan_angles:

    mov ax, [part_a]
    mul ax
    mov bx, ax
    mov cx, dx
    mov ax, [part_b]
    mul ax
    sub bx, ax
    sbb cx, dx
    mov BYTE [radii_sign], 0
    jns plan_positive
    inc BYTE [radii_sign]
    neg cx
    neg bx
    sbb cx, 0
plan_positive:
    shl bx, 1
    rcl cx, 1
    mov [radii_diff], bx
    mov [radii_diff + 2], cx

    xor si, si                  ; the pixels where the arcs start and end
plan_pixel:
    mov ax, [si + part_t]
    call sine
    mov cx, ax                  ; CX = sine
    mul WORD [part_a]
    shift_7
    mov bp, ax                  ; BP = along * 128
    add ax, 64
    shl ax, 1
    mov al, ah
    mov ah, 0
    adc ah, 0
    mov [si + part_m], ax
    mov bh, al                  ; how far the pixel is behind this point
    mov bl, 0
    shr ah, 1
    rcr bx, 1
    sub bx, bp
    push bx
    mov ax, cx                  ; move along the slope as far
    mul WORD [part_b]
    mov cx, [part_a]
    call divide_rounded
    pop bx
    imul bx
    push ax
    push dx
    mov ax, [si + part_t]
    call cosine
    mov cx, ax                  ; CX = cosine
    pop dx
    pop ax
    call divide_rounded
    mov bp, ax
    mov ax, RIGHT_ANGLE
    sub ax, cx
    mul WORD [part_b]
    shift_7
    add ax, bp
    add ax, 64
    mov cl, 7
    sar ax, cl
    mov [si + part_j], ax
    inc si
    inc si
    mov ax, si
    sub ax, 2
    cmp ax, [part_last]
    jbe plan_pixel

    mov BYTE [part_failed], 0
    xor si, si
plan_arc:
    mov ax, [si + part_m]
    mov [di + PLAN_M], ax
    neg ax
    add ax, [si + part_m + 2]
    cmp si, [part_last]
    je plan_last
    dec ax                      ; the next arc starts there
plan_last:
    mov [di + PLAN_DC], ax
    mov ax, [si + part_j]
    mov [di + PLAN_J], ax
    or si, si
    jnz plan_free
    cmp [part_last], si
    je plan_free

; The first of several arcs goes on beyond the start like a mirror image
    mov ax, 233                 ; 0.91
    mul WORD [part_t + 2]
    mov al, ah
    mov ah, dl
    call cosine
    add ax, RIGHT_ANGLE
    shr ax, 1
    mov cx, [part_b]
    call scale_diff
    add ax, cx
    add ax, cx
    mov [centre_y], ax
    mov WORD [centre_x], 0
    shl ax, 1
    inc ax
    shr ax, 1
    shr ax, 1
    mov bx, ax                  ; BX = D
    jmp plan_check

; Others go through 3 points: the middle, and 0.87 of the way to each end
plan_free:
    mov bp, [si + part_t]
    mov ax, [si + part_t + 2]
    sub ax, bp
    shr ax, 1
    add bp, [si + part_t + 2]
    shr bp, 1                   ; BP = middle
    mov bx, 222
    mul bx
    mov al, ah
    mov ah, dl
    shr ax, 1
    mov [angle_mid], bp
    mov bx, bp
    sub bx, ax
    mov [angle_1], bx
    add ax, bp
    mov [angle_2], ax

    call three_sines
    push cx
    mov cx, [part_a]
    call scale_diff
    sub ax, [si + part_m]
    sub ax, [si + part_m]
    mov [centre_x], ax
    pop ax
    mul WORD [part_a]
    mov al, ah
    mov ah, dl
    mov bx, [si + part_m]
    mov cl, 6
    shl bx, cl
    sub ax, bx
    mov [mid_u], ax

    mov ax, RIGHT_ANGLE         ; the same with the cosines
    sub ax, [angle_1]
    mov [angle_1], ax
    mov ax, RIGHT_ANGLE
    sub ax, [angle_2]
    mov [angle_2], ax
    mov ax, RIGHT_ANGLE
    sub ax, bp
    mov [angle_mid], ax
    call three_sines
    push cx
    mov cx, [part_b]
    call scale_diff
    add ax, cx
    add ax, cx
    sub ax, [si + part_j]
    sub ax, [si + part_j]
    mov [centre_y], ax
    pop bx
    mov ax, RIGHT_ANGLE
    sub ax, bx
    mul cx
    mov al, ah
    mov ah, dl
    mov bx, [si + part_j]
    mov cl, 6
    shl bx, cl
    sub ax, bx
    mov [mid_v], ax

; 64 * D = 32 y - 16 - 2x u - 2y v + u*u + v*v, so that (u,v) is on the circle
    imul ax
    mov bx, ax
    mov bp, dx
    mov ax, [mid_u]
    imul ax
    add bx, ax
    adc bp, dx
    mov cx, 6
plan_square:
    shr bp, 1
    rcr bx, 1
    loop plan_square
    mov ax, [centre_x]
    imul WORD [mid_u]
    sub bx, ax
    sbb bp, dx
    mov ax, [centre_y]
    imul WORD [mid_v]
    sub bx, ax
    sbb bp, dx
    mov ax, 32
    imul WORD [centre_y]
    add ax, 16                  ; - 16 + 32, to round it
    adc dx, 0
    add bx, ax
    adc bp, dx
    mov cx, 6
plan_shift:
    sar bp, 1
    rcr bx, 1
    loop plan_shift
    mov ax, bx                  ; has D 14 bits?
    add ax, 8192
    adc bp, 0
    jnz plan_failed
    cmp ax, 16384
    jae plan_failed

plan_check:
    cmp BYTE [part_failed], 0
    jne plan_failed
    mov ax, [centre_y]
    dec ax
    dec ax
    cmp ax, MAX_D2
    jg plan_failed
    mov [di + PLAN_D2], ax
    mov ax, [centre_x]
    dec ax
    mov [di + PLAN_D1], ax
    mov [di + PLAN_D], bx
    add di, PLAN_SIZE
    inc si
    inc si
    cmp si, [part_last]
    ja plan_done
    jmp plan_arc
plan_done:
    clc
    ret
plan_failed:
    stc
    ret

; Plan the ellipse with the radii CX and DX. Returns carry if the GDC can't draw it.
; Changes all registers.
plan_ellipse:
    mov ax, cx                  ; the angle where the parts meet: tan = CX / DX
    mov bx, dx
    cmp ax, bx
    pushf
    jbe plan_steep
    xchg ax, bx
plan_steep:
    push cx
    push dx
    mov cx, bx
    mov dl, ah                  ; * 256
    mov dh, 0
    mov ah, al
    mov al, 0
    call divide_rounded
    mov bx, ax
    shl bx, 1
    mov si, [bx + arc_tangents]
    pop dx
    pop cx
    popf
    jbe plan_angle
    neg si
    add si, RIGHT_ANGLE
plan_angle:                     ; SI = end angle of the part along x
    mov bx, 0x0101              ; arcs of the part along x, along y
    mov ax, cx
    sub ax, dx
    pushf                       ; the longer radius has the flatter part
    jns plan_difference
    neg ax
plan_difference:
    cmp ax, 20
    jb plan_counts
    inc bx
    cmp ax, 80
    jb plan_large
    inc bx
    jmp plan_counts
plan_large:
    cmp cx, 200
    jge plan_more
    cmp dx, 200
    jl plan_counts
plan_more:
    inc bh
plan_counts:
    popf
    jns plan_wide
    xchg bl, bh
plan_wide:
    push bx
    push cx
    push dx
    push si
    mov ax, cx
    mov cl, bl
    mov ch, 0
    mov bx, dx
    mov dx, si
    mov di, plan_x
    call plan_part
    pop si
    pop ax
    pop bx
    pop cx
    jc plan_ellipse_end
    mov cl, ch
    mov ch, 0
    mov dx, RIGHT_ANGLE
    sub dx, si
    mov di, plan_y
    call plan_part
plan_ellipse_end:
    ret

; Add the commands for the part of the piece SI (see arc_pieces) that is in the
; ellipse at DI. Changes AX, BX, CX, DX, BP.
add_ellipse_piece:
    mov bp, plan_x
    cmp BYTE [si], 0
    je ellipse_part
    mov bp, plan_y
ellipse_part:
    mov ax, [ds:bp + PLAN_RADIUS]
    mov [arc_radius], ax
    mov dx, [si + 4]            ; the angles from the start of the piece
    add dx, [arc_shift]
    mov ax, [arc_start]
    mov bx, [arc_end]
    cmp BYTE [si + 2], 0
    je ellipse_backwards
    sub ax, dx
    sub bx, dx
    jmp ellipse_angles
ellipse_backwards:
    add dx, 45
    neg ax
    neg bx
    add ax, dx
    add bx, dx
    xchg ax, bx
ellipse_angles:                 ; AX, BX = from and to
    or bx, bx
    jle ellipse_none
    or ax, ax
    jns ellipse_from
    xor ax, ax
ellipse_from:
    call ellipse_pixel
    cmp ax, 0x7fff
    je ellipse_none
    mov [clip_from], ax
    mov ax, bx
    call ellipse_pixel
    mov [clip_to], ax
    mov bx, bp
    mov cx, [ds:bp + PLAN_COUNT]
ellipse_arc:
    push cx
    call add_ellipse_arc
    pop cx
    add bx, PLAN_SIZE
    loop ellipse_arc
ellipse_none:
    ret

; Number of the pixel at the angle AX in degrees, in AX. 7FFFh = behind the end of
; the part BP. Changes CX, DX.
ellipse_pixel:
    cmp ax, 90
    jge ellipse_behind
    mov cx, ax
    mov dx, 182                 ; 16384 / 90
    mul dx
    cmp ax, [ds:bp + PLAN_ANGLE]
    jae ellipse_behind
    push bx
    mov bx, cx
    call radius_sine
    pop bx
    cmp BYTE [si + 3], 0
    je ellipse_pixel_end
    add ax, 0xffff
    adc dx, 0
ellipse_pixel_end:
    mov ax, dx
    ret
ellipse_behind:
    mov ax, 0x7fff
    ret

; Add the commands for the arc BX of the piece SI at DI. Keeps BX.
add_ellipse_arc:
    mov ax, [clip_from]
    sub ax, [bx + PLAN_M]
    jns ellipse_masked
    xor ax, ax
ellipse_masked:                 ; AX = DM
    mov dx, [clip_to]
    sub dx, [bx + PLAN_M]
    cmp dx, [bx + PLAN_DC]
    jle ellipse_count
    mov dx, [bx + PLAN_DC]
ellipse_count:                  ; DX = DC
    cmp ax, dx
    jg ellipse_none
    mov WORD [di + ARC_FIGS], CMD_NEC | 11<<8 | FIGS
    mov [di + ARC_FIGS + 11], ax
    mov [di + ARC_FIGS + 3], dx
    mov al, [arc_dir]
    or al, 0b00100000           ; an arc
    mov [di + ARC_FIGS + 2], al
    mov ax, [bx + PLAN_D]
    mov [di + ARC_FIGS + 5], ax
    mov ax, [bx + PLAN_D2]
    mov [di + ARC_FIGS + 7], ax
    mov ax, [bx + PLAN_D1]
    mov [di + ARC_FIGS + 9], ax
    mov WORD [di + ARC_FIGD], CMD_NEC | FIGD
    mov WORD [di], SET_NEC_CURSOR
    mov WORD [di + 6], SET_NEC_MASK_REGISTER

    push bx
    mov cx, [bx + PLAN_M]       ; the way: directions 3 to 6 go up or left
    mov al, [arc_dir]
    sub al, 3
    cmp al, 4
    jae ellipse_forwards
    neg cx
ellipse_forwards:
    mov dx, [bx + PLAN_J]
    cmp BYTE [si], 0
    je ellipse_vertical
    neg dx                      ; from a side: x = +- (radius - inwards), y = way
    add dx, [arc_rx]
    cmp BYTE [si], 0
    jg ellipse_right
    neg dx
ellipse_right:
    mov ax, dx
    mov bx, cx
    jmp ellipse_position
ellipse_vertical:
    neg dx                      ; from the top or bottom
    add dx, [arc_ry]
    cmp BYTE [si + 1], 0
    jg ellipse_bottom
    neg dx
ellipse_bottom:
    mov ax, cx
    mov bx, dx
ellipse_position:
    add ax, [curX]
    add bx, [curY]
    call place_arc
    pop bx
    ret
