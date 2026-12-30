; Palette. The kernel sends EGA colours, 6 bits rgbRGB with the two thirds in
; the lower bits. The COL has 4 bits for each of red, green and blue.

palRedPort   equ 0x3db
palGreenPort equ 0x3dd
palBluePort  equ 0x3df
PALETTE_LOAD equ 0xa0           ; Steuerregister: + colour number
CTRL_IDLE    equ 0x20
STATUS_VSYNC equ 0x20

; What the BIOS loads for its 16 colours, red, green and blue in a digit each.
; An EGA colour of the default palette becomes one of these.
bios_colors:
    dw 0x000, 0x00b, 0x0b0, 0x0bb, 0xd00, 0xb0b, 0xc90, 0xccb
    dw 0x687, 0x00f, 0x0f0, 0x0ff, 0xf22, 0xf0f, 0xff0, 0xfff

ega_colors:                     ; the EGA colour of each colour number
    db 0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x14, 0x07
    db 0x38, 0x39, 0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x3F

clut: times 16 * 3 db 0         ; colours to load, see put_clut
clutChanged db 0                ; 1 = no longer the colours of the BIOS

palette: ; load a colour. Bits 14 and 15 of AX:
         ;   0  number AX, EGA colour BX
         ;   2  number AX, red BX, green CX, blue DX, 0 to 255
         ;   3  background, that is number 0, EGA colour BX
    mov BYTE [$stat], grOk
    test ah, 0x80
    jz palette_ega
    test ah, 0x40
    jz palette_rgb
    xor ax, ax
palette_ega:
    xchg ax, bx
    and bx, 15
    mov [bx + ega_colors], al
    call ega_to_rgb

; Give colour number BX the colour DX = 0RGB. Keeps BX.
load_color:
    mov di, clut
    call put_clut
    push bx
    mov bh, CTRL_IDLE
    mov cx, 1
    call load_clut
    pop bx
    ret

; DX = 0RGB for the EGA colour AL. Keeps BX, SI, DI.
ega_to_rgb:
    push bx
    and al, 0x3f
    mov bx, 15
    load_ega_search:
        cmp al, [bx + default_colors]
        je load_ega_bios
        dec bx
        jns load_ega_search
    xor dx, dx
    mov cx, 3
    shl al, 1
    shl al, 1                   ; r g b R G B 0 0
    load_ega_gun:
        times 4 shl dx, 1
        test al, 0x10
        jz load_ega_third
        add dl, 10
    load_ega_third:
        test al, 0x80
        jz load_ega_next
        add dl, 5
    load_ega_next:
        shl al, 1
        loop load_ega_gun
    jmp load_ega_end
load_ega_bios:
    shl bx, 1
    mov dx, [bx + bios_colors]
load_ega_end:
    pop bx
    ret

; Store the colour DX = 0RGB at DI as the palette RAM and the BIOS want it: a
; byte each for red, green and blue, inverted. The BIOS takes only bytes with
; bit 7 set. Moves DI on, changes AX, DX.
put_clut:
    not dx
    mov ax, dx
    times 4 shr al, 1
    or al, 0xf0
    or dx, 0xf0f0
    mov [di], dh
    mov [di + 1], al
    mov [di + 2], dl
    add di, 3
    ret

; Load CX colours from clut, the first one has the number BL. While a colour is
; loaded the whole screen shows it, so this has to fit into the vertical
; blanking. In mode 0 there are 25 lines from VSYNC to the picture, 0.85 ms, and
; 16 colours take about 0.4 ms. So everything is computed before, and no
; interrupt may come between. BH goes to the Steuerregister at the end. Changes
; AX, CX, DX, SI.
load_clut:
    push cx
    call gdc_fence              ; the Steuerregister also selects the planes
    pop cx
load_clut_idle:                 ; the same if the GDC is not drawing
    mov BYTE [clutChanged], 1
    mov si, clut
    mov ah, bl
    or ah, PALETTE_LOAD
    mov dx, necStatusPort
    pushf
    load_clut_sync_end:         ; what is left of a VSYNC may be too short
        in al, dx
        test al, STATUS_VSYNC
        jnz load_clut_sync_end
    load_clut_sync:
        sti
        nop                     ; interrupts come here
        cli
        in al, dx
        test al, STATUS_VSYNC
        jz load_clut_sync
    mov dx, colCtrlPort
    load_clut_color:
        mov al, ah
        out dx, al
        mov dl, palRedPort & 0xff
        lodsb
        out dx, al
        mov dl, palGreenPort & 0xff
        lodsb
        out dx, al
        mov dl, palBluePort & 0xff
        lodsb
        out dx, al
        mov dl, colCtrlPort & 0xff
        inc ah
        loop load_clut_color
    mov al, bh
    out dx, al
    popf
    ret

; On the VGA this loads a register of the DAC, and programs give the EGA
; colour of the number they want to change. Below 16 it is taken as the colour
; number, which is the same with the default palette, apart from 6.
palette_rgb:
    mov ch, bl                  ; red
    mov bl, al
    mov al, cl                  ; green
    mov cl, 4
    shr dl, cl
    and al, 0xf0
    or dl, al
    mov dh, ch
    shr dh, cl                  ; DX = 0RGB
    and bx, 0x3f
    mov ax, bx
    cmp al, 16
    jb load_color
    mov bx, 15
    palette_rgb_search:
        cmp al, [bx + ega_colors]
        jne palette_rgb_next
        push ax
        push dx
        call load_color
        pop dx
        pop ax
    palette_rgb_next:
        dec bx
        jns palette_rgb_search
    ret

allpalette: ; es:[bx] --> 16 EGA colours
    mov BYTE [$stat], grOk
    mov si, bx
    mov di, clut
    xor bx, bx
    allpalette_color:
        es lodsb
        mov [bx + ega_colors], al
        call ega_to_rgb
        call put_clut
        inc bx
        cmp bx, 16
        jb allpalette_color
    mov bx, CTRL_IDLE << 8      ; BL = 0, the first colour
    mov cx, 16
    jmp load_clut

; Back to the colours of the BIOS, if a program has changed them. The BIOS loads
; them only when the computer starts, not with a video mode. Called in text mode.
; Its function 1Fh is no help: in text modes VE89.SYS calls the BIOS at F000:F065,
; which ignores all functions from 14h.
restore_palette:
    cmp BYTE [clutChanged], 0
    je restore_palette_end
    push bx
    push si
    push di
    mov di, clut
    xor bx, bx
    restore_palette_color:
        mov al, [bx + default_colors]
        mov [bx + ega_colors], al
        call ega_to_rgb
        call put_clut
        inc bx
        cmp bx, 16
        jb restore_palette_color
    xor bx, bx                  ; BH: the text modes have 0 there
    mov cx, 16
    call load_clut_idle
    mov BYTE [clutChanged], 0
    pop di
    pop si
    pop bx
restore_palette_end:
    ret
