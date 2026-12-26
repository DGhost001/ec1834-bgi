; Flood fill
;
; The area is taken apart into spans, that is pieces of a row between pixels
; of the border colour or the edges of the viewport. Searching a span means to
; find its neighbours in the rows above and below. A span is known until all
; its neighbours are searched, too. Nobody asks for it again then, so it is
; drawn and forgotten. That way it does not matter what the fill looks like,
; and the list stays short.
;
; The span that was found first is searched first. So an area with many narrow
; parts is done row by row, and a row is read once for all parts. A span that
; is done hands its rows over to a neighbour of the same width: in the end they
; are drawn as one bar.
;
; The list is in the kernel's buffer (SetGraphBufSize, 4096 bytes if not set).
; Turbo Pascal's kernel puts the stack at the end of this buffer before it
; calls the driver, so the list has to end below it.

SPAN_Y      equ 0               ; FREE_SPAN = not in use
SPAN_LEFT   equ 2
SPAN_RIGHT  equ 4
SPAN_FAR    equ 6               ; its rows go from SPAN_Y to this one, up or
                                ; down. SEARCHED is added when it is searched
SPAN_LINK   equ 8               ; next one of the free or not searched spans,
SPAN_COUNT  equ 8               ; or searched: neighbours still to be searched
SPAN_NEXT   equ 10              ; next one of its bucket
SPAN_SIZE   equ 12
FREE_SPAN    equ 0x8000
SEARCHED     equ 0x8000
NO_SPAN      equ 0xffff
FLOOD_STACK  equ 384            ; for our calls and for interrupts

floodBuf    dd 0                ; from the table that INIT gets
floodSize   dw 0

flood_first     dw 0            ; first span
flood_end       dw 0            ; behind the last span
flood_top       dw 0            ; end of the memory
flood_free      dw 0            ; lists by SPAN_LINK
flood_todo      dw 0            ; not searched yet, in the order of finding
flood_last      dw 0            ; the last one of these

; To find a span by its place there are lists by SPAN_NEXT, from left to right.
; Each is for the rows with the same lowest bits.
BUCKETS equ 64
buckets:        times BUCKETS dw 0
hints:          times BUCKETS dw 0      ; the latest one found in each: the next
                                        ; is mostly right behind it
HINT equ hints - buckets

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
border_uses     db 0            ; how often the row was needed, up to 255
border_wide     db 0            ; 1 = read whole rows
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
    mov [border_y], ax
    mov BYTE [border_wide], 0
    push es
    push ds
    pop es
    mov di, buckets
    mov cx, 2 * BUCKETS
    rep stosw
    pop es
    call search_row             ; the span of the start
    jc flood_no_memory
    flood_next:
        mov si, [flood_todo]
        cmp si, NO_SPAN
        je flood_none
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
        or WORD [es:si + SPAN_FAR], SEARCHED
        or ax, ax
        jnz flood_next
        call finish_span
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
    mov BYTE [$stat], grNoFloodMem
    ret
flood_none:
    ret

; The span SI is done: hand it over to a neighbour or draw it, and forget it.
; Changes all registers but ES and BP.
finish_span:
    push si
    mov bx, [es:si + SPAN_Y]        ; take it out of its bucket
    and bx, BUCKETS - 1
    shl bx, 1
    add bx, buckets
    cmp si, [bx + HINT]
    jne finish_hint
    mov WORD [bx + HINT], NO_SPAN
finish_hint:
    mov di, [bx]
    mov ax, [es:si + SPAN_NEXT]
    cmp di, si
    jne finish_unlink
    mov [bx], ax
    jmp finish_unlinked
    finish_unlink:
        mov bx, di
        mov di, [es:bx + SPAN_NEXT]
        cmp di, si
        jne finish_unlink
    mov [es:bx + SPAN_NEXT], ax
finish_unlinked:
    and WORD [es:si + SPAN_FAR], ~SEARCHED
    mov ax, [es:si + SPAN_Y]
    cmp ax, [es:si + SPAN_FAR]
    jl finish_above
    inc ax                          ; its rows are above: try the one below
    call hand_over
    je finish_forget
    mov ax, [es:si + SPAN_Y]
    cmp ax, [es:si + SPAN_FAR]
    jne finish_draw
finish_above:
    dec ax
    call hand_over
    je finish_forget
finish_draw:
    push si
    call draw_span
    pop si
finish_forget:
    pop si
    mov ax, [flood_free]
    mov [es:si + SPAN_LINK], ax
    mov [flood_free], si
    mov WORD [es:si + SPAN_Y], FREE_SPAN
    ret

