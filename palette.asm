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

ega_colors: times 16 db 0       ; the EGA colour of each colour number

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
    push ax
    push bx
    call gdc_fence              ; the Steuerregister also selects the planes
    pop bx
    pop ax

; Give colour number BX the EGA colour AL. Keeps BX.
load_ega:
    mov [bx + ega_colors], al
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

; Give colour number BX the colour DX = 0RGB. Changes AX, CX, DX.
load_color:
    mov cx, dx
    not cx                      ; the palette RAM inverts
    mov dx, colCtrlPort
    mov al, bl
    or al, PALETTE_LOAD
    out dx, al
    mov dl, palRedPort & 0xff
    mov al, ch
    out dx, al
    mov dl, palGreenPort & 0xff
    mov al, cl
    times 4 shr al, 1
    out dx, al
    mov dl, palBluePort & 0xff
    mov al, cl
    out dx, al
    mov dl, colCtrlPort & 0xff
    mov al, CTRL_IDLE
    out dx, al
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
    push dx
    push bx
    call gdc_fence
    pop ax
    pop dx
    mov bx, ax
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
    call gdc_fence
    mov dx, necStatusPort       ; in the vertical blanking, as the screen
    allpalette_sync_end:        ; shows the colour that is being loaded
        in al, dx
        test al, STATUS_VSYNC
        jnz allpalette_sync_end
    allpalette_sync:
        in al, dx
        test al, STATUS_VSYNC
        jz allpalette_sync
    xor bx, bx
    allpalette_color:
        es lodsb
        call load_ega
        inc bx
        cmp bx, 16
        jb allpalette_color
    ret
