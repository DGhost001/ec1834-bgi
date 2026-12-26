; The video modes. Each one starts from mode 8 of VE89.SYS, 640x480 with 16
; colours, and changes the timing where it has fewer lines.

mode0InitSequence:
    dw CMD_END

; Graphics, drawing only in the blanking (no snow), DRAM refresh, as mode 8
SYNC_MODE equ 0x16

mode1InitSequence:           ; 640x350, 69 Hz, the VGA timing
    dw CMD_FENCE
    dw SET_MODE_REG | VIDEO_OFF
    dw SET_SYNC_SETTINGS
        db SYNC_MODE
        db 0x26             ; 40 display words a line - 2
        db 0x45             ; HS = 6 words, VS = 2 lines
        db 0x04             ; HFP = 2 words
        db 0x01             ; HBP = 2 words
        db 0x25             ; VFP = 37 lines
        db 0x5e, 0xf1       ; 350 lines, VBP = 60 lines
    dw SET_PITCH_SETTINGS, 80   ; SYNC sets it to 40
    dw CMD_FENCE
    dw SET_MODE_REG | VIDEO_ON
    dw CMD_END

mode2InitSequence:           ; 640x400, 62 Hz, the timing of the text modes
    dw CMD_FENCE
    dw SET_MODE_REG | VIDEO_OFF
    dw SET_SYNC_SETTINGS
        db SYNC_MODE
        db 0x26             ; 40 display words a line - 2
        db 0x82             ; HS = 3 words, VS = 4 lines
        db 0x0c             ; HFP = 4 words
        db 0x04             ; HBP = 5 words
        db 0x19             ; VFP = 25 lines
        db 0x90, 0xb5       ; 400 lines, VBP = 45 lines
    dw SET_PITCH_SETTINGS, 80
    dw CMD_FENCE
    dw SET_MODE_REG | VIDEO_ON
    dw CMD_END

; For each mode: init sequence, pages, largest x and y, aspect ratio, name.
; The video RAM has 65536 words. The aspect ratios of 640x480 and 640x350 are
; those of Borland's VGA driver, 640x400 is for a 4:3 picture.
ModeTable:
    dw mode0InitSequence, 1, 640-1, 480-1, 10000, MODE0
    dw mode1InitSequence, 2, 640-1, 350-1, 7750, MODE1
    dw mode2InitSequence, 2, 640-1, 400-1, 8333, MODE2
MODE_ENTRY equ 12
NumberOfSupportedModes equ ($ - ModeTable) / MODE_ENTRY

; The names start with their length
MODE0:  db 24, '640 x 480 16 Colors Mode', 0
MODE1:  db 24, '640 x 350 16 Colors Mode', 0
MODE2:  db 24, '640 x 400 16 Colors Mode', 0

; Entry of the mode AL in BX. Changes AX.
getModeEntry:
    mov ah, MODE_ENTRY
    mul ah
    add ax, ModeTable
    mov bx, ax
    ret

; Offset of the page AL in AX. Carry set if the mode does not have this page.
; Changes BX, DX.
getPageOffset:
    push ax
    mov al, [modeToUse]
    call getModeEntry
    pop ax
    xor ah, ah
    cmp ax, [bx + 2]
    jae getPageOffset_none
    mov dx, 80
    mul dx
    mov dx, [bx + 6]
    inc dx
    mul dx                  ; below 65536, so the carry is clear
    ret
getPageOffset_none:
    stc
    ret

; Describe the current mode in the status table. The kernel copies the table
; at install, before init. Changes AX, BX.
setModeStatus:
    mov al, [modeToUse]
    call getModeEntry
    mov ax, [bx + 4]
    mov [$xres], ax
    mov [$xefres], ax
    mov ax, [bx + 6]
    mov [$yres], ax
    mov [$yefres], ax
    mov ax, [bx + 8]
    mov [$aspec], ax
    ret

BIOS_MODE equ 8             ; 640x480 with 16 colours, needs VE89.SYS

; Zero flag set if the BIOS has mode 8. Without VE89.SYS it sets mode 0
; instead. This is tried only once. The mode is set back, as the kernel
; asks for the mode to return to after the install. Changes AX, BX.
detect:
    cmp BYTE [detected], 1
    je detect_end
    mov ah, 0x0f
    int 0x10
    push ax
    mov ax, BIOS_MODE
    int 0x10
    mov ah, 0x0f
    int 0x10
    cmp al, BIOS_MODE
    pop ax
    pushf
    xor ah, ah
    int 0x10
    popf
    jne detect_end
    mov BYTE [detected], 1
    cmp al, al
detect_end:
    ret

init: ; es:[bx] = table of the kernel. Not in Borland's manual: 12 bytes on it
      ; has the pointer to the buffer for flood fills, and then its size
    mov ax, [es:bx + 12]
    mov [floodBuf], ax
    mov ax, [es:bx + 14]
    mov [floodBuf + 2], ax
    mov ax, [es:bx + 16]
    mov [floodSize], ax
    cmp BYTE [detected], 1  ; the kernel calls this even if install failed
    jne init_end
    mov BYTE [$stat], grOk
    mov ax, BIOS_MODE
    int 0x10
    mov al, [modeToUse]
    call getModeEntry
    mov si, [bx]
    call nec_cmd_exec
    mov WORD [pageOffset], 0
    mov BYTE [writeMode], 0
init_end:
    ret

post:
    mov BYTE [$stat], grOk
    call gdc_fence
    mov ax, 0x0003
    int 0x10
    ret

CLEAR_WORDS equ 16000       ; the GDC's counter has 14 bits

clear_sequence:             ; whole words, so all planes can be written at once
                    dw CMD_FENCE
                    dw SET_GDC_COLOR_PLANE_ALL
clear_cursor:       dw SET_NEC_CURSOR, 0, 0
                    dw SET_NEC_MASK_REGISTER, 0xffff
                    dw CMD_END

clear_block:        dw CMD_NEC | 3<<8 | FIGS
                    db 2                        ; along the line
clear_count:        dw 0                        ; words - 1
                    db 0                        ; fills up the last word
                    dw CMD_NEC | 2<<8 | WDAT | MODE_CLEAR, 0xffff
                    dw CMD_END

clear:
    mov BYTE [$stat], grOk
    xor ax, ax
    mov [curX], ax
    mov [curY], ax
    mov ax, [pageOffset]
    mov [clear_cursor + 2], ax
    mov si, clear_sequence
    call nec_cmd_exec
    mov ax, [$yres]
    inc ax
    mov dx, 80
    mul dx                  ; words of a page
    clear_next:
        mov cx, CLEAR_WORDS
        cmp ax, cx
        jae clear_send
        mov cx, ax
    clear_send:
        sub ax, cx
        push ax
        dec cx
        mov [clear_count], cx
        mov si, clear_block
        call nec_cmd_exec
        pop ax
        or ax, ax
        jnz clear_next
    ret
