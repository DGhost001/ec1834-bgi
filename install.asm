installFunctionTable:
    dw install_device
    dw install_mode_query
    dw install_mode_name

install:
    mov BYTE [$stat], grOk ;All ok for now
    cmp al, 3
    jae install_error
    mov bx, installFunctionTable
    xor ah,ah
    shl al,1
    add bx,ax
    mov ax, [bx]
    push ax
    ret
install_error:
    mov BYTE [$stat], grError
    ret

install_device:
    mov BYTE [$stat], grOk ;All ok for now
    push ds
    pop es
    cmp cl, NumberOfSupportedModes
    jae install_device_unsuported_mode
    mov [modeToUse], cl
    call detect
    push ds
    pop es
    jne install_device_not_detected
    xor ax,ax
    mov [curX], ax
    mov [curY], ax
    call setModeStatus
    mov bx, statusTable
    ret

install_device_unsuported_mode:
    mov bx, statusTable
    mov BYTE [$stat], grInvalidMode
    ret

install_device_not_detected:
    mov bx, statusTable
    mov BYTE [$stat], grNotDetected
    ret

install_mode_query:
    mov BYTE [$stat], grOk ;All ok for now
    mov cx,NumberOfSupportedModes
    ret

install_mode_name:
    mov BYTE [$stat], grOk ;All ok for now
    cmp cl, NumberOfSupportedModes
    jae install_device_unsuported_mode
    push ds
    pop es
    mov al, cl
    call getModeEntry
    mov bx, [bx + 10]
    ret
