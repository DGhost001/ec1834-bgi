# To do

Times are from 86Box with the timing fitted to the real machine.

## 1 Build and test
- [x] `build.sh`, `mkbgi.py` (same bytes as BH.EXE)
- [x] `test/run.py`: scenes compared with VGA, times

## 2 Core
- [ ] Wait for the end of a drawing with CURD, not with the status. The DRAW
      bit drops between the rows of a fill (NEC manual 4-23), so planes were
      switched too early and large bars got wrong colours. (Tried, works.)
- [ ] `putpix` skips its first wait: start at `putpixel_nec_seq`. (Tried, works.)
- [ ] One plane loop for lines, bars and pixels in place of four copies each,
      with the plane passes below
- [ ] Remove dead code: `rect_p` and its tables, `waitFor...`,
      `write_color_select_...`, `cmd_cal`, `cmd_ret`, `cmd_sub`, `debug`

### Plane passes
The GDC reads and writes both planes of a group (0+1, 2+3) as one word. So
planes of one group that get the same bit need one pass, not two:

| Colours | Passes |
|---|---|
| 0, 3, 12, 15 | 2 |
| 1, 2, 4, 7, 8, 11, 13, 14 | 3 |
| 5, 6, 9, 10 | 4 |

- Select 23h or 2Bh for both planes of a group. In 86Box the picture is the
  same as with four passes, pixel for pixel. Check on the real machine.
- All four planes at once (bit 2 of 3DEh) damages neighbour pixels, as only one
  group is read. It is right only where whole words are written: `clear` and
  the inside of solid bars. Colours 0, 5, 10, 15 then need 1 or 2 passes.
- XOR needs no pass for planes whose colour bit is 0.

## 3 Defects
- [ ] `putpix` does not load the pattern RAM: nothing appears before the first line
- [ ] `clear` does not select the planes
- [ ] Bars: left column and bottom row missing, narrow bars 8 pixels wide
- [ ] Fill patterns mirrored (bit 0 is the leftmost pixel) and not aligned to the screen
- [ ] Resolution of the mode must be in the status table at INSTALL, not at INIT
- [ ] Aspect ratio 10000 for 640x480
- [ ] `Bar3D`: stray line, cause unknown
- [ ] `post`: `mov ah,0`, not `xor ah,0`
- [ ] Unsupported functions write a word to `$stat` and destroy the device type
- [ ] `bitmap_putpix` does not save SI, DI, ES

## 4 Modes
- [ ] Error `grNotDetected` if mode 8 is missing (VE89.SYS not loaded)
- [ ] 640x400, 16 colours, 2 pages (32000 of 65536 words a page). The aspect
      ratio makes `Circle` look round, so it asks for an ellipse and is slow there
- [ ] 640x350: check drawing in the visible picture (snow) and the refresh bit;
      SYNC has both different from mode 8

## 5 Missing functions
- [ ] Text with the default font: `tstyle`, `text`, `textsize`
- [ ] `getpix`, needed by the flood fill
- [ ] Flood fill
- [ ] XOR (`setwritemode`)
- [ ] Palette: `palette`, `allpalette`
- [ ] `savebitmap`, `restorebitmap`

## 6 Speed
Now: full bar 6.2 s, clear 1.2 s, 64x64 bar 107 ms, circle with radius 100
1.2 s, 640 pixel line 19 ms, pixel 1.7 ms.

- [ ] Fewer plane passes, see above
- [ ] Circles by the GDC, only when `arc` gets equal radii (FIGS with
      DM and DC for the ends). Real ellipses go to EMULATE. The parameters were checked in
      `gdc_arc_sim.py`. Pixels may differ from Borland's circle by one.
- [ ] Later perhaps: faster ellipses, for `Circle` at 640x400
- [ ] The circle outline of pie slices and filled ellipses likewise, if the
      kernel's emulation calls `arc`
- [ ] Solid bars: WDAT for the whole words, masks for the edges
- [ ] `clear`: WDAT, all planes in one pass
- [ ] Do not send again what the GDC still has (pattern, mask, mode)
- [ ] FIFO: after "empty", send up to 16 bytes without asking after each
- [ ] Bitmaps by DMA in the blanking; compare with the CPU path

## 7 Real EC 1834
- [ ] Pictures, both planes of a group in one pass, snow, times
