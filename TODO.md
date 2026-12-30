# To do

Times are from 86Box; the real machine gives the same within a few percent.

## 1 Build and test
- [x] `build.sh`, `mkbgi.py` (same bytes as BH.EXE)
- [x] `test/run.py`: scenes compared with VGA, times

## 2 Core
- [x] Wait for the end of a drawing with CURD, not with the status. The DRAW
      bit drops between the rows of a fill (NEC manual 4-23), so planes were
      switched too early and large bars got wrong colours.
- [x] `putpix` skipped its first wait
- [x] One plane loop (`planes.asm`) for lines, bars and pixels, with the plane
      passes below
- [x] Dead code removed

### Plane passes
The GDC reads and writes both planes of a group (0+1, 2+3) as one word. So
planes of one group that get the same bit need one pass, not two:

| Colours | Passes |
|---|---|
| 0, 3, 12, 15 | 2 |
| 1, 2, 4, 7, 8, 11, 13, 14 | 3 |
| 5, 6, 9, 10 | 4 |

- Select 23h or 2Bh for both planes of a group. In 86Box the picture is the
  same as with four passes, pixel for pixel, and on the real machine as well.
- All four planes at once (bit 2 of 3DEh) damages neighbour pixels, as only one
  group is read. It is right only where whole words are written: `clear` and
  the inside of solid bars.
- XOR needs no pass for planes whose colour bit is 0.

## 3 Defects
- [x] `putpix` does not load the pattern RAM: nothing appears before the first line
- [x] `clear` does not select the planes
- [x] Bars: left column and bottom row missing, narrow bars 8 pixels wide
- [x] Fill patterns mirrored (bit 0 is the leftmost pixel) and not aligned to the screen
- [x] Resolution of the mode must be in the status table at INSTALL, not at INIT
- [x] Aspect ratio 10000 for 640x480, 7750 for 640x350
- [x] `Bar3D`: stray line (it came from the wait)
- [x] `post`: `mov ah,0`, not `xor ah,0`
- [x] Unsupported functions write a word to `$stat` and destroy the device type
- [x] `bitmap_putpix` does not save SI, DI, ES
- [x] Lines take the same pixels as Borland's when they run between two pixels
- [x] Patterns of upward lines start at the upper end, as Borland's do

## 4 Modes
- [x] Error `grNotDetected` if mode 8 is missing (VE89.SYS not loaded): the
      BIOS then sets mode 0 instead. `InitGraph` returns 254, as Turbo Pascal's
      kernel does not extend the sign of the driver's -2.
- [x] 640x400, 16 colours, 2 pages (mode 2). The aspect ratio 8333 makes `Circle`
      round on a 4:3 picture, so it asks for an ellipse, see step 6
- [x] 640x350: drawing only in the blanking and refresh on, as in mode 8. The
      vertical back porch was 30 lines, not 60 as meant (73 Hz, now 69 Hz)
- [x] Pages that the mode does not have are ignored (the page table had 8
      entries, but 16 pages were allowed)

## 5 Missing functions
- [x] Text with the default font: `tstyle`, `text`, `textsize`, `setclip`. The font is
      the BIOS's, characters above 127 come from interrupt vector 1Fh
- [x] `getpix`
- [x] Flood fill. 13 pixels of scene 9 differ from VGA: Borland's driver leaves
      out some spans of one pixel, ours fills them.
- [x] XOR (`setwritemode`). It is for lines only, as in Borland's driver
- [x] Palette: `palette`, `allpalette`. The 16 default colours are the BIOS's,
      others are computed from the EGA colour
- [x] Palette changes only in the vertical blanking, with all colours computed
      before: else the screen shows the colour that is being loaded. `CloseGraph`
      brings the BIOS's colours back (`test/restore.py`), as a mode change does
      not. Both right on the real EC 1834 (2026-12-30).
