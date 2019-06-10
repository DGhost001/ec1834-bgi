installFunctionTable:
    dw install_device
    dw install_mode_query
    dw install_mode_name

install:
    mov WORD [$stat], grOk ;All ok for now
    cmp al, 3
    jge install_error
    mov bx, installFunctionTable
    xor ah,ah
    shl al,1
    add bx,ax
    mov ax, [bx]
    push ax
    ret
install_error:
    mov WORD [$stat], grError ;All ok for now
    ret

install_device:
    mov WORD [$stat], grOk ;All ok for now
    push ds
    pop es
    mov bx,statusTable
    or cl,cl
    jnz install_device_unsuported_mode
    mov [modeToUse], cl
    xor ax,ax
    mov [curX], ax
    mov [curY], ax
    ret

install_device_unsuported_mode:
    mov WORD [$stat], grInvalidMode
    ret

install_mode_query:
    mov WORD [$stat], grOk ;All ok for now
    mov cx,1
    ret
MODE1:	db	24, '640 x 480 16 Colors Mode', 0


install_mode_name:
    mov WORD [$stat], grOk ;All ok for now
    or cx,cx
    jnz install_device_unsuported_mode
    push ds
    pop es
    mov bx, MODE1
    ret
