; Active and visible page. A page that the mode does not have is ignored.

page_sequence:  dw CMD_FENCE
page_start:     dw WRITE_NEC_PRAM_16bit, 0
                dw CMD_END

setActiveVideoPage: ; (al) = page
    push ax
    push bx
    push dx
    push ds
    push cs
    pop ds
    call getPageOffset
    jc setActiveVideoPage_end
    mov [pageOffset], ax
setActiveVideoPage_end:
    pop ds
    pop dx
    pop bx
    pop ax
    retf

setVisibleVideoPage: ; (al) = page
    push ax
    push bx
    push cx
    push dx
    push si
    push ds
    push cs
    pop ds
    call getPageOffset
    jc setVisibleVideoPage_end
    mov [page_start + 2], ax
    mov si, page_sequence
    cld
    call nec_cmd_exec
setVisibleVideoPage_end:
    pop ds
    pop si
    pop dx
    pop cx
    pop bx
    pop ax
    retf
