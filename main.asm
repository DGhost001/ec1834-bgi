; This is the main Module for the BGI driver
; nasm main.asm -o ec1834.bin
[map symbols build/ec1834.map]
BITS 16
CPU 8086
grOk		       equ   0;	Normal Operation, No errors
grNoInitGraph      equ  -1
grNotDetected      equ  -2
grFileNotFound     equ  -3
grInvalidDriver    equ  -4
grNoLoadMem	       equ  -5
grNoScanMem	       equ  -6
grNoFloodMem       equ  -7
grFontNotFound     equ  -8
grNoFontMem	       equ  -9
grInvalidMode      equ -10
grError	           equ -11	;Generic Driver Error
grIOerror	       equ -12
grInvalidFont      equ -13
grInvalidFontNum   equ -14
grInvalidDeviceNum equ -15

global	ec1834Col		    ; the required ddo header block
ec1834Col:				    ; the vector table must be at
	push	ds			    ; (push ds, push cs are signature)
	push	cs			    ; make ds=cs
	pop	    ds
	cld					    ; just in case
	push	bp				; 6 bytes
;	int3  			        ; 'ddovec' if vector not speced
	call	[DDOVEC+si]		; call the local function
	pop	    bp
	pop	    ds				; restore
	retf				    ; far
;	db  'C'
	db	'CB'				; just for fun
	dw	0
EMULATE:
    ret					    ; emulate function (nop until
	dw	0,0				    ; patched by loader)
	ret
RESERVED:
NONE:				    ; unused functions
    ret

DDOVEC:
        	dw	install	; install device.
				; required to return es:<bx> to status table.
    		dw	init	; (bh)=texture (bl)= background color to use.
				; ready device for output.
				; es:[di] --> rotate,xclip1,yclip1,xclip2,yclip2
    		dw	clear	; clear graphics device and ready it for
				; output.
   		    dw	post	; make picture visible. used for making
				; printer bitmaps visible, for unloading
				; the plotter pen, or for restoring screen.
    		dw	move	; used by text, arc, symbol, draw, fill etc.
				; set c.p. (ax,bx) = (x,y)
    		dw	line	; draw to (ax,bx) = (x,y)
  		    dw	vect	; (ax,bx,cx,dx) = x0,y0,x1,y1
$poly		dw	EMULATE	; draw polygon.
				; ax=0 start new polygon definition
				; ax=1 close and trace poly
				; ax=2 close,  fill poly and trace
				; ax=3 close and fill poly
				; ax=4 draw points and don't capture
				; ax=5 turn off polygon capture
				; ax=6 draw polygon at es:[bx] and (cx) points
				; ax=7 fill & trace polygon at es:[bx] with (cx) points
				; ax=8 fill polygon at es:[bx] with (cx) points
$dbar		dw	EMULATE	; bar fill (cpx,cpy,ax,bx)=x0,y0,x1,y1
				; (bx,cx)=dx,dy for 3d (with outline)
 		    dw	patbar	; pattern bar (no outline)
		dw	arc	; draw arc
$piesl		dw	EMULATE	; (ax,bx)= start ang, end ang
				; (cx,dx)= x radius, y radius
				; center is a cp. (with outline)
$fellipse	dw	EMULATE	; (ab,bx) = x radius, yradius
				; (no outline)
    	dw	palette	; load a palette entry
				; (ax)=entry # (bx)=value
				; if (ax)=-1 set background
    	dw	allpalette	; load the full palette
				; es:[bx] --> palette array
    		dw	color	; set active draw color & pattern fill color
				; (al)= draw (trace) color (ah)=fill color
		    dw	fstyle	; (al)=fill pattern #
				; (al)=0 no fill, 1 solid ...
				; (ah)=background color (normally 0)
				; (used only if pattern in al > 80h)
				; if (al)=ff es:<bx>--> pattern definition
		    dw	lstyle	; (al)=0(solid) 1(dotted) 2(centerline) 3(dash)
				; 4(use pattern) (bx)=bit pattern
				; (cx)=line width (normally one)
    		dw	tstyle	; (al)=font (ah)=style
				; (bx)=x charsize (cx)=y charsize
				; if (al)=ff es:<bx>--> font definition table
				; changes all params to those available.
    		dw	text	; draw text. es:<bx> --> <string>, (0)
    	dw	textsize	; text length.
$textinfo	dw	NONE	; extended text settings.
    		dw	flood	; floodfill (ax,bx) = x,y seed coordinate.
    		dw	getpix	; read pixel @(ax,bx) to (dl)
    		dw	putpix	; put (dl) to pixel @(ax,bx)
	        dw	bitmaputil	; returns (es:[bx]) = bitmap utilities.
				;	dw gotographic
				;	dw exitgraphic
				;	dw putpix
				;	dw getpix
				;	dw pixelsperbyte
				;	dw setwritemode
    	dw	savebitmap	; es:[bx]--> buffer to save bitmap to.
				; contain bitmap size (pixels) in 1st 2 words
				; cx = start x	dx = start line # y
    	dw	restorebitmap	; es:[bx]--> bitmap buffer to restore.
				; contains bitmap size (pixels) in 1st 2 words
				; cx=start x dx= start y to put
				; (al) = bitblt op (copy, xor, comp, etc.)
    	dw	setclip	; extended function to set clip window
				; (ax,bx)-(cx,dx) = clip rectangle
	        dw	query_color	; extended function for color information
$escape		dw	NONE	; escape function for direct i/o
$symbol		dw	NONE	; draw symbol (al) = symbol #
				; if (al)=ff es:<bx>--> symbol definition
$reserve	dw	RESERVED	; 32 reserved entry points
$user		dw	NONE	; User available entry points

