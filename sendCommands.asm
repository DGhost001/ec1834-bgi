necCmdPort equ 0x3d2
necStatusPort equ 0x3d0
necFifoInPort equ 0x3d0
necFifoOutPort equ 0x3d2

FIGS equ 0b01001100
CURS equ 0b01001001
WDAT equ 0b00100000
PRAM equ 0b01110000
FIGD equ 0b01101100
MASK equ 0x4a
CURD equ 0b11100000


waitForNecReady: ; Wait for the NEC to signal cmd finished, will change no registers
    push cx
    push dx
    push ax
    mov cx, -1
    mov dx, necStatusPort
    waitForNecReady_Loop:
        in al,dx
        test al,8
        jz waitForNecReady_ready
    loop waitForNecReady_Loop
waitForNecReady_ready:
    pop ax
    pop dx
    pop cx
    ret

waitForFifoEmpty: ; Wait for the NEC to signal that the FiFo is no longer full; Will change no register
    push cx
    push dx
    push ax
    mov cx,-1
    mov dx,necStatusPort
    waitForFifoEmpty_Loop:
        in al,dx
        test al,2
        jz waitForFifoEmpty_ready
    loop waitForFifoEmpty_Loop
waitForFifoEmpty_ready:
    pop ax
    pop dx
    pop cx
    ret

waitForFifoData: ; Wait for the NEC to signal that the FiFo is no longer full; Will change no register
    push cx
    push dx
    push ax
    mov cx,-1
    mov dx,necStatusPort
    waitForFifoData_Loop:
        in al,dx
        test al,1
        jnz waitForFifoData_ready
    loop waitForFifoData_Loop
waitForFifoData_ready:
    pop ax
    pop dx
    pop cx
    ret

sendNecCommand: ; Send a command to the NEC will not save any register
    call waitForNecReady
    pop ax
    mov dx, necCmdPort
    out dx,al
    mov cl,ah
    xor ch,ch
    or cl,cl
    jz sendNecCommand_end
    mov dx, necFifoInPort
    sendNecCommand_loop:
        pop ax
        call waitForFifoEmpty
        out dx,al
        dec cx
        jz sendNecCommand_end
        call waitForFifoEmpty
        mov dx, necFifoInPort
        mov al,ah
        out dx,al
    loop sendNecCommand_loop
sendNecCommand_end:
    ret

setNecMaskRegister: ; Set ax into the NEC Mask register
    push ax
    mov ax,0x0200 | MASK ; CMD 0x4a and 2 bytes parameter
    push ax
    jmp sendNecCommand

startNecDrawing:
    mov ax, FIGD
    push ax
    jmp sendNecCommand

writeNecPram: ; Write al into NEC PRAM at address ah
    push ax
    mov al, ah
    mov ah, 1
    or  al, PRAM
    push ax
    jmp sendNecCommand

setNecReplaceMode: ; Write the replace mode from al to the NEC
    and ax,3
    or  ax, WDAT
    push ax
    jmp sendNecCommand

getNecCursorPos: ; Returns the current cursor position in ax,bx
    call waitForNecReady
    mov dx,necCmdPort
    mov al, CURD
    out dx,al
    mov dx, necFifoOutPort
    call waitForFifoData ; Wait for the NEC to provide the cursor position
    in al, dx   ; Read EADL
    mov bl, al
    in al, dx   ; Read EADM
    mov bh, al
    push bx
    in al, dx   ; Read EADH
    mov al, bl
    in al, dx   ; Read ADL
    mov bh, al
    mov dl, bl
    mov bl, bh
    and dl, 3
    xor dh,dh
    pop ax
    push bx
    mov bx, 80
    div bx
    mov bx, ax ; Y is now in the bx register
    mov ax, dx ; Get the reminder into dx
    mov cl, 3
    shl ax, cl
    pop dx
    and dl, 7
    or al, dl  ; Combine the pixel and the word address
    ret
