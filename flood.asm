; Flood fill
;
; The area is taken apart into spans, that is pieces of a row between pixels
; of the border colour or the edges of the viewport. Searching a span means to
; find its neighbours in the rows above and below. A span is known until all
; its neighbours are searched, too. Nobody asks for it again then, so it is
; drawn and forgotten. That way it does not matter what the fill looks like,
; and the list stays short. Spans of the same width in rows that follow each
; other are drawn as one bar.
;
; The list is in the kernel's buffer (SetGraphBufSize, 4096 bytes if not set).
; Turbo Pascal's kernel puts the stack at the end of this buffer before it
; calls the driver, so the list has to end below it.

SPAN_Y      equ 0               ; FREE_SPAN = not in use
SPAN_LEFT   equ 2
SPAN_RIGHT  equ 4
SPAN_COUNT  equ 6               ; neighbours to be searched, or NOT_SEARCHED
SPAN_LINK   equ 8               ; next one of the free or not searched spans
SPAN_SIZE   equ 10
FREE_SPAN    equ 0x8000
NOT_SEARCHED equ 0xffff
NO_SPAN      equ 0xffff
FLOOD_STACK  equ 384            ; for our calls and for interrupts

floodBuf    dd 0                ; from the table that INIT gets
floodSize   dw 0

flood_first     dw 0            ; first span
flood_end       dw 0            ; behind the last span
flood_top       dw 0            ; end of the memory
flood_free      dw 0            ; lists by SPAN_LINK
flood_todo      dw 0            ; not searched yet, the latest is the first

bar_left        dw 0            ; to be drawn, -1 = none
bar_right       dw 0
bar_top         dw 0
bar_bottom      dw 0

search_count    dw 0            ; neighbours of search_span not searched yet
search_y        dw 0            ; look for spans in this row,
search_from     dw 0            ; at these pixels
search_to       dw 0
search_span     dw 0

; Pixels of a row with the border colour have a 1. Only a part is read.
border_bits:    times ROW_WORDS db 0
border_color    dw 0, 0         ; 0 for a set bit of the colour, FFh for others
border_y        dw 0            ; the row, -1 = none
border_left     dw 0            ; first and last pixel, inside the viewport
border_right    dw 0
bit_table:      db 1, 2, 4, 8, 16, 32, 64, 128

flood: ; fill the area around (ax,bx) up to the border colour (cl)
       ; Returns al = FFh if the memory was not enough: this is where the kernel
       ; gets grNoFloodMem from. Borland's manual does not say so.
    mov BYTE [$stat], grOk
    call flood_fill
    mov al, [$stat]
    or al, al
    jz flood_ok
    mov al, 0xff
flood_ok:
    ret

flood_fill:
    cmp ax, [clipLeft]
    jl flood_none
    cmp ax, [clipRight]
    jg flood_none
    cmp bx, [clipTop]
    jl flood_none
    cmp bx, [clipBottom]
    jg flood_none
    mov [search_from], ax
    mov [search_to], ax
    mov [search_y], bx
    xor bx, bx
    mov ch, 4
    flood_color:
        shr cl, 1
        sbb al, al
        not al
        mov [bx + border_color], al
        inc bx
        dec ch
        jnz flood_color
    les ax, [floodBuf]
    mov [flood_first], ax
    mov [flood_end], ax
    add ax, [floodSize]
    mov dx, ss
    mov cx, es
    cmp cx, dx
    jne flood_own_stack
    mov ax, sp
    sub ax, FLOOD_STACK
flood_own_stack:
    mov [flood_top], ax
    mov ax, NO_SPAN
    mov [flood_free], ax
    mov [flood_todo], ax
    mov [bar_left], ax
    mov [border_y], ax
    call search_row             ; the span of the start
    jc flood_no_memory
    flood_next:
        mov si, [flood_todo]
        cmp si, NO_SPAN
        je flood_end_bar
        mov [search_span], si
        mov ax, [es:si + SPAN_LINK]
        mov [flood_todo], ax
        mov ax, [es:si + SPAN_LEFT]
        mov [search_from], ax
        mov ax, [es:si + SPAN_RIGHT]
        mov [search_to], ax
        mov WORD [search_count], 0
        mov ax, [es:si + SPAN_Y]
        inc ax
        cmp ax, [clipBottom]
        jg flood_above
        mov [search_y], ax
        call search_row
        jc flood_no_memory
    flood_above:
        mov si, [search_span]
        mov ax, [es:si + SPAN_Y]
        dec ax
        cmp ax, [clipTop]
        jl flood_searched
        mov [search_y], ax
        call search_row
        jc flood_no_memory
    flood_searched:
        mov si, [search_span]
        mov ax, [search_count]
        mov [es:si + SPAN_COUNT], ax
        or ax, ax
        jnz flood_next
        call draw_span
        jmp flood_next

