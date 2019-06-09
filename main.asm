; This is the main Module for the BGI driver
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
						    ; 'ddovec' if vector not speced
	push	ds			    ; (push ds, push cs are signature)
	push	cs			    ; make ds=cs
	pop	    ds
	cld					    ; just in case
	push	bp				; 6 bytes
	mov     WORD [$stat], grOk ;All ok for now
	call	[DDOVEC+si]		; call the local function
	pop	    bp
	pop	    ds				; restore
	retf				    ; far
	db	'CB'				; just for fun
	dw	0
EMULATE:
    ret					    ; emulate function (nop until
	dw	0,0				    ; patched by loader)
RESERVED:
NONE:	ret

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
$patbar		dw	EMULATE	; pattern bar (no outline)
$darc		dw	EMULATE	; draw arc
$piesl		dw	EMULATE	; (ax,bx)= start ang, end ang
				; (cx,dx)= x radius, y radius
				; center is a cp. (with outline)
$fellipse	dw	EMULATE	; (ab,bx) = x radius, yradius
				; (no outline)
$palette	dw	EMULATE	; load a palette entry
				; (ax)=entry # (bx)=value
				; if (ax)=-1 set background
$allpalette	dw	EMULATE	; load the full palette
				; es:[bx] --> palette array
$color		dw	EMULATE	; set active draw color & pattern fill color
				; (al)= draw (trace) color (ah)=fill color
$fstyle		dw	EMULATE	; (al)=fill pattern #
				; (al)=0 no fill, 1 solid ...
				; (ah)=background color (normally 0)
				; (used only if pattern in al > 80h)
				; if (al)=ff es:<bx>--> pattern definition
$lstyle		dw	EMULATE	; (al)=0(solid) 1(dotted) 2(centerline) 3(dash)
				; 4(use pattern) (bx)=bit pattern
				; (cx)=line width (normally one)
$tstyle		dw	EMULATE	; (al)=font (ah)=style
				; (bx)=x charsize (cx)=y charsize
				; if (al)=ff es:<bx>--> font definition table
				; changes all params to those available.
$text		dw	EMULATE	; draw text. es:<bx> --> <string>, (0)
$textsize	dw	EMULATE	; text length.
$textinfo	dw	EMULATE	; extended text settings.
$flood		dw	EMULATE	; floodfill (ax,bx) = x,y seed coordinate.
$getpix		dw	EMULATE	; read pixel @(ax,bx) to (dl)
    		dw	putpix	; put (dl) to pixel @(ax,bx)
$bitmaputil	dw	EMULATE	; returns (es:[bx]) = bitmap utilities.
				;	dw gotographic
				;	dw exitgraphic
				;	dw putpix
				;	dw getpix
				;	dw pixelsperbyte
				;	dw setwritemode
$savebitmap	dw	EMULATE	; es:[bx]--> buffer to save bitmap to.
				; contain bitmap size (pixels) in 1st 2 words
				; cx = start x	dx = start line # y
$restorebitmap	dw	EMULATE	; es:[bx]--> bitmap buffer to restore.
				; contains bitmap size (pixels) in 1st 2 words
				; cx=start x dx= start y to put
				; (al) = bitblt op (copy, xor, comp, etc.)
$setclip	dw	EMULATE	; extended function to set clip window
				; (ax,bx)-(cx,dx) = clip rectangle
$query_color	dw	EMULATE	; extended function for color information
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
curX      dw 0
curY      dw 0


%include "install.asm"
%include "sendCommands.asm"
%include "init.asm"
%include "basicDrawing.asm"
%include "line.asm"