move: ; set c.p. (ax,bx) = (x,y)
    mov [curX], ax
    mov [curY], bx
    mov dx,ax
    and dx,7
    mov cl, 4
    shl dl, cl
    dec cl
    shr ax, cl
    ; At this point dx contains the in word pixel address
    ; an ax contains the word in row address
    push ax
    push bx
    pop ax
    pop bx
    push dx
    mov dx,80
    mul dx ; Now DX:AX contain the begin of row word address
    add ax,bx ; Now DX:AX contain the Pixel Word address
    pop bx
    and dl,3
    add bl, dl; The upper part of the Pixel word is now combined with the pixel address
    push bx
    push bx
    push ax
    mov ax,0x300 | CURS
    push ax
    call sendNecCommand ; The CURS command changes the MASK to an unusable value
    pop bx
    mov cl,4
    shr bl,cl
    mov cl,bl
    mov ax,0x0101 ; A Good pixel mask for the first pixel
    shl ax,cl     ; Move the mask to the correct pixel
    jmp setNecMaskRegister ; This will return to the caller

putpix: ; put (dl) to pixel @(ax,bx)
    push dx
    call move
    pop dx
    ;@TODO: Set Color is missing here
    xor ax,ax
    push ax
    mov ax,0x0100 | FIGS
    call sendNecCommand
    mov ax, FIGD
    jmp sendNecCommand
