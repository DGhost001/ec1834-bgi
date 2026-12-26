; This file implementes the switching of the video pages
; Not all modes have sufficent Video RAM for pages. See also the VideoPageTable

SwitchPageSequence:         dw CMD_FENCE
SwitchPageSequence_page:    dw WRITE_NEC_PRAM_24bit, 0, 0
                            dw CMD_END

setActiveVideoPage:
    push ax
    push bx
    push dx
    push ds
    push cs
    pop ds

    cmp al, 16
    jae setActiveVideoPage_End
    xor ah,ah
    call getPageOffset
    mov [pageOffset], ax
    mov [pageOffset + 2], dx
setActiveVideoPage_End:
    pop ds
    pop dx
    pop bx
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
    push ds
    push cs
    pop  ds

    ; Get es to point into ds
    push ds
    pop es

    ; Get the offset for the page
    call getPageOffset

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

    pop ds
    pop si
    pop es
    pop dx
    pop cx
    pop bx
    pop ax
    retf
