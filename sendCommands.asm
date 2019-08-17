necCmdPort equ 0x3d2
necStatusPort equ 0x3d0
necFifoInPort equ 0x3d0
necFifoOutPort equ 0x3d2

FIGS  equ 0b01001100
CURS  equ 0b01001001
WDAT  equ 0b00100000
PRAM  equ 0b01110000
FIGD  equ 0b01101100
GCHRD equ 0b01101000
MASK  equ 0x4a
CURD  equ 0b11100000
SYNC  equ 0b00001111
PITCH equ 0b01000111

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
CMD_CPY equ 6 << 4
CMD_CAL equ 7 << 4
CMD_RET equ 8 << 4
CMD_SUB equ 9 << 4
;CMD_MOV equ 9 << 4
;CMD_LIN equ 10 << 4
;CMD_REC equ 11 << 4
;CMD_ARC equ 12 << 4
;CMD_FIL equ 13 << 4
;CMD_CHR equ 14 << 4

GDC_MODUS_REG   equ 8
GDC_COLOR_REG   equ 9
GDC_STATUS_REG  equ 10
GDC_RED_REG     equ 11
GDC_CHAR_REG    equ 12
GDC_GREEN_REG   equ 13
GDC_CTRL_REG    equ 14
GDC_BLUE_REG    equ 15

START_NEC_DRAWING       equ CMD_COL << 8  | 0<<8 | FIGD
START_NEC_FILLING       equ CMD_COL << 8  | 0<<8 | GCHRD
WRITE_NEC_PRAM_8bit     equ CMD_COL << 8  | 1<<8 | PRAM
WRITE_NEC_PRAM_16bit    equ CMD_COL << 8  | 2<<8 | PRAM
WRITE_NEC_PRAM_24bit    equ CMD_COL << 8  | 3<<8 | PRAM
WRITE_NEC_PRAM_64bit    equ CMD_COL << 8  | 8<<8 | PRAM
SET_NEC_REPLACE_MODE    equ CMD_COL << 8  | 0<<8 | WDAT
SET_NEC_MASK_REGISTER   equ CMD_COL << 8  | 2<<8 | MASK
SET_NEC_CURSOR          equ CMD_COL << 8  | 3<<8 | CURS
SET_GDC_COLOR_PLANE     equ CMD_GDC << 8  | GDC_CTRL_REG << 8 | 0x20
SET_GDC_LINE_PARAM      equ CMD_COL << 8  | 9<<8 | FIGS
SET_GDC_RECT_PARAM      equ CMD_COL << 8  | 0b01000000 << 8 | FIGS ; Rectangle and DIR 0
SET_GDC_GCHAR_PARAM     equ CMD_COL << 8  | 7 << 8 | FIGS
SET_SYNC_SETTINGS       equ CMD_COL << 8  | 8 << 8 | SYNC
SET_PITCH_SETTINGS      equ CMD_COL << 8  | 1 << 8 | PITCH
SET_GDC_COLOR_PLANE_1   equ SET_GDC_COLOR_PLANE  | 0b0001
SET_GDC_COLOR_PLANE_2   equ SET_GDC_COLOR_PLANE  | 0b0010
SET_GDC_COLOR_PLANE_3   equ SET_GDC_COLOR_PLANE  | 0b1001
SET_GDC_COLOR_PLANE_4   equ SET_GDC_COLOR_PLANE  | 0b1010
SET_GDC_COLOR_PLANE_ALL equ SET_GDC_COLOR_PLANE  | 0b1111
SET_NEC_MASK_MODE       equ SET_NEC_REPLACE_MODE | 0
SET_NEC_XOR_MODE        equ SET_NEC_REPLACE_MODE | 1
SET_NEC_CLEAR_MODE      equ SET_NEC_REPLACE_MODE | 2
SET_NEC_SET_MODE        equ SET_NEC_REPLACE_MODE | 3

%macro enablePlane 3
    test %1, (1<<(%2-1))
    jnz %%select
        mov WORD [%3], SET_NEC_CLEAR_MODE
        jmp %%done
    %%select:
        mov WORD [%3], SET_NEC_MASK_MODE
    %%done:
%endmacro

%macro enablePlaneSet 3
    test %1, (1<<(%2-1))
    jnz %%select
        mov WORD [%3], SET_NEC_CLEAR_MODE
        jmp %%done
    %%select:
        mov WORD [%3], SET_NEC_SET_MODE
    %%done:
%endmacro

nec_color_select_table:
    db 0x00 ;color 0
    db 0x10 ;color 1
    db 0x20 ;color 2
    db 0x30 ;color 3
    db 0x90 ;color 4
    db 0x91 ;color 5
    db 0x92 ;color 6
    db 0x93 ;color 7
    db 0xa0 ;color 8
    db 0xa1 ;color 9
    db 0xa2 ;color 10
    db 0xa3 ;color 11
    db 0xb0 ;color 12
    db 0xb1 ;color 13
    db 0xb2 ;color 14
    db 0xb3 ;color 15

nec_cmd_jmp_table:
    dw cmd_nop
    dw cmd_gdc
    dw cmd_col
    dw cmd_wfi
    dw cmd_dfi
    dw cmd_eof
    dw cmd_cpy
    dw cmd_cal
    dw cmd_ret
    dw cmd_sub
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
    ;call waitForNecReady
    ;Prevent FIFO overruns
    mov cx,ax
    mov dx, necFifoInPort
    cmd_nec_send_wait1:
    in al,dx
    test al,2
    jnz cmd_nec_send_wait1
    mov ax, cx

    mov dx, necCmdPort
    out dx,al
    mov cl,ah
    xor ch,ch
    or cl,cl
    jz nec_cmd_exec
    mov dx, necFifoInPort
    ;call waitForFifoEmpty
    cmd_nec_send_param:
        ;Prevent FIFO overruns
        in al,dx
        test al,2
        jnz cmd_nec_send_param
        lodsw
        out dx,al
        dec cx
        jz nec_cmd_exec
        ;Prevent FIFO overruns
        cmd_nec_send_param_wait2:
        in al,dx
        test al,2
        jnz cmd_nec_send_param_wait2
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
    mov cx,-1
    mov dx,necStatusPort
    cmd_wfi_waitForFifoEmpty_Loop:
        in al,dx
        test al,2
        jz cmd_wfi_waitForFifoEmpty_ready
    loop cmd_wfi_waitForFifoEmpty_Loop
cmd_wfi_waitForFifoEmpty_ready:
    jmp nec_cmd_exec

cmd_dfi:
    mov cx, -1
    mov dx, necStatusPort
    cmd_dfi_waitForNecReady_Loop:
        in al,dx
        test al,8
        jz cmd_dfi_waitForNecReady_ready
    loop cmd_dfi_waitForNecReady_Loop
cmd_dfi_waitForNecReady_ready:
    jmp nec_cmd_exec

cmd_eof:
    ret

cmd_cpy:
    mov cl, al ; al -> cl byte count
    xor ch, ch
    lodsw
    mov di, ax
    lodsw
    push si
    mov si, ax
    rep movsw
    pop si
    jmp nec_cmd_exec

cmd_cal:
    lodsw
    push si
    mov ax, si
    ret

cmd_ret:
    pop si
    ret

cmd_sub:
    mov bx,ax
    lodsw
    push si
    call ax
    pop si
    jmp nec_cmd_exec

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
    and BYTE [si], 0xf0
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
    times 4 shr al,1
    and BYTE [si], 0xf0
    or [si], al
    pop bx
    pop ax
    ret