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

; Idea for a simple command based NEC Card Programmer
; * Everything is aligned to 16bit!
;
; Command:
; +-----------+-------------+----------------------+
; | 4 bit Inst|4 bit param1 |8  bit param 2        |
; +-----------+-------------+----------------------+
; After a command there are may be optional more parameter words, the words are always read in low; high order.
; Fill the last high word with 0 if a non aligned parameter length is required
; available commands:
; 0 - NOP     - Placeholder
; 1 - NEC CMD - param1 = num of parameter bytes; param2: Nec CMD; Additional parameter as given in param1
; 2 - COL Register - param1 - register number; param2 - value
; 3 - Wait for FiFo Empty (Normally not needed will always be checked with NEC CMD )
; 4 - Wait for Draw finish
; 5 - End of command sequence

CMD_NOP equ 0
CMD_GDC equ 1 << 4
CMD_COL equ 2 << 4
CMD_WFI equ 3 << 4
CMD_DFI equ 4 << 4
CMD_EOF equ 5 << 4

GDC_MODUS_REG   equ 8
GDC_COLOR_REG   equ 9
GDC_STATUS_REG  equ 10
GDC_RED_REG     equ 11
GDC_CHAR_REG    equ 12
GDC_GREEN_REG   equ 13
GDC_CTRL_REG    equ 14
GDC_BLUE_REG    equ 15

START_NEC_DRAWING     equ CMD_COL << 8  | 0<<8 | FIGD
WRITE_NEC_PRAM_8bit   equ CMD_COL << 8  | 1<<8 | PRAM
WRITE_NEC_PRAM_16bit  equ CMD_COL << 8  | 2<<8 | PRAM
SET_NEC_REPLACE_MODE  equ CMD_COL << 8  | 0<<8 | WDAT
SET_NEC_MASK_REGISTER equ CMD_COL << 8  | 2<<8 | MASK
SET_NEC_CURSOR        equ CMD_COL << 8  | 3<<8 | CURS
SET_GDC_COLOR_PLANE   equ CMD_GDC << 8  | GDC_CTRL_REG << 8 | 0x20
SET_GDC_COLOR_PLANE_ALL equ CMD_GDC << 8  | GDC_CTRL_REG << 8 | 0x2f
SET_NEC_CLEAR_MODE    equ SET_NEC_REPLACE_MODE | 2
SET_NEC_SET_MODE      equ SET_NEC_REPLACE_MODE | 0
nec_color_select_table:
    db 0xff ;color 0
    db 0x11 ;color 1
    db 0x22 ;color 2
    db 0x33 ;color 3
    db 0x99 ;color 4
    db 0x91 ;color 5
    db 0x92 ;color 6
    db 0x93 ;color 7
    db 0xaa ;color 8
    db 0xa1 ;color 9
    db 0xa2 ;color 10
    db 0xa3 ;color 11
    db 0xbb ;color 12
    db 0xb1 ;color 13
    db 0xb2 ;color 14
    db 0xff ;color 15

nec_cmd_jmp_table:
    dw cmd_nop
    dw cmd_gdc
    dw cmd_col
    dw cmd_wfi
    dw cmd_dfi
    dw cmd_eof
    dw cmd_nop
    dw cmd_nop
    dw cmd_nop
    dw cmd_nop
    dw cmd_nop
    dw cmd_nop
    dw cmd_nop
    dw cmd_nop
    dw cmd_nop
    dw cmd_nop

; This is the entry point for the command executor
; DS:SI points to the start of the
nec_cmd_exec:
    lodsw ; Load [si] -> ax; inc si
    xor bx,bx
    mov bl, ah
    and ah, 0x0f
    and bl, 0xf0
    shr bl,1
    shr bl,1
    shr bl,1
    add bx, nec_cmd_jmp_table
    jmp [bx]
;----- The NOP -----
cmd_nop:
    jmp nec_cmd_exec

;----- The NEC Command -----
cmd_col:
    call waitForNecReady
    mov dx, necCmdPort
    out dx,al
    mov cl,ah
    xor ch,ch
    or cl,cl
    jz nec_cmd_exec
    mov dx, necFifoInPort
    cmd_nec_send_param:
        lodsw
        call waitForFifoEmpty
        out dx,al
        dec cx
        jz nec_cmd_exec
        call waitForFifoEmpty
        mov al,ah
        out dx,al
    loop cmd_nec_send_param
    jmp nec_cmd_exec

cmd_gdc:
    mov dx, 0x3d0
    add dl, ah
    out dx,al
    jmp nec_cmd_exec

cmd_wfi:
    call waitForFifoEmpty
    jmp nec_cmd_exec

cmd_dfi:
    call waitForNecReady
    jmp nec_cmd_exec

cmd_eof:
    ret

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

write_color_select_low: ; Color given in dl, writes the first pass params into instruction pointed by si, restors registers
    push ax
    push bx
    mov al,dl
    mov bx, nec_color_select_table
    xlatb
    and al, 0x0f
    or [si], al
    pop bx
    pop ax
    ret

write_color_select_hi: ; Color given in dl, writes the first pass params into instruction pointed by si, restors registers
    push ax
    push bx
    mov al,dl
    mov bx, nec_color_select_table
    xlatb
    shr al,1
    shr al,1
    shr al,1
    shr al,1
    or [si], al
    pop bx
    pop ax
    ret