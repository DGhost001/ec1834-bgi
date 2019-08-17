; This file implementes the switching of the video pages
; Not all modes have sufficent Video RAM for pages. See also the VideoPageTable

SwitchPageSequence:
SwitchPageSequence_page:    dw WRITE_NEC_PRAM_24bit, 0, 0
                            dw CMD_EOF << 8

setActiveVideoPage:
    push ax
    cmp al, 16
    jge setActiveVideoPage_End
    xor ah,ah
    mov [activePage], ax
setActiveVideoPage_End:
    pop ax
    retf

setVisibleVideoPage:
    ; Backup the registers
    push ax
    push bx
    push cx
    push dx
    push es
    push si

    ; Get es to point into ds
    push ds
    pop es

    ; Get the offset for the page
    call getCurrentDrawOffset

    ; Generate the page switch sequence
    mov si, SwitchPageSequence_page
    mov [si+2], ax
    mov ax, [$yres]
    inc ax
    times 4 shl al, 1
    add dl, al
    mov [si+4], dl

    ; Upload it to the GDC
    mov si, SwitchPageSequence
    call nec_cmd_exec

    pop si
    pop es
    pop dx
    pop cx
    pop bx
    pop ax
    retf
