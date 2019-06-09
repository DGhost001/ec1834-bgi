init:
    xor ax,ax
    mov al, 8
    int 10
    ret

post:
    xor ax,ax
    mov al,3
    int 10
    ret

clear:
    ;@TODO: Set Color is missing here
    ; Move cursor to 0,0
    xor ax,ax
    push ax
    push ax
    push ax
    mov ax,0x0300 | CURS
    push ax
    call sendNecCommand
    mov ax,0xffff
    call setNecMaskRegister
    mov cx,480
    clear_LineLoop:
        push cx
        mov ax,80
        mov bl, ah
        xor bh,bh
        push bx
        mov bh,al
        mov bl,2
        push bx
        mov ax, 0x0300 | FIGS
        call sendNecCommand
        call waitForNecReady
        mov dx, necCmdPort
        mov al, WDAT
        out dx,al
        mov cx,160
        mov dx, necFifoInPort
        xor al,al
        clear_data_loop:
            call waitForNecReady
            out dx,al
        loop clear_data_loop
        pop cx
    loop clear_LineLoop
    xor ax,ax
    push ax
    push ax
    push ax
    mov ax,0x0300 | CURS
    push ax
    call sendNecCommand
    xor ax,ax
    mov [curX], ax
    mov [curY], ax
    mov ax,0x0101
    jmp setNecMaskRegister
