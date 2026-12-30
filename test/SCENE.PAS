program Scene;
{ SCENE E n: draws scene n with the EC1834 driver, then waits for the test.
  SCENE V n: draws it with Borland's VGA driver and writes Vn.RAW.
  SCENE R n: for the real machine with the console on COM1, see real.py. Says
  READY, waits for a space (3 minutes at most), then logs checksums of the
  screen. SCENE S n does the same with the flag of E. SCENE D n: as R, but
  writes the screen to Dn.RAW.
  Messages go to SCENE.LOG. See run.py for the list of scenes. }
{$N-}
uses Dos, Graph;

const
  { The BIOS keeps 40:F0 to 40:FF free for programs. The scene number + 128
    appears here when the picture is finished; 0 lets the program go on. }
  FlagOfs = $F0;

var
  isVga: Boolean;
  mode: Char;
  n, lines: Integer;
  font: array[0..1023] of Byte;

procedure Log(s: String);
var f: Text;
begin
  Assign(f, 'SCENE.LOG');
  {$I-} Append(f); {$I+}
  if IOResult <> 0 then Rewrite(f);
  WriteLn(f, n, ' ', s);
  Close(f);
  if mode in ['R', 'D'] then WriteLn(n, ' ', s);
end;

function S(v: LongInt): String;
var t: String;
begin
  Str(v, t);
  S := t;
end;

function Ticks: LongInt;
begin
  Ticks := MemL[$40:$6C];
end;

