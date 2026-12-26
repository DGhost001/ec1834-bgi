; Reading the video RAM

ROW_WORDS equ 80
row_planes: times 4 * ROW_WORDS db 0    ; one row of each plane, bit 0 = left

read_group      db 0
read_count      dw 0                    ; words

read_sequence:
read_cursor:    dw SET_NEC_CURSOR, 0, 0
                dw CMD_NEC | 4<<8 | FIGS
                db 2                    ; along the line
read_param:     dw 0                    ; words
                db 0
                dw CMD_NEC | RDAT
                dw CMD_END

; Read CX words of all planes from the address AX to row_planes, each plane
; from its start. Changes AX, BX, CX, DX, DI, SI, ES.
read_row:
    mov [read_cursor + 2], ax
    mov [read_count], cx
    mov [read_param], cx        ; one more than needed; NEC's and the
    push ds                     ; emulator's idea of this number differ by one
    pop es
    mov al, PLANES_01
    mov di, row_planes
    call read_row_group
    mov al, PLANES_23
    mov di, row_planes + 2 * ROW_WORDS
read_row_group:
    push ax
    call gdc_fence              ; before the planes change
    pop ax
    mov dx, colCtrlPort
    out dx, al
    mov si, read_sequence
    call nec_cmd_exec
    mov cx, [read_count]
    mov bx, ROW_WORDS - 1
    mov dx, necStatusPort
    read_low:
        in al, dx
        test al, STATUS_DATA_READY
        jz read_low
        mov dl, necFifoOutPort & 0xff
        in al, dx
        mov dl, necStatusPort & 0xff
        stosb
    read_high:
        in al, dx
        test al, STATUS_DATA_READY
        jz read_high
        mov dl, necFifoOutPort & 0xff
        in al, dx
        mov dl, necStatusPort & 0xff
        mov [bx + di], al
        loop read_low
    read_drain:                 ; the rest
        in al, dx
        test al, STATUS_DATA_READY
        jz read_end
        mov dl, necFifoOutPort & 0xff
        in al, dx
        mov dl, necStatusPort & 0xff
        jmp read_drain
read_end:
    ret

getpix: ; read pixel @(ax,bx) to (dl)
    mov BYTE [$stat], grOk
    push ax
    call word_address
    mov cx, 1
    call read_row
    pop cx
    and cl, 7
    mov ah, 1
    shl ah, cl
    xor dl, dl
    mov si, row_planes + 3 * ROW_WORDS
    mov cx, 4
    getpix_plane:
        shl dl, 1
        test [si], ah
        jz getpix_next
        inc dx
    getpix_next:
        sub si, ROW_WORDS
        loop getpix_plane
    ret