flood_no_memory:                ; what is known is drawn
    mov si, [flood_first]
    flood_rest:
        cmp si, [flood_end]
        jae flood_rest_end
        cmp WORD [es:si + SPAN_Y], FREE_SPAN
        je flood_rest_next
        push si
        call draw_span
        pop si
    flood_rest_next:
        add si, SPAN_SIZE
        jmp flood_rest
flood_rest_end:
    call draw_bar
    mov BYTE [$stat], grNoFloodMem
    ret
flood_end_bar:
    jmp draw_bar
flood_none:
    ret

; Draw the span SI and forget it. Changes all registers but ES and BP.
draw_span:
    mov bx, [es:si + SPAN_Y]
    mov ax, [flood_free]
    mov [es:si + SPAN_LINK], ax
    mov [flood_free], si
    mov WORD [es:si + SPAN_Y], FREE_SPAN
    mov ax, [es:si + SPAN_LEFT]
    mov cx, [es:si + SPAN_RIGHT]
    cmp ax, [bar_left]
    jne draw_span_new
    cmp cx, [bar_right]
    jne draw_span_new
    mov dx, bx
    dec dx
    cmp dx, [bar_bottom]
    je draw_span_below
    inc dx
    inc dx
    cmp dx, [bar_top]
    jne draw_span_new
    mov [bar_top], bx
    ret
draw_span_below:
    mov [bar_bottom], bx
    ret
draw_span_new:
    push ax
    push bx
    push cx
    call draw_bar
    pop cx
    pop bx
    pop ax
    mov [bar_left], ax
    mov [bar_right], cx
    mov [bar_top], bx
    mov [bar_bottom], bx
    ret

draw_bar:
    mov ax, [bar_left]
    cmp ax, -1
    je flood_none
    mov bx, [bar_top]
    mov cx, [bar_right]
    mov dx, [bar_bottom]
    jmp patbar

; Look for the spans of the row search_y that have a pixel between search_from
; and search_to, and add those not known yet. Carry set if the memory is full.
search_row:
    mov dx, [search_from]       ; DX = pixel
search_next:
    cmp dx, [search_to]
    jg search_end
    mov ax, [search_y]
    mov si, [flood_end]
    mov di, [flood_first]
    search_known:
        cmp si, di
        je search_unknown
        sub si, SPAN_SIZE
        cmp ax, [es:si + SPAN_Y]
        jne search_known
        cmp dx, [es:si + SPAN_LEFT]
        jl search_known
        cmp dx, [es:si + SPAN_RIGHT]
        jg search_known
    mov dx, [es:si + SPAN_RIGHT]
    add dx, 2                   ; behind it is a pixel of the border
    cmp WORD [es:si + SPAN_COUNT], NOT_SEARCHED
    je search_count_it
    dec WORD [es:si + SPAN_COUNT]
    jnz search_next
    push dx                     ; this was the last neighbour it waited for
    call draw_span
    pop dx
    jmp search_next
search_count_it:
    inc WORD [search_count]
    jmp search_next
search_end:
    clc
    ret

search_unknown:
    cmp ax, [border_y]
    jne search_read
    cmp dx, [border_left]
    jl search_read
    cmp dx, [border_right]
    jle search_test
search_read:                    ; with 2 words more on both sides
    push dx
    mov ax, [search_from]
    sub ax, 16
    mov cx, [search_to]
    add cx, 16
    call read_border
    pop dx
search_test:
    call test_border
    jz search_found
    search_border:              ; go on to the next pixel that is not border
        inc dx
        cmp dx, [search_to]
        jg search_end
        cmp dx, [border_right]
        jg search_next
        call test_border
        jnz search_border
    jmp search_next