function Key: Char;
{ from DOS, so that it works with CTTY COM1; #0 = nothing there }
var r: Registers;
begin
  Key := #0;
  r.AH := $0B;
  MsDos(r);
  if r.AL = 0 then Exit;
  r.AH := 8;
  MsDos(r);
  Key := Chr(r.AL);
end;

procedure Finished;
var t: LongInt;
begin
  if mode in ['R', 'D'] then
  begin
    WriteLn('READY ', n);
    t := Ticks;
    repeat until (Key = ' ') or (Ticks - t > 3375) or (Ticks < t);
    Exit;
  end;
  Mem[$40:FlagOfs] := n + 128;
  repeat until Mem[$40:FlagOfs] = 0;
end;

procedure Init;
var gd, gm: Integer; f: File;
begin
  if isVga then
  begin
    { the font of the EC 1834, see patch_font in run.py }
    Assign(f, 'FONT.BIN');
    Reset(f, 1024);
    BlockRead(f, font, 1);
    Close(f);
    MemW[$40:FlagOfs] := Ofs(font);
    MemW[$40:FlagOfs + 2] := Seg(font);
    gd := VGA;
    gm := VGAHi;
    if n = 12 then gm := VGAMed;
    if n = 23 then gm := VGAMed;
  end
  else
  begin
    gd := InstallUserDriver('EC1834', nil);
    gm := Ord(n = 12);
    if n = 22 then gm := 2;
  end;
  InitGraph(gd, gm, '');
  gd := GraphResult;
  if gd <> 0 then
  begin
    { an error of the driver; the text mode must still be there }
    Log('InitGraph ' + S(gd) + ', BIOS mode ' + S(Mem[$40:$49]));
    Finished;
    Halt(1);
  end;
  lines := GetMaxY + 1;
  if n = 22 then lines := 400;
  Log('max ' + S(GetMaxX) + ',' + S(GetMaxY) + ',' + S(GetMaxColor));
end;

procedure ColorBars;
var i: Integer;
begin
  for i := 0 to 15 do
  begin
    SetFillStyle(SolidFill, i);
    Bar(i * 40, 0, i * 40 + 39, 100);
  end;
end;

procedure Lines1;
var i, x, y: Integer;
begin
  for i := 0 to 31 do
  begin
    SetColor(i mod 15 + 1);
    x := Round(200 * Cos(i * Pi / 16));
    y := Round(200 * Sin(i * Pi / 16));
    Line(320 + x div 8, 240 + y div 8, 320 + x, 240 + y);
  end;
end;

procedure Bars;
var i, j: Integer;
begin
  for i := 0 to 15 do
    for j := 0 to 11 do
    begin
      SetFillStyle(j, i);
      Bar(j * 50 + 3, i * 30, j * 50 + 48, i * 30 + 25);
    end;
end;

procedure Boxes;
var i: Integer;
begin
  for i := 1 to 15 do
  begin
    SetColor(i);
    Rectangle(i * 10, i * 8, 639 - i * 10, 479 - i * 8);
  end;
  SetFillStyle(SolidFill, 4);
  Bar3D(250, 200, 350, 300, 20, TopOn);
end;

procedure Curves;
begin
  SetColor(14);
  Ellipse(300, 100, 0, 360, 100, 40);
  Ellipse(500, 100, 30, 200, 70, 50);
  SetFillStyle(XHatchFill, 3);
  PieSlice(100, 320, 20, 300, 80);
  FillEllipse(320, 320, 90, 50);
  Sector(520, 320, 45, 270, 80, 60);
end;

procedure TextOut;
var i, j: Integer; t: String;
begin
  SetColor(15);
  OutTextXY(10, 10, 'Hello EC1834 default font 0123');
  SetTextStyle(DefaultFont, HorizDir, 3);
  OutTextXY(10, 40, 'Size 3');
  SetTextStyle(DefaultFont, VertDir, 2);
  OutTextXY(500, 40, 'Vertical');
  SetTextStyle(TriplexFont, HorizDir, 4);
  OutTextXY(10, 120, 'Triplex');
  { all sizes, over a picture: the gaps keep it }
  SetFillStyle(SlashFill, 9);
  Bar(10, 180, 639, 340);
  t := 'A';
  j := 10;
  for i := 1 to 10 do
  begin
    SetTextStyle(DefaultFont, HorizDir, i);
    SetColor(i);
    OutTextXY(j, 185, t);
    SetTextStyle(DefaultFont, VertDir, i);
    OutTextXY(j + i * 8, 260, 'g');
    Inc(j, i * 9);
  end;
  SetColor(12);
  for i := 0 to 2 do
    for j := 0 to 2 do
    begin
      SetTextJustify(i, j);
      SetTextStyle(DefaultFont, HorizDir, 1);
      OutTextXY(100 + i * 150, 360 + j * 40, 'just');
      SetTextStyle(DefaultFont, VertDir, 1);
      OutTextXY(170 + i * 150, 360 + j * 40, 'just');
    end;
  SetTextJustify(LeftText, TopText);
  SetTextStyle(DefaultFont, HorizDir, 1);
  t := '';
  for i := 32 to 126 do t := t + Chr(i);
  OutTextXY(0, 465, Copy(t, 1, 80));
  SetViewPort(550, 20, 620, 100, ClipOn);
  OutTextXY(3, 3, 'clipped text');
  OutTextXY(-3, 13, 'clipped text');
  OutTextXY(3, 76, 'clipped');
  MoveTo(3, 30);
  OutText('ab');
  OutText('cd');
  Log('text ' + S(GetX) + ',' + S(GetY) + ' ' + S(TextWidth('Hello')) + ',' + S(TextHeight('Hello')));
  if not isVga then Log('int 1F ' + S(MemW[0:$7E]) + ':' + S(MemW[0:$7C]));
  SetViewPort(0, 0, 639, 479, ClipOff);
  OutTextXY(0, 473, Copy(t, 81, 20));
end;

procedure Pixels;
var i, bad: Integer;
begin
  bad := 0;
  for i := 0 to 255 do PutPixel(100 + i, 100 + i mod 7, i mod 16);
  for i := 0 to 255 do
    if GetPixel(100 + i, 100 + i mod 7) <> i mod 16 then Inc(bad);
  Log('getpixel wrong ' + S(bad));
end;

procedure ViewPorts;
begin
  SetColor(15);
  SetViewPort(100, 100, 300, 300, ClipOn);
  Line(-50, -50, 400, 300);
  Circle(0, 0, 80);
  SetFillStyle(SolidFill, 2);
  Bar(150, 150, 400, 400);
  PutPixel(-10, -10, 15);
end;

procedure Images;
var p: Pointer; size: Word; i: Integer;
begin
  SetFillStyle(SolidFill, 2);  Bar(20, 20, 60, 60);
  SetFillStyle(SolidFill, 12); Bar(40, 40, 90, 70);
  size := ImageSize(20, 20, 99, 79);
  GetMem(p, size);
  FillChar(p^, size, 0);
  GetImage(20, 20, 99, 79, p^);
  PutImage(205, 103, p^, NormalPut);
  PutImage(300, 200, p^, XORPut);
  PutImage(310, 210, p^, XORPut);
  for i := 1 to 4 do
  begin
    SetFillStyle(SolidFill, 5);
    Bar(i * 120 - 20, 300, i * 120 + 50, 340);
    PutImage(i * 120, 310, p^, i);
  end;
  { every operation, over all colours, with different positions and widths }
  FreeMem(p, size);
  ColorBars;
  GetMem(p, ImageSize(0, 0, 160, 40));
  for i := 0 to 15 do
  begin
    GetImage(200 + i, 90, 200 + i * 2 + i * i div 2, 110, p^);
    PutImage(i * 38 + i mod 9, 130 + i, p^, i mod 5);
    PutImage(i * 37 + i mod 8, 60 - i, p^, i mod 5);
  end;
  GetImage(0, 95, 160, 135, p^);
  PutImage(479, 439, p^, CopyPut);
  PutImage(0, 439, p^, NotPut);
  FreeMem(p, ImageSize(0, 0, 160, 40));
end;

procedure Flood;
var i: Integer;
begin
  SetColor(14);
  Rectangle(140, 140, 600, 300);
  SetFillStyle(SlashFill, 3);
  FloodFill(5, 5, 14);                  { up to the edge of the screen }
  Log('flood ' + S(GraphResult));
  SetColor(15);
  Rectangle(150, 150, 280, 250);
  Line(150, 150, 280, 250);
  SetFillStyle(SolidFill, 9);
  FloodFill(160, 240, 15);
  SetFillStyle(HatchFill, 10);
  FloodFill(270, 160, 15);
  Log('flood ' + S(GraphResult));
  { holes, narrow places, other colours in the area }
  SetColor(12);
  Ellipse(450, 200, 0, 360, 120, 90);
  SetColor(14);
  Ellipse(420, 180, 0, 360, 40, 30);
  SetColor(12);
  Ellipse(490, 220, 0, 360, 30, 50);
  Line(380, 260, 520, 130);
  Bar(430, 230, 440, 240);
  SetFillStyle(XHatchFill, 12);         { in the colour of the border }
  FloodFill(450, 280, 12);
  SetFillStyle(SlashFill, 3);
  FloodFill(400, 150, 12);
  SetViewPort(20, 300, 137, 453, ClipOn);
  SetColor(7);
  for i := 0 to 12 do
  begin
    Line(i * 10, (i and 1) * 20, i * 10, 130 + (i and 1) * 20);
    PutPixel(i * 10 + 5, 75, 7);
  end;
  SetFillStyle(WideDotFill, 6);
  FloodFill(3, 3, 7);
  FloodFill(200, 3, 7);
  Log('flood ' + S(GraphResult));
end;

procedure FloodMemory;
{ The third fill has too little memory: an error, but nothing else breaks. }
const sizes: array[0..2] of Word = (4096, 2000, 600);
var gd, gm, i, k: Integer; t: String;
begin
  t := 'flood';
  for k := 0 to 2 do
  begin
    CloseGraph;
    SetGraphBufSize(sizes[k]);
    gd := InstallUserDriver('EC1834', nil);
    gm := 0;
    InitGraph(gd, gm, '');
    SetColor(15);
    for i := 0 to 60 do Line(i * 10, 80, i * 10, 100);
    SetFillStyle(SolidFill, 4);
    FloodFill(300, 200, 15);
    t := t + ' ' + S(GraphResult) + ':' + S(GetPixel(35, 90));
  end;
  Bar(0, 0, 50, 50);
  Log(t + ' ' + S(GetPixel(10, 10)));
end;

procedure LineStyles;
var i: Integer;
begin
  SetColor(15);
  for i := 0 to 3 do
  begin
    SetLineStyle(i, 0, NormWidth);
    Line(10, 20 + i * 20, 400, 27 + i * 20);
    SetLineStyle(i, 0, ThickWidth);
    Line(10, 220 + i * 20, 400, 227 + i * 20);
  end;
  SetLineStyle(UserBitLn, $F0F1, NormWidth);
  Line(500, 10, 600, 400);
  { all directions }
  for i := 0 to 15 do
    Line(220 + Round(30 * Cos(i * Pi / 8)), 380 + Round(30 * Sin(i * Pi / 8)),
      220 + Round(90 * Cos(i * Pi / 8)), 380 + Round(90 * Sin(i * Pi / 8)));
end;

procedure Polygon;
var p: array[0..3] of PointType;
begin
  SetFillStyle(SolidFill, 12);
  p[0].x := 100; p[0].y := 200;
  p[1].x := 300; p[1].y := 220;
  p[2].x := 150; p[2].y := 400;
  p[3] := p[0];
  FillPoly(4, p);
end;

procedure Paging;
begin
  SetColor(15);
  Rectangle(0, 0, GetMaxX, GetMaxY);
  SetActivePage(1);
  SetColor(14);
  Rectangle(0, 0, GetMaxX, GetMaxY);
  SetFillStyle(SolidFill, 4);
  Bar(100, 100, 200, 200);
  SetVisualPage(1);
end;

procedure Mode400;
{ 640x400 on both pages. VGA has no such mode: the same is drawn into the
  upper part of 640x480, with the aspect ratio set. }

  procedure Page(c: Word);
  begin
    SetColor(c);
    Rectangle(0, 0, 639, 399);
    Line(0, 0, 639, 399);
    Circle(320, 200, 150);
    SetFillStyle(HatchFill, c - 1);
    Bar(20, 300, 200, 398);
    SetFillStyle(SolidFill, c - 2);
    Bar(500, 380, 638, 398);
    PutPixel(2, 398, c);
  end;

begin
  if isVga then
  begin
    SetAspectRatio(8333, 10000);
    SetViewPort(0, 0, 639, 399, ClipOn);
    Page(12);
  end
  else
  begin
    Page(15);
    SetActivePage(1);
    SetFillStyle(SolidFill, 7);
    Bar(0, 0, 639, 399);
    ClearDevice;
    Page(12);
    SetActivePage(0);
    Line(0, 200, 639, 200);
    SetActivePage(2);                   { no such page: nothing happens }
    Line(0, 100, 639, 100);
    SetVisualPage(1);
    SetVisualPage(2);
  end;
end;

procedure ModeChange;
{ Through all modes; ends in 640x350 on page 1, which must be empty although
  something was drawn there before. }
var i, last: Integer;
begin
  if isVga then last := 0 else last := 2;
  for i := 0 to last do
  begin
    if not isVga then SetGraphMode(i);
    Log(GetModeName(GetGraphMode) + ' ' + S(GetMaxX) + ',' + S(GetMaxY));
    SetFillStyle(SolidFill, 5);
    SetActivePage(1);
    Bar(0, 0, GetMaxX, GetMaxY);
  end;
  RestoreCrtMode;
  if not isVga then Log('text mode ' + S(Mem[$40:$49]));
  if isVga then SetGraphMode(VGAMed) else SetGraphMode(1);
  SetActivePage(1);
  SetVisualPage(1);
  SetColor(14);
  Circle(320, 175, 100);
end;

procedure Tiny;
const pat: FillPatternType = ($01, $03, $07, $0F, $F0, $80, $00, $A7);
var i: Integer;
begin
  for i := 0 to 8 do
  begin
    SetFillPattern(pat, i + 1);
    Bar(100 + i * 41, 300 + i, 100 + i * 42 + i, 330);
  end;
  SetColor(15);
  Rectangle(0, 0, 639, 479);
  Rectangle(10, 10, 10, 100);
  Rectangle(20, 10, 120, 10);
  Rectangle(30, 20, 31, 21);
  PutPixel(320, 240, 12);
  Line(330, 240, 330, 240);
  SetFillStyle(SolidFill, 15);
  Bar(340, 240, 340, 240);
  Bar(350, 240, 360, 240);
  Bar(370, 240, 370, 250);
end;

procedure FullBar;
begin
  SetFillStyle(SolidFill, 5);
  Bar(0, 0, 639, 479);
end;

procedure ClearScreen;
begin
  SetFillStyle(SolidFill, 15);
  Bar(20, 20, 600, 60);
  ClearDevice;
  SetColor(3);
  Line(0, 470, 639, 470);
end;

procedure XorLines;
begin
  ColorBars;
  SetWriteMode(XORPut);
  SetColor(12); Line(0, 10, 639, 90);
  SetColor(15); Line(0, 90, 639, 10);
  SetColor(1);  Line(0, 50, 639, 50);
  { drawn twice: must vanish }
  SetColor(7);  Line(0, 30, 639, 60); Line(0, 30, 639, 60);
  { which other functions use XOR? }
  SetColor(14);
  SetFillStyle(SolidFill, 6);
  Rectangle(20, 20, 200, 180);
  Bar(30, 60, 180, 170);
  Rectangle(10, 70, 210, 130);
  PutPixel(90, 90, 5);
  SetLineStyle(DashedLn, 0, ThickWidth);
  Rectangle(400, 20, 500, 180);
  FillEllipse(560, 100, 40, 40);
  SetWriteMode(CopyPut);
  Line(0, 0, 639, 190);
end;

procedure Palettes;
begin
  ColorBars;
  SetPalette(1, EGARed);
  SetPalette(2, EGAYellow);
end;

procedure Background;
{ The gaps of the patterns and the screen take the background colour. Sets
  the palette in all other ways, too. }
var pal: PaletteType;
begin
  SetFillStyle(HatchFill, 14);
  Bar(20, 120, 300, 200);
  ColorBars;
  GetPalette(pal);
  pal.Colors[9] := pal.Colors[2];
  pal.Colors[10] := EGABrown;
  SetAllPalette(pal);
  SetRGBPalette(3, $DD, 0, 0);          { a number }
  SetRGBPalette(pal.Colors[8], 255, 255, 255);  { or an EGA colour }
  SetBkColor(1);
  SetFillStyle(CloseDotFill, 7);
  Bar(320, 120, 600, 200);
  SetPalette(1, 12);
  Log('background ' + S(GetBkColor));
end;

procedure Overlap;
{ Every colour drawn over every other one: shows planes that are not
  written, or neighbour pixels that are damaged. }
var i: Integer;
begin
  ColorBars;
  for i := 0 to 15 do
  begin
    SetColor(i);
    Line(0, i * 6, 639, i * 6 + 5);
    Line(i * 40 + 3, 0, i * 40 + 3, 100);
    PutPixel(i * 40 + 20, 98, 15 - i);
  end;
end;

procedure Circles;
var i: Integer; arcs: ArcCoordsType;
begin
  { true circles in pixels, whatever the aspect ratio is }
  for i := 1 to 15 do
  begin
    SetColor(i);
    Ellipse(160, 240, 0, 360, i * 10, i * 10);
  end;
  SetColor(15);
  for i := 0 to 7 do
    Ellipse(400, 240, i * 45 + 5, i * 45 + 35, 80, 80);
  Ellipse(540, 120, 10, 100, 60, 60);
  Ellipse(540, 320, 300, 80, 60, 60);
  for i := 1 to 8 do Ellipse(330 + i * 20, 20, 0, 360, i, i);
  { where the software has to draw: thick, outside the viewport }
  SetLineStyle(SolidLn, 0, ThickWidth);
  Ellipse(600, 440, 0, 360, 25, 25);
  SetLineStyle(SolidLn, 0, NormWidth);
  SetViewPort(320, 400, 380, 460, ClipOn);
  Ellipse(10, 10, 0, 360, 30, 30);
  SetViewPort(0, 0, GetMaxX, GetMaxY, ClipOn);
  { XOR is for lines only: these are drawn as always }
  SetFillStyle(SolidFill, 5);
  Bar(560, 10, 600, 50);
  SetWriteMode(XORPut);
  SetColor(14);
  Ellipse(580, 40, 0, 360, 25, 25);
  Ellipse(600, 220, 0, 360, 30, 30);
  Ellipse(600, 220, 0, 360, 30, 30);
  SetWriteMode(CopyPut);
  SetColor(15);
  { nearly closed, and tiny arcs }
  Ellipse(420, 430, 100, 95, 40, 40);
  Ellipse(420, 430, 44, 46, 30, 30);
  Ellipse(420, 430, 350, 10, 20, 20);
  Ellipse(490, 430, 30, 30, 20, 20);
  SetViewPort(480, 380, 639, 479, ClipOn);
  for i := 0 to 24 do
  begin
    Arc(40 + i mod 4, 50, i * 15, i * 32 mod 361, i + 20);
    GetArcCoords(arcs);
    if i > 0 then  { for an empty arc Borland returns leftovers }
      Log('arc ' + S(arcs.X) + ',' + S(arcs.Y) + ' ' + S(arcs.XStart) + ',' + S(arcs.YStart) + ' '
      + S(arcs.XEnd) + ',' + S(arcs.YEnd));
  end;
  for i := 1 to 3 do
  begin
    Arc(40, 50, 10, 70, 10);
    if i = 1 then PieSlice(120, 50, 20, 130, 15);
    if i = 2 then FillEllipse(120, 50, 20, 15);
    if i = 3 then Sector(120, 50, 40, 160, 20, 25);
    GetArcCoords(arcs);
    Log('arc ' + S(arcs.X) + ',' + S(arcs.Y) + ' ' + S(arcs.XStart) + ',' + S(arcs.YStart) + ' '
      + S(arcs.XEnd) + ',' + S(arcs.YEnd));
  end;
end;

procedure Ellipses;
{ from the GDC, in 8 to 16 arcs; the flattest ones from the kernel }
const flat: array[0..7] of Integer = (150, 125, 100, 75, 50, 30, 15, 4);
var i: Integer; arcs: ArcCoordsType;
  procedure Coords;
  begin
    GetArcCoords(arcs);
    Log('arc ' + S(arcs.X) + ',' + S(arcs.Y) + ' ' + S(arcs.XStart) + ',' + S(arcs.YStart) + ' '
      + S(arcs.XEnd) + ',' + S(arcs.YEnd));
  end;
begin
  SetColor(7);
  Ellipse(319, 239, 0, 360, 319, 239);
  for i := 0 to 7 do
  begin
    SetColor(i + 8);
    Ellipse(160, 160, 0, 360, 149, flat[i]);
  end;
  { as Circle draws them at 640x400 }
  for i := 1 to 11 do
  begin
    SetColor(i);
    Ellipse(450, 130, 0, 360, i * 12, i * 10);
  end;
  { upright }
  SetColor(15);
  for i := 1 to 6 do Ellipse(80, 380, 0, 360, i * 5, 60 + i * 5);
  { parts of every kind }
  for i := 0 to 11 do
  begin
    SetColor(i + 4);
    Ellipse(230, 380, i * 30 + 3, i * 30 + 25, 90, 50);
    Coords;
  end;
  SetColor(14);
  Ellipse(230, 380, 300, 80, 60, 30); Coords;
  Ellipse(230, 380, 100, 95, 40, 20); Coords;
  Ellipse(230, 380, 44, 47, 25, 12); Coords;
  SetViewPort(340, 290, 629, 469, ClipOn);
  for i := 0 to 24 do
  begin
    Ellipse(140, 90, i * 15, (i * 32 + 7) mod 361, i * 3 + 20, 80 - i * 2);
    Coords;
  end;
  { larger than the viewport, thick, XOR: this one is drawn as always }
  Ellipse(20, 20, 0, 360, 40, 30);
  SetLineStyle(SolidLn, 0, ThickWidth);
  Ellipse(250, 30, 0, 360, 30, 15);
  SetLineStyle(SolidLn, 0, NormWidth);
  SetWriteMode(XORPut);
  Ellipse(250, 150, 0, 360, 30, 20);
  Ellipse(250, 150, 0, 360, 30, 20);
  SetWriteMode(CopyPut);
  { small }
  for i := 1 to 9 do Ellipse(i * 20, 10, 0, 360, i, 10 - i);
  { the outline has to cover the edge of the area }
  SetViewPort(0, 0, GetMaxX, GetMaxY, ClipOn);
  SetFillStyle(SolidFill, 1);
  FillEllipse(230, 440, 60, 25);
  FillEllipse(330, 445, 25, 30);
end;

procedure Clipped;
{ Left all of it, right the same in two windows: run.py compares them }

  procedure Shapes(x, y: Integer);
  var i: Integer;
  begin
    for i := 1 to 7 do
    begin
      SetColor(i);
      Ellipse(x, y, 0, 360, i * 22, 118 - i * 10);
      SetColor(i + 8);
      Ellipse(x, y, 0, 360, i * 14, i * 14);
    end;
    SetColor(8);
    Ellipse(x, y, 0, 360, 158, 30);
    SetColor(15);
    for i := 0 to 5 do
    begin
      Ellipse(x, y, i * 60 + 10, i * 60 + 45, 120, 100);
      Ellipse(x, y, i * 60 + 10, i * 60 + 45, 111, 111);
    end;
  end;

begin
  Shapes(160, 120);
  Shapes(160, 360);
  SetViewPort(400, 45, 539, 170, ClipOn);
  Shapes(80, 75);
  SetViewPort(483, 283, 620, 402, ClipOn);
  Shapes(-3, 77);
end;

procedure Outside;
{ Larger than the screen, or with the centre beyond it }
var i: Integer; arcs: ArcCoordsType;
  procedure Arc1(x, y: Integer; a, b, rx, ry: Word);
  begin
    Ellipse(x, y, a, b, rx, ry);
    GetArcCoords(arcs);
    Log('arc ' + S(arcs.X) + ',' + S(arcs.Y) + ' ' + S(arcs.XStart) + ',' + S(arcs.YStart) + ' '
      + S(arcs.XEnd) + ',' + S(arcs.YEnd));
  end;
begin
  for i := 1 to 7 do
  begin
    SetColor(i);
    Arc1(320, 240, 0, 360, 240 + i * 22, 240 + i * 14);
  end;
  SetColor(9);  Arc1(320, 240, 0, 360, 300, 300);
  SetColor(10); Arc1(-50, 100, 0, 360, 200, 150);
  SetColor(11); Arc1(700, 500, 0, 360, 300, 220);
  SetColor(12); Arc1(320, -400, 0, 360, 500, 450);
  SetColor(13); Arc1(320, 900, 0, 360, 700, 700);
  SetColor(14); Arc1(-1000, 240, 0, 360, 1100, 1100);
  SetColor(15); Arc1(100, 470, 20, 200, 90, 60);
  Arc1(630, 60, 100, 300, 50, 50);
  { nothing of it is to be seen }
  Arc1(320, 240, 0, 360, 450, 450);
  Arc1(-300, -300, 0, 360, 100, 80);
  { without clipping the viewport only moves the origin }
  SetViewPort(300, 200, 340, 240, ClipOff);
  SetColor(7); Arc1(20, 20, 0, 360, 90, 40);
  SetFillStyle(SolidFill, 4);
  SetViewPort(560, 380, 639, 440, ClipOn);
  FillEllipse(70, 30, 40, 25);
end;

procedure PatternEdges;
{ Every position of both edges in a word, each colour and pattern, over lines
  that must stay as they are beside the bars }
var x, w, i: Integer;
begin
  for i := 0 to 159 do
  begin
    SetColor(i mod 15 + 1);
    Line(i * 4, 0, 639 - i * 4, 479);
  end;
  i := 0;
  for x := 0 to 7 do
    for w := 0 to 25 do
    begin
      SetFillStyle(i mod 10 + 2, i mod 15 + 1);
      Bar(w * 24 + x, x * 40 + i mod 5, w * 24 + x + w, x * 40 + 20 + i mod 13);
      Inc(i);
    end;
  for i := 0 to 14 do
  begin
    SetFillStyle(i mod 10 + 2, 15 - i);
    Bar(i * 3, 330 + i * 9, 639 - i * 5, 330 + i * 9 + i mod 4);
  end;
  SetFillStyle(XHatchFill, 6);
  Bar(0, 470, 639, 479);
  Bar(639, 0, 639, 320);
end;

procedure RoundCircle;
begin
  SetColor(15);
  Circle(320, 240, 100);
end;

procedure Timing;
var i, size: Integer; t: LongInt; what: String; p: Pointer;
  procedure Start(w: String);
  begin
    what := w;
    t := Ticks;
    while t = Ticks do ;
    t := Ticks;
  end;
  procedure Stop(count: LongInt);
  begin
    { reading a pixel waits until the GDC has drawn everything }
    if GetPixel(0, 0) = 99 then Exit;
    { a tick of the EC 1834 is 53.33 ms }
    Log('time ' + S((Ticks - t) * 53333 div count) + ' us ' + what);
  end;
begin
  Start('putpixel'); for i := 1 to 500 do PutPixel(i, 5, 15); Stop(500);
  Start('line 640 colour 15'); SetColor(15);
  for i := 1 to 50 do Line(0, i, 639, i); Stop(50);
  Start('line 640 colour 5'); SetColor(5);
  for i := 1 to 50 do Line(0, i, 639, i); Stop(50);
  Start('line 48 colour 15'); SetColor(15);
  for i := 1 to 100 do Line(5, 200, 53, 200); Stop(100);
  Start('line 47 colour 15');
  for i := 1 to 100 do Line(5, 200, 52, 200); Stop(100);
  Start('line 48 colour 5'); SetColor(5);
  for i := 1 to 100 do Line(5, 200, 53, 200); Stop(100);
  Start('line 47 colour 5');
  for i := 1 to 100 do Line(5, 200, 52, 200); Stop(100);
  Start('line 10 colour 15'); SetColor(15);
  for i := 1 to 200 do Line(i, 200, i + 7, 209); Stop(200);
  Start('circle r 100');
  for i := 1 to 30 do Ellipse(320, 240, 0, 360, 100, 100); Stop(30);
  SetFillStyle(SolidFill, 1);
  Start('fillellipse 100 60');
  for i := 1 to 4 do FillEllipse(320, 240, 100, 60); Stop(4);
  Start('ellipse 100 60');
  for i := 1 to 30 do Ellipse(320, 240, 0, 360, 100, 60); Stop(30);
  Start('ellipse 60 50');
  for i := 1 to 30 do Ellipse(320, 240, 0, 360, 60, 50); Stop(30);
  Start('ellipse 300 230');
  for i := 1 to 20 do Ellipse(320, 240, 0, 360, 300, 230); Stop(20);
  Start('ellipse 300 60');
  for i := 1 to 20 do Ellipse(320, 240, 0, 360, 300, 60); Stop(20);
  Start('ellipse 300 20, kernel');
  for i := 1 to 2 do Ellipse(320, 240, 0, 360, 300, 20); Stop(2);
  Start('circle r 300, clipped');
  for i := 1 to 10 do Ellipse(320, 240, 0, 360, 300, 300); Stop(10);
  Start('ellipse 270 250, clipped');
  for i := 1 to 10 do Ellipse(320, 240, 0, 360, 270, 250); Stop(10);
  Start('cleardevice'); for i := 1 to 3 do ClearDevice; Stop(3);
  SetFillStyle(SolidFill, 15);
  Start('bar 64x64 colour 15');
  for i := 1 to 20 do Bar(100, 100, 163, 163); Stop(20);
  SetFillStyle(SolidFill, 5);
  Start('bar 64x64 colour 5');
  for i := 1 to 20 do Bar(100, 100, 163, 163); Stop(20);
  SetFillStyle(HatchFill, 15);
  Start('bar 64x64 hatch');
  for i := 1 to 20 do Bar(100, 100, 163, 163); Stop(20);
  SetFillStyle(SolidFill, 15);
  SetFillStyle(HatchFill, 5);
  Start('bar 64x64 hatch, colour 5');
  for i := 1 to 20 do Bar(100, 100, 163, 163); Stop(20);
  SetFillStyle(HatchFill, 15);
  Start('bar 100x1 hatch');
  for i := 1 to 100 do Bar(101, 100, 200, 100); Stop(100);
  Start('bar 20x1 hatch');
  for i := 1 to 100 do Bar(101, 100, 120, 100); Stop(100);
  Start('bar 5x1 hatch');
  for i := 1 to 100 do Bar(97, 100, 101, 100); Stop(100);
  Start('bar 10x10 hatch');
  for i := 1 to 100 do Bar(101, 100, 110, 109); Stop(100);
  SetFillStyle(HatchFill, 5);
  Start('bar 20x1 hatch, colour 5');
  for i := 1 to 100 do Bar(101, 100, 120, 100); Stop(100);
  SetFillStyle(HatchFill, 15);
  Start('bar full screen hatch'); Bar(0, 0, 639, 479); Stop(1);
  Start('pieslice hatch'); PieSlice(320, 240, 30, 200, 90); Stop(1);
  SetFillStyle(SolidFill, 15);
  Start('bar full screen'); Bar(0, 0, 639, 479); Stop(1);
  SetTextStyle(DefaultFont, HorizDir, 1);
  Start('text char colour 15'); OutTextXY(0, 0, 'The quick brown fox jumps over the lazy dog'); Stop(43);
  ClearDevice;
  Start('flood fill 100x100'); SetColor(15); Rectangle(100, 100, 199, 199); FloodFill(150, 150, 15); Stop(1);
  ClearDevice; Rectangle(0, 100, 600, 200);
  for i := 1 to 59 do Line(i * 10, 110, i * 10, 200);
  Start('flood fill, 60 columns'); FloodFill(5, 105, 15); Stop(1);
  size := ImageSize(0, 0, 63, 63);
  GetMem(p, size);
  Start('getimage 64x64'); for i := 1 to 10 do GetImage(100, 100, 163, 163, p^); Stop(10);
  Start('putimage 64x64 aligned'); for i := 1 to 10 do PutImage(200, 100, p^, CopyPut); Stop(10);
  Start('putimage 64x64'); for i := 1 to 10 do PutImage(203, 200, p^, CopyPut); Stop(10);
  Start('putimage 64x64 XOR'); for i := 1 to 10 do PutImage(203, 300, p^, XORPut); Stop(10);
  { characters above 127, to look at in E21.png }
  ClearDevice;
  SetTextStyle(DefaultFont, HorizDir, 3);
  OutTextXY(0, 0, #129#132#148#154#142#153#225#219#176#224);
end;

procedure SaveRaw;
{ rows of 4 x 80 bytes, plane 3 first }
var f: File; y: Integer; row: array[0..400] of Byte;
begin
  SetViewPort(0, 0, GetMaxX, GetMaxY, ClipOn);
  Assign(f, mode + ParamStr(2) + '.RAW');
  Rewrite(f, 320);
  for y := 0 to lines - 1 do
  begin
    GetImage(0, y, 639, y, row);
    BlockWrite(f, row[4], 1);
  end;
  Close(f);
end;

procedure Sums(page: Integer);
{ one checksum for 16 rows, read by the driver itself }
var y, i: Integer; sum: Word; t: String; row: array[0..401] of Byte;
const hex: array[0..15] of Char = '0123456789ABCDEF';
begin
  SetActivePage(page);
  SetViewPort(0, 0, GetMaxX, GetMaxY, ClipOn);
  t := '';
  sum := 0;
  for y := 0 to lines - 1 do
  begin
    GetImage(0, y, 639, y, row);
    asm
      push ds
      push ss
      pop ds
      lea si, row
      add si, 4
      mov cx, 160
      mov bx, sum
      cld
    @1:
      lodsw
      rol bx, 1
      add bx, ax
      loop @1
      mov sum, bx
      pop ds
    end;
    if (y and 15 = 15) or (y = lines - 1) then
    begin
      for i := 3 downto 0 do t := t + hex[(sum shr (i * 4)) and 15];
      sum := 0;
    end;
  end;
  Log('sums' + S(page) + ' ' + t);
end;

var code: Integer; m: String;
begin
  m := ParamStr(1);
  mode := m[1];
  isVga := mode = 'V';
  Val(ParamStr(2), n, code);
  Init;
  case n of
    0: ColorBars;
    1: Lines1;
    2: Bars;
    3: Boxes;
    4: Curves;
    5: TextOut;
    6: Pixels;
    7: ViewPorts;
    8: Images;
    9: Flood;
   10: LineStyles;
   11: Polygon;
   12: Paging;
   13: Tiny;
   14: FullBar;
   15: ClearScreen;
   16: XorLines;
   17: Palettes;
   18: Overlap;
   19: Circles;
   20: RoundCircle;
   21: Timing;
   22: Mode400;
   23: ModeChange;
   25: Background;
   26: FloodMemory;
   27: Ellipses;
   28: Clipped;
   29: Outside;
   30: PatternEdges;
  end;
  if isVga then SaveRaw
  else
  begin
    Finished;
    if (mode = 'D') and (n <> 21) then SaveRaw;
    if mode in ['R', 'S'] then
    begin
      Sums(0);
      if n in [12, 22, 23] then Sums(1);
    end;
  end;
  CloseGraph;
end.
