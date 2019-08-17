NumberOfSupportedModes EQU 2

MODE1:	db	24, '640 x 480 16 Colors Mode', 0
MODE2:  db  24, '640 x 350 16 Colors Mode', 0

ModeStringTable:
    dw MODE1
    dw MODE2


installFunctionTable:
    dw install_device
    dw install_mode_query
    dw install_mode_name

install:
    mov BYTE [$stat], grOk ;All ok for now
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
    mov BYTE [$stat], grError ;All ok for now
    ret

install_device:
    mov BYTE [$stat], grOk ;All ok for now
    push ds
    pop es
    mov bx,statusTable
    cmp cl, NumberOfSupportedModes
    jge install_device_unsuported_mode
    mov [modeToUse], cl
    xor ax,ax
    mov [curX], ax
    mov [curY], ax
    ret

install_device_unsuported_mode:
    mov BYTE [$stat], grInvalidMode
    ret

install_mode_query:
    mov BYTE [$stat], grOk ;All ok for now
    mov cx,NumberOfSupportedModes
    ret

install_mode_name:
    mov BYTE [$stat], grOk ;All ok for now
    xor ch,ch
    cmp cl, NumberOfSupportedModes
    jge install_device_unsuported_mode
    push ds
    pop es
    mov bx, ModeStringTable
    shl cx,1
    add bx,cx
    mov bx, [bx]
    ret
