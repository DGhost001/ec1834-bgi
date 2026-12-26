; Access to the graphics controller (GDC, uPD7220) and the COL registers

necCmdPort     equ 0x3d2    ; write: command
necFifoOutPort equ 0x3d2    ; read: data
necStatusPort  equ 0x3d0    ; read
necFifoInPort  equ 0x3d0    ; write: parameter
colBasePort    equ 0x3d0
colCtrlPort    equ 0x3de    ; Steuerregister: selects the planes

STATUS_DATA_READY equ 0x01
STATUS_FIFO_FULL  equ 0x02
STATUS_FIFO_EMPTY equ 0x04

; GDC commands
SYNC  equ 0x0f
WDAT  equ 0x20              ; + drawing mode
ZOOM  equ 0x46              ; screen (bits 4-7), GCHRD (bits 0-3)
PITCH equ 0x47
CURS  equ 0x49
MASK  equ 0x4a
FIGS  equ 0x4c
GCHRD equ 0x68
FIGD  equ 0x6c
PRAM  equ 0x70              ; + address
RDAT  equ 0xa0              ; whole words
CURD  equ 0xe0

MODE_REPLACE equ 0
MODE_XOR     equ 1
MODE_CLEAR   equ 2
MODE_SET     equ 3

; A command sequence is a list of words, ended by CMD_END. The high byte of a
; command has the instruction (bits 4-7) and param1 (bits 0-3), the low byte
; has param2:
;   CMD_END
;   CMD_REG    write param2 to the COL register 3D0h + param1
;   CMD_NEC    send GDC command param2 with param1 parameter bytes. They follow
;              in words, low byte first, filled up to a whole word.
;   CMD_FENCE  wait until the GDC has finished everything sent before
CMD_END   equ 0 << 12
CMD_REG   equ 1 << 12
CMD_NEC   equ 2 << 12
CMD_FENCE equ 3 << 12

GDC_CTRL_REG            equ 14
SET_MODE_REG            equ CMD_REG | 8<<8
VIDEO_ON                equ 0x89    ; the value of mode 8
VIDEO_OFF               equ 0x81

WRITE_NEC_PRAM_16bit    equ CMD_NEC | 2<<8 | PRAM
WRITE_NEC_PRAM_64bit    equ CMD_NEC | 8<<8 | PRAM
SET_NEC_MASK_REGISTER   equ CMD_NEC | 2<<8 | MASK
SET_NEC_CURSOR          equ CMD_NEC | 3<<8 | CURS
SET_GDC_DOT_PARAM       equ CMD_NEC | 0<<8 | FIGS
SET_GDC_LINE_PARAM      equ CMD_NEC | 9<<8 | FIGS
SET_GDC_GCHAR_PARAM     equ CMD_NEC | 7<<8 | FIGS
SET_SYNC_SETTINGS       equ CMD_NEC | 8<<8 | SYNC
SET_PITCH_SETTINGS      equ CMD_NEC | 1<<8 | PITCH

; Planes in the Steuerregister. The GDC reads one group, and writes the planes
; that are enabled. With PLANES_ALL it writes what it has read from planes 2
; and 3 to planes 0 and 1 as well, so this is for whole words only.
PLANES_01   equ 0x20
PLANES_23   equ 0x28
PLANE_LOW   equ 1
PLANE_HIGH  equ 2
PLANES_BOTH equ PLANE_LOW | PLANE_HIGH
PLANES_ALL  equ 0x2f
SET_GDC_COLOR_PLANE_ALL equ CMD_REG | GDC_CTRL_REG<<8 | PLANES_ALL

nec_cmd_jmp_table:
    dw cmd_end
    dw cmd_reg
    dw cmd_nec
    dw cmd_fence

; Run the command sequence at DS:SI. Changes AX, BX, CX, DX, SI.
nec_cmd_exec:
    lodsw
    mov bl, ah
    and ah, 0x0f
    and bx, 0x00f0
    times 3 shr bl, 1
    jmp [bx + nec_cmd_jmp_table]

cmd_end:
    ret

cmd_reg:
    mov dx, colBasePort
    add dl, ah
    out dx, al
    jmp nec_cmd_exec

cmd_fence:
    call gdc_fence
    jmp nec_cmd_exec

cmd_nec:
    mov cl, ah
    xor ch, ch
    call gdc_command
    mov dx, necFifoInPort
    jcxz nec_cmd_exec
    cmd_nec_low:
        in al, dx
        test al, STATUS_FIFO_FULL
        jnz cmd_nec_low
        lodsw
        out dx, al
        dec cx
        jz nec_cmd_exec
    cmd_nec_high:
        in al, dx
        test al, STATUS_FIFO_FULL
        jnz cmd_nec_high
        mov al, ah
        out dx, al
        loop cmd_nec_low
    jmp nec_cmd_exec

; Send the GDC command AL. Changes AX, DX.
gdc_command:
    mov ah, al
    mov dx, necStatusPort
    gdc_command_wait:
        in al, dx
        test al, STATUS_FIFO_FULL
        jnz gdc_command_wait
    mov al, ah
    mov dx, necCmdPort
    out dx, al
    ret

; Wait until the GDC has finished. Changes AX, CX, DX.
; The drawing bit of the status can't tell: it drops between the rows of a
; fill. CURD is answered only after the commands before it, so its five
; bytes are read and thrown away.
gdc_fence:
    mov al, CURD
    call gdc_command
    mov cx, 5
    gdc_fence_byte:
        mov dx, necStatusPort
        gdc_fence_wait:
            in al, dx
            test al, STATUS_DATA_READY
            jz gdc_fence_wait
        mov dx, necFifoOutPort
        in al, dx
        loop gdc_fence_byte
    ret