- [x] Background colour: `SetBkColor(c)` calls `palette` with AX = FFFFh, BX = c
      and must change what colour 0 looks like. Pixels stay 0, also in the gaps
      of fill patterns (measured with Borland's VGA driver).
- [x] `savebitmap`, `restorebitmap`, in the format of Borland's VGA driver. WDAT
      counts only bit 0 of its data in graphics mode, so the picture is sent as
      MASK, word by word downwards, as in the techDemo's TILES.PAS

## 6 Speed
| | 2020 | Step 2 | Step 6 |
|---|---|---|---|
| full bar, white | more than 6.2 s | 4.1 s | 0.21 s |
| clear | more than 1.2 s | 0.25 s | 0.25 s |
| 64x64 bar, colour 15 / 5 | 107 / 107 ms | 53-64 / 109 ms | 5 / 19 ms |
| 64x64 hatched bar, colour 15 / 5 | | | 11 / 24 ms, before 56 / 112 ms |
| full hatched bar, white | | | 0.21 s, before 4.1 s |
| circle, radius 100 | 1.2 s | 0.76 s | 16 ms |
| ellipse, 100 x 60 | | | 25 ms, by the kernel 676 ms |
| 640 pixel line, colour 15 / 5 | 19 / 19 ms | 10 / 19-20 ms | 1.1 / 3.2 ms |
| pixel, colour 15 | 1.7 ms | 1.2 ms | 1.3 ms |

New in step 5: character 1.2 ms (white), 64x64 `GetImage` 128 ms, `PutImage`
91-107 ms, flood fill of 100x100 pixels 0.7 s (0.37 s with the faster bars).

The times of 2020 and those first noted for step 2 (2.0 s, 0.16 s) ended when
the driver returned, while the GDC was still drawing its last pass.

- [x] Fewer plane passes, see above
- [x] Circles and arcs by the GDC (`arc.asm`), only when `arc` gets equal radii,
      or as an ellipse, see below, and a line width of 1. All others go to
      EMULATE. Pixels differ from Borland's circle by one at most; very
      short arcs may be a pixel longer.
      `GetArcCoords` is answered by the kernel from its own record. The driver
      writes the ends into it and finds it by the code behind the call of `arc`.
      That code is the same in TP 7, BP 7 and Turbo C (3). A kernel with other
      code gets the slow circle.
- [x] Ellipses by the GDC (`ellipse.asm`), as 8 to 16 arcs of circles, each with
      its own radius and centre. `plan_ellipse` computes them; if a value does not
      fit into the GDC's 14 bits, the ellipse goes to EMULATE. That is where the
      square of the longer radius, divided by the shorter one, is above about
      4096 (300 x 20: 1.7 s). Radii below 4 go there too, and all that applies
      to circles. No pixel is more than 0.81 pixels away from the true ellipse.
      Compared with Borland's, some pixels are off by one, so a few pixels of a
      `FillEllipse` stick out of its outline.
      Right on the real EC 1834 as well (section 7).
- [x] Circles and ellipses that are partly outside the viewport: the GDC cuts them
      off itself. `clip_arc` sets DM and DC of each arc to the part that is
      inside, for which it takes the same steps as the GDC. An arc may start
      outside the screen: the GDC skips pixels there without writing. The page
      `SetAspectRatio` of Borland's BGIDEMO took 32.6 s, now 2.8 s (65.4 s
      without ellipses by the GDC). To EMULATE go ellipses with a radius above
      511, circles above 4095 and centres more than 8192 pixels away.
      Right on the real EC 1834 as well (section 7).
- [ ] The outline of pie slices stays slow: the kernel does not call `arc` for it.
      It does for `FillEllipse`, where filling is now the slow part (100 x 60:
      0.92 s)
- [x] Solid bars and long horizontal lines: WDAT for the whole words, masks for
      the edges