; Give the rows of the span SI to the one in the row AX, if that has the same
; width and only its own row yet. Returns Z = done. Keeps SI.
hand_over:
    mov dx, [es:si + SPAN_LEFT]
    push si
    call find_span
    mov di, si
    pop si
    jc hand_over_none
    cmp dx, [es:di + SPAN_LEFT]
    jne hand_over_end
    mov dx, [es:si + SPAN_RIGHT]
    cmp dx, [es:di + SPAN_RIGHT]
    jne hand_over_end
    mov dx, [es:di + SPAN_FAR]
    and dx, ~SEARCHED
    cmp ax, dx
    jne hand_over_end
    mov dx, [es:di + SPAN_FAR]
    and dx, SEARCHED
    or dx, [es:si + SPAN_FAR]
    mov [es:di + SPAN_FAR], dx
    cmp ax, ax
hand_over_end:
    ret
hand_over_none:
    or di, 1                        ; NZ
    ret

; Draw the rows of the span SI. Changes all registers but ES and BP.
draw_span:
    mov ax, [es:si + SPAN_LEFT]
    mov cx, [es:si + SPAN_RIGHT]
    mov bx, [es:si + SPAN_Y]
    mov dx, [es:si + SPAN_FAR]
    and dx, ~SEARCHED
    cmp bx, dx
    jle draw_span_sorted
    xchg bx, dx
draw_span_sorted:
    jmp patbar

; Find the known span with the pixel DX in the row AX. Returns it in SI, or
; carry set and DI = the one it would follow in the bucket BX, or NO_SPAN.
; Keeps AX, CX, DX.
find_span:
    mov bx, ax
    and bx, BUCKETS - 1
    shl bx, 1
    add bx, buckets
    mov di, NO_SPAN
    mov si, [bx + HINT]
    cmp si, di
    je find_first
    cmp ax, [es:si + SPAN_Y]        ; one of another row may be too far right
    jne find_first
    cmp dx, [es:si + SPAN_LEFT]
    jge find_test
find_first:
    mov si, [bx]
    find_next:
        cmp si, NO_SPAN
        je find_none
        cmp dx, [es:si + SPAN_LEFT]
        jl find_none
    find_test:
        cmp ax, [es:si + SPAN_Y]
        jne find_other
        cmp dx, [es:si + SPAN_RIGHT]
        jle find_found
    find_other:
        mov di, si
        mov si, [es:si + SPAN_NEXT]
        jmp find_next
find_found:
    mov [bx + HINT], si
    clc
    ret
find_none:
    mov [bx + HINT], di
    stc
    ret

; Look for the spans of the row search_y that have a pixel between search_from
; and search_to, and add those not known yet. Carry set if the memory is full.
search_row:
    mov dx, [search_from]       ; DX = pixel
search_next:
    cmp dx, [search_to]
    jg search_end
    mov ax, [search_y]
    call find_span
    jc search_unknown
    mov dx, [es:si + SPAN_RIGHT]
    add dx, 2                   ; behind it is a pixel of the border
    test WORD [es:si + SPAN_FAR], SEARCHED
    jz search_count_it
    dec WORD [es:si + SPAN_COUNT]
    jnz search_next
    push dx                     ; this was the last neighbour it waited for
    call finish_span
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
    jne search_new_row
    cmp dx, [border_left]
    jl search_read_wide
    cmp dx, [border_right]
    jg search_read_wide
    cmp BYTE [border_uses], 255
    je search_test
    inc BYTE [border_uses]
    jmp search_test
search_read_wide:               ; needed once more, at another place
    mov BYTE [border_wide], 1
    jmp search_read_row
search_new_row:
    cmp BYTE [border_uses], 3
    mov BYTE [border_uses], 1
    jae search_read             ; keep on as before
    mov BYTE [border_wide], 0
search_read:
    cmp BYTE [border_wide], 0
    jne search_read_row
    push dx                     ; with 2 words more on both sides
    mov ax, [search_from]
    sub ax, 16
    mov cx, [search_to]
    add cx, 16
    jmp search_read_part
search_read_row:
    push dx
    mov ax, [clipLeft]
    mov cx, [clipRight]
search_read_part:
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
search_store:                   ; the span SI, from AX to DX
    mov [es:si + SPAN_LEFT], ax
    mov [es:si + SPAN_RIGHT], dx
    push dx
    push si
    mov dx, ax
    mov ax, [search_y]
    call find_span              ; its place in the bucket
    pop si
    mov [es:si + SPAN_Y], ax
    mov [es:si + SPAN_FAR], ax
    mov ax, NO_SPAN
    mov [es:si + SPAN_LINK], ax
    cmp di, ax
    je search_store_first
    lea bx, [di + SPAN_NEXT]
    mov ax, [es:bx]
    mov [es:bx], si
    jmp search_stored
search_store_first:
    mov ax, [bx]
    mov [bx], si
search_stored:
    mov [es:si + SPAN_NEXT], ax
    mov ax, si                  ; the last one to be searched
    xchg ax, [flood_last]
    cmp WORD [flood_todo], NO_SPAN
    jne search_append
    mov [flood_todo], si
    jmp search_appended
search_append:
    mov bx, ax
    mov [es:bx + SPAN_LINK], si
search_appended:
    pop dx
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