statusTable:
$stat	db	0		; 0 = no errors
$devtyp db	0		; device type 0=screen 1=printer 2=plotter
$xres	dw	639		; full resolution
$yres	dw	479
$xefres dw	639		; effective resolution
$yefres dw	479
$xinch	dw	9000		; device size in inches*1000
$yinch	dw	7000
$aspec	dw	21200		; aspect ratio
$chsiz	dw	808h		; standard char size x,y (points)
$coltbl dw	9090h		; color tables

modeToUse db 0
curColor  db 15
curFillColor db 15
curFillStyle db 1
curX      dw 0
curY      dw 0
lineStyle dw 0xffff
lineWidth dw 1
writeMode db 0              ; 1 = lines are drawn by XOR
pageOffset dw 0             ; active page, in words of the video RAM
detected  db 0              ; 1 = the BIOS has mode 8

%include "install.asm"
%include "sendCommands.asm"
%include "planes.asm"
%include "init.asm"
%include "basicDrawing.asm"
%include "readRow.asm"
%include "line.asm"
%include "solid.asm"
%include "arc.asm"
%include "ellipse.asm"
%include "rectangle.asm"
%include "setVideoPage.asm"
%include "palette.asm"
%include "text.asm"
%include "bitmap.asm"
%include "flood.asm"


default_line_styles:
  dw 0b1111111111111111
  dw 0b1100110011001100
  dw 0b1111110001111000
  dw 0b1111100011111000

default_color_table:
  db 16
default_colors:
  db 0x00, 0x01, 0x02, 0x03, 0x04, 0x05, 0x14, 0x07, 0x38, 0x39, 0x3A, 0x3B, 0x3C, 0x3D, 0x3E, 0x3F

USER_FILL equ 12

default_fill_styles:
                    db  000h, 000h, 000h, 000h, 000h, 000h, 000h, 000h ;0
                    db  0FFh, 0FFh, 0FFh, 0FFh, 0FFh, 0FFh, 0FFh, 0FFh ;1
                    db  0FFh, 0FFh, 000h, 000h, 0FFh, 0FFh, 000h, 000h ;2
                    db  001h, 002h, 004h, 008h, 010h, 020h, 040h, 080h ;3
                    db  0E0h, 0C1h, 083h, 007h, 00Eh, 01Ch, 038h, 070h ;4
                    db  0F0h, 078h, 03Ch, 01Eh, 00Fh, 087h, 0C3h, 0E1h ;5
                    db  0A5h, 0D2h, 069h, 0B4h, 05Ah, 02Dh, 096h, 04Bh ;6
                    db  0FFh, 088h, 088h, 088h, 0FFh, 088h, 088h, 088h ;7
                    db  081h, 042h, 024h, 018h, 018h, 024h, 042h, 081h ;8
                    db  0CCh, 033h, 0CCh, 033h, 0CCh, 033h, 0CCh, 033h ;9
                    db  080h, 000h, 008h, 000h, 080h, 000h, 008h, 000h ;10
                    db  088h, 000h, 022h, 000h, 088h, 000h, 022h, 000h ;11
user_fill_style:    db  000h, 000h, 000h, 000h, 000h, 000h, 000h, 000h ;12

bitmap_util_table:
    dw bitmap_gotographic
	dw bitmap_exitgraphic
	dw bitmap_putpix
	dw bitmap_getpix
	dw bitmap_bits_per_pixel
	dw setActiveVideoPage
	dw setVisibleVideoPage
	dw bitmap_setwritemode

color:
    and ax, 0x0f0f
    mov [curColor], al
    mov [curFillColor], ah
   	mov BYTE [$stat], grOk
    ret

lstyle:
    cmp al,4
    jae lstyle_customStyle
    xor bx,bx
    mov bl,al
    shl bl,1
    add bx,default_line_styles
    mov bx,[bx]
    lstyle_customStyle:
    mov [lineStyle],bx
    mov [lineWidth],cx
    mov BYTE [$stat], grOk
    ret

fstyle:
    mov BYTE [$stat], grOk
    cmp al, 0xff
    je fstyle_user
    cmp al, USER_FILL
    jae fstyle_error
    mov [curFillStyle], al
    ret
fstyle_error:
    mov BYTE [$stat], grError
    ret
fstyle_user:
    mov BYTE [curFillStyle], USER_FILL
    mov di, user_fill_style
    mov cx, 8
    fstyle_copy:
        mov al, [es:bx]
        mov [di], al
        inc bx
        inc di
        loop fstyle_copy
    ret

query_color:
    mov BYTE [$stat], grOk
    or al,al
    jnz query_color_next
    mov bx,16
    mov cx,15
    ret
    query_color_next:
    test al,1
    jz NONE
    push ds
    pop es
    mov bx, default_color_table
    ret

bitmaputil:
    push ds
    pop es
    mov bx, bitmap_util_table
    ret

bitmap_gotographic:
    retf

bitmap_exitgraphic:
    retf

; Call %1 for the kernel's ellipses. The registers are kept, DL is the result
; with 2 parameters.
%macro far_pixel 1-2
    push ax
    push bx
    push cx
    push dx
    push si
    push di
    push bp
    push ds
    push es
    push cs
    pop ds
    cld
    call %1
    pop es
    pop ds
    pop bp
    pop di
    pop si
%if %0 = 2
    pop ax
    mov dh, ah
%else
    pop dx
%endif
    pop cx
    pop bx
    pop ax
    retf
%endmacro

bitmap_putpix:
    far_pixel putpix

bitmap_getpix:
    far_pixel getpix, result

bitmap_bits_per_pixel:
    mov ax,4
    retf

bitmap_setwritemode: ; (ax) = 1: lines are drawn by XOR
    and al, 1
    mov [cs:writeMode], al
    retf