search_found:
    mov ax, dx                  ; AX = left end, DX = right end
    search_left:
        cmp ax, [border_left]
        jle search_left_end
        test al, 7
        jnz search_left_pixel
        mov bx, ax              ; a whole word without border?
        times 3 shr bx, 1
        cmp BYTE [bx + border_bits - 1], 0
        jne search_left_pixel
        sub ax, 8
        jmp search_left
    search_left_pixel:
        dec ax
        push dx
        mov dx, ax
        call test_border
        pop dx
        jz search_left
        inc ax
search_left_end:
    cmp ax, [border_left]       ; a whole word may have gone too far
    jge search_right
    mov ax, [border_left]
    search_right:
        cmp dx, [border_right]
        jge search_right_end
        inc dx
        test dl, 7
        jnz search_right_pixel
        mov bx, dx
        times 3 shr bx, 1
        cmp BYTE [bx + border_bits], 0
        jne search_right_pixel
        add dx, 7
        jmp search_right
    search_right_pixel:
        call test_border
        jz search_right
        dec dx
search_right_end:
    cmp dx, [border_right]
    jle search_ends
    mov dx, [border_right]
search_ends:
    ; does it go on where the row was not read?
    cmp ax, [border_left]
    jne search_left_ok
    cmp ax, [clipLeft]
    jne search_read_all
search_left_ok:
    cmp dx, [border_right]
    jne search_add
    cmp dx, [clipRight]
    je search_add
search_read_all:
    push dx
    mov ax, [clipLeft]
    mov cx, [clipRight]
    call read_border
    pop dx
    jmp search_found

search_add:
    mov si, [flood_free]
    cmp si, NO_SPAN
    je search_add_end
    mov bx, [es:si + SPAN_LINK]
    mov [flood_free], bx
    jmp search_store
search_add_end:
    mov si, [flood_end]
    mov bx, [flood_top]
    sub bx, si                  ; signed: a small buffer may have no room
    cmp bx, SPAN_SIZE
    jl search_full
    add WORD [flood_end], SPAN_SIZE
search_store:
    mov bx, [search_y]
    mov [es:si + SPAN_Y], bx
    mov [es:si + SPAN_LEFT], ax
    mov [es:si + SPAN_RIGHT], dx
    mov WORD [es:si + SPAN_COUNT], NOT_SEARCHED
    mov bx, [flood_todo]
    mov [es:si + SPAN_LINK], bx
    mov [flood_todo], si
    inc WORD [search_count]
    add dx, 2
    jmp search_next
search_full:
    stc
    ret

; ZF set if the pixel DX is not border. Changes BX, CL.
test_border:
    mov bx, dx
    and bx, 7
    mov cl, [bx + bit_table]
    mov bx, dx
    times 3 shr bx, 1
    test [bx + border_bits], cl
    ret

; Read the border bits of the row search_y, from the pixel AX to CX, or a bit
; more. Changes all registers but ES and BP.
read_border:
    mov bx, [search_y]
    mov [border_y], bx
    cmp ax, [clipLeft]
    jge read_border_left
    mov ax, [clipLeft]
read_border_left:
    cmp cx, [clipRight]
    jle read_border_right
    mov cx, [clipRight]
read_border_right:
    and ax, ~7                  ; whole words
    or cx, 7
    mov [border_left], ax
    mov [border_right], cx
    sub cx, ax
    times 3 shr cx, 1
    inc cx
    push es
    push ax
    push cx
    call word_address
    call read_row
    pop cx
    pop di
    pop es
    times 3 shr di, 1
    add di, border_bits
    mov si, row_planes
    read_border_word:
        mov al, [si]
        mov ah, [si + ROW_WORDS]
        xor ax, [border_color]
        mov dl, [si + 2 * ROW_WORDS]
        mov dh, [si + 3 * ROW_WORDS]
        xor dx, [border_color + 2]
        and ax, dx
        and al, ah
        mov [di], al
        inc si
        inc di
        loop read_border_word
    mov ax, [clipLeft]
    cmp ax, [border_left]
    jle read_border_left_ok
    mov [border_left], ax
read_border_left_ok:
    mov ax, [clipRight]
    cmp ax, [border_right]
    jge read_border_right_ok
    mov [border_right], ax
read_border_right_ok:
    ret