- [x] `clear`: WDAT, all planes in one pass
- [x] Pattern bars by whole words (`rectangle.asm`). In graphics mode the GDC draws an
      area pixel by pixel, in mixed mode it writes the whole pattern register at
      once. So `SYNC` with one byte switches to mixed mode for the bar. Whole words
      go to all planes in one pass, the edges are areas one word wide with a mask.
      Below 128 pixels a bar is drawn pixel by pixel, that is as fast.
      The way was tried on the real EC 1834 in all three modes (`work/bgi-pattern` in
      ~/Programmieren/x86_box): right, and the picture stays steady. 86Box shows
      parts of the picture repeated while such a bar is drawn (ticket 26).
      `WDAT` for each row with the pattern as the mask does not work: the real GDC
      turns the mask (ticket 27).
- [ ] Later perhaps: do not send again what the GDC still has (pattern, mask,
      mode). Short lines and pixels would gain most
- [x] FIFO: after "empty", send up to 16 bytes without asking after each
- [x] Bitmaps by DMA in the blanking: measured, not worth it. `PutImage` waits
      for the GDC for about 35% of its time. Most of the rest is shifting and
      mirroring the picture, which DMA needs as well, and the edges of the
      picture need masks. It would save a third at best.
- [x] Flood fill goes row by row, and a row that is needed in many places is read
      once: 60 columns of 90 rows take 7.7 s instead of about 40 s. A simple
      area is limited by reading, 3.7 ms per row.

## 7 Real EC 1834
Done on 2026-12-27 with `test/real.py`: 25 scenes, the screen read back and
compared by checksums. All are the same as VGA or 86Box, but for 20 single
pixels of partial arcs in scene 19.

Found and repaired; 86Box shows none of these:
- [x] `RDAT` turns the mask by a pixel for each word and goes on to the next word
      only when the mask leaves the word. It needs a full mask, otherwise each
      word comes 16 times (`GetImage`, flood fill).
- [x] 3DEh = 2Dh or 2Eh, one plane of both groups, writes nothing: solid bars in
      the colours 5 and 10 were black. 24h and 2Ch write all four planes.
      Also when reading: a read with 24h copied planes 0 and 1 to 2 and 3.
- [x] `FIGS` without parameters does not mean one pixel: after a pattern bar each
      `PutPixel` drew 8. Direction and count are now sent.

The differences are tickets 19 to 27 in the itrack store of ~/Programmieren/x86_box.

Other differences to 86Box, without harm here:
- `RDAT` gives DC words, in 86Box DC + 1.
- Circles of the real GDC are those of Borland, pixel for pixel. 86Box is a pixel
  off in places.

Checked: fill patterns, text, `PutImage`, `GetPixel`, circles, solid bars, both
planes of a group in one pass, times. 640x350 and 640x400 appear on a flat
screen, the circle is round there.

- [x] No snow while drawing
- [x] `InitGraph` made the monitor go blank twice, as mode 8 was set to look for
      VE89.SYS. It is now found by the name "Eube" before the table of interrupt
      1Dh, without a change of mode.
      Checked in 86Box with `test/MODES.PAS`, which counts the changes.
- [ ] `test/MODES.PAS` on the real machine: 1 change of mode, also with a mode table
      loaded by VMODE?
- [x] Ellipses, clipping and pattern bars (2026-12-30): scenes 2, 4, 9, 12, 13, 21 to
      23 and 27 to 30 look right. The checksums of 23, 27 and 29 are those of 86Box.
      So are those of the others, but for the top rows, where messages were
      written over the picture. Times agree. Pattern bars are steady in the modes
      0, 1 and 2; the full screen takes 0.21, 0.11 and 0.11 s, before 4.1, 2.2 and
      2.4 s.
      Without messages on the picture: `SCENE R n <KEYS.TXT >NUL`, four spaces in
      KEYS.TXT. The R has to be a capital letter, with r the program waits forever.
- [ ] Scene 24, `InitGraph` without VE89.SYS: needs a start with another CONFIG.SYS

There is no original monitor any more, so the modes stay checked on a flat screen
only.
