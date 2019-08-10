program bgi_test;
uses crt,graph,dos;
type
    Point3d = array [0..2] of double;
    Point2d = array [0..1] of integer;
    Edge    = array [0..1] of word;

procedure projection(vertices : array of Point3d;
                     var pixel : array of Point2d);
var i:integer;
begin
 for i:=LOW(vertices) to HIGH(vertices) do begin
   if vertices[i][2] > 0.1 then begin
      pixel[i][0] := Round((vertices[i][0] / (vertices[i][2])*320 + 320));
      pixel[i][1] := Round((vertices[i][1] / (vertices[i][2])*240 + 240));
   end else begin
      pixel[i][0] := Round((vertices[i][0] / -1)*320 + 320);
      pixel[i][1] := Round((vertices[i][1] / -1)*240 + 240);
   end;
 end;
end;

procedure drawObject(edges: array of Edge;
                     old: array of Point2D;
                     new: array of Point2D);
var i:integer;
    x1,x2,y1,y2:integer;
begin
  setColor(15);
  for i:=LOW(edges) to high(edges) do begin
   x1 := new[edges[i][0]][0]; y1:=new[edges[i][0]][1];
   x2 := new[edges[i][1]][0]; y2:=new[edges[i][1]][1];

   if (x1>=0) and (y1>=0) and (x2>=0) and (y2>=0) and
      (x1<=640) and (y1<=480) and (x2<=640) and (y2<=480) then
      line(x1,y1,x2,y2);
  end;
  setcolor(0);
  for i:=LOW(edges) to high(edges) do begin
   x1 := old[edges[i][0]][0]; y1:=old[edges[i][0]][1];
   x2 := old[edges[i][1]][0]; y2:=old[edges[i][1]][1];

   if (x1>=0) and (y1>=0) and (x2>=0) and (y2>=0) and
      (x1<=640) and (y1<=480) and (x2<=640) and (y2<=480) then
      line(x1,y1,x2,y2);
  end;
end;

procedure defineCube(var points: array of Point3D;
                     var edges : array of Edge);
begin
  points[0][0] := -0.5; points[0][1] := -0.5; points[0][2] := 1.0;
  points[1][0] := -0.5; points[1][1] :=  0.5; points[1][2] := 1.0;
  points[2][0] :=  0.5; points[2][1] :=  0.5; points[2][2] := 1.0;
  points[3][0] :=  0.5; points[3][1] := -0.5; points[3][2] := 1.0;
  points[4][0] := -0.5; points[4][1] := -0.5; points[4][2] := 2.0;
  points[5][0] := -0.5; points[5][1] :=  0.5; points[5][2] := 2.0;
  points[6][0] :=  0.5; points[6][1] :=  0.5; points[6][2] := 2.0;
  points[7][0] :=  0.5; points[7][1] := -0.5; points[7][2] := 2.0;

  edges[0][0] := 0; edges[0][1] := 1;
  edges[1][0] := 1; edges[1][1] := 2;
  edges[2][0] := 2; edges[2][1] := 3;
  edges[3][0] := 3; edges[3][1] := 0;

  edges[4][0] := 4; edges[4][1] := 5;
  edges[5][0] := 5; edges[5][1] := 6;
  edges[6][0] := 6; edges[6][1] := 7;
  edges[7][0] := 7; edges[7][1] := 4;

  edges[8][0] := 0; edges[8][1] := 4;
  edges[9][0] := 1; edges[9][1] := 5;
  edges[10][0] := 2; edges[10][1] := 6;
  edges[11][0] := 3; edges[11][1] := 7;
end;

procedure rotatePoints(inp: array of Point3D;
                       var out: array of Point3D);
const
     a=0.9848077;  b= 0.0000000; c= 0.1736482;
     d=0.0000000;  e= 1.0000000; f= 0.0000000;
     g=-0.1736482; h= 0.0000000; i= 0.9848077;

var j:integer;
begin
 for j:=LOW(inp) to HIGH(inp) do begin
   out[j][0] := a*inp[j][0] + b*inp[j][1] + c*(inp[j][2]-1.5);
   out[j][1] := d*inp[j][0] + e*inp[j][1] + f*(inp[j][2]-1.5);
   out[j][2] := g*inp[j][0] + h*inp[j][1] + i*(inp[j][2]-1.5)+1.5;
 end;
end;

procedure init(gr:word);
var driverId, mode: integer;
    i:word;
begin
     if gr = 0 then begin
       driverId := installuserdriver('debug',NIL);
(*     driverId := CGA; *)

       if driverId = grError then begin
          writeln('Error, failed to install ec1834 driver');
          halt(1)
       end;

       mode := 0 ;
     end else begin
         driverId := VGA;
         mode := 2;
     end;
     initgraph(driverId,mode, 'd:\bgi\');

     if graphResult <> grOk then begin
        writeln('Error during setup of the driver.');
        halt(2);
     end;
(*     readln;*)
     sound(440); delay(100); nosound;

    (* port[$3de]:=$2b;
     for i:=0 to $4000 do memw[$B800:2*i]:= $555a;*)

end;


procedure cube;
var
    p3d   : array [0..1] of array [0..7] of Point3d;
    p2d   : array [0..1] of array [0..7] of Point2D;
    edges : array [0..11] of Edge;
    index : word;
    nindex: word;
begin
     defineCube(p3d[0], edges);
     projection(p3d[0], p2d[1]);
     index := 0;
     repeat
       nindex := (index + 1) and $01;
       rotatePoints(p3d[index],p3d[nindex]);
       projection(p3d[nindex], p2d[index]);
       drawObject(edges, p2d[nindex], p2d[index]);
       index := nindex;
     until keypressed;
     readln;
     closeGraph;
end;


procedure colorBarTest;
var i:integer;
    c: word;
    x1,y1,x2,y2,x3,y3 :word;
    hs,ms,ss,mss : word;
    he,me,se,mse : word;
    linecount: word;
    performance: double;

begin
     getTime(hs,ms,ss,mss);
     linecount := 0;
     for c:=0 to 16 do begin
         setColor(c and $0f);
         x1 := c*16-4;
         y1 := c*10;
         x2 := 640 - x1 + 4;
         x3 := c*30+5;
         y3 := (c+1)*30 -5;
         for i:=0 to 99 do begin
             line(x1,y1+i,x2,y1+i);
             line(x3,i+380,y3,i+380);
             linecount:=linecount + 2;
         end;
         line(x1,y1+99,x1,300);
         line(x2,y1+99,x2,300);
         linecount:=linecount + 2;
     end;
     getTime(he, me, se, mse);

     performance := (he*3600 + me * 60 + se + mse/100.0)-
                    (hs*3600 + ms * 60 + ss + mss/100.0);
     performance := performance / linecount;
     sound(440); delay(100); nosound;
     sound(440); delay(100); nosound;
     sound(440); delay(100); nosound;
     readln;
     closeGraph;
     writeln('Draw Start: ',hs,':',ms,':',ss,'.',mss);
     writeln('Draw End: ',he,':',me,':',se,'.',mse);
     writeln('Line Count:', linecount);
     writeln('Ms per Line:', (performance*1000):6:3);
end;

procedure fillbartest;
var style: word;
    color: word;
    hs,ms,ss,mss : word;
    he,me,se,mse : word;
    linecount : word;
    performance: double;
begin
  linecount := 0;
  getTime(hs,ms,ss,mss);

  for color:= 0 to 15 do begin
    for style:= 0 to 11 do begin
      setfillstyle(style,color);
      bar(style*50,color*30, style*50+45, color*30+25);
      inc(linecount);
    end
  end;
  getTime(he, me, se, mse);
  performance := (he*3600 + me * 60 + se + mse/100.0)-
                 (hs*3600 + ms * 60 + ss + mss/100.0);
  performance := performance / linecount;
  sound(440); delay(100); nosound;
  sound(440); delay(100); nosound;
  sound(440); delay(100); nosound;

(*  readln;*)
  setfillstyle(11,10);
  bar(160,120,480,360);
  readln;
  closeGraph;
  writeln('Draw Start: ',hs,':',ms,':',ss,'.',mss);
  writeln('Draw End: ',he,':',me,':',se,'.',mse);
  writeln('Bar Count:', linecount);
  writeln('Ms per Bar:', (performance*1000):6:3);
end;



var test, mode:word;
begin
 clrscr;
 mode := 0;
 if ParamCount > 0 then begin
    if ParamStr(1) = 'VGA' then begin
         writeln('Using VGA driver');
         mode := 1;
    end else begin
         writeln('Parameter not recognized.');
         halt(1);
    end;
 end;

 repeat
  writeln;
  writeln('Choose Test');
  writeln(' 0 ... Color Bar');
  writeln(' 1 ... Cube');
  writeln(' 2 ... fill Bar Test');
  writeln(' 9 ... Quit');
  write('Chose:');
  readln(test);
  if test < 3 then init(mode);
  if test = 0 then begin
   colorBarTest;
  end else if test = 1 then begin
   cube;
  end else if test = 2 then begin
   fillbartest;
  end;
 until test = 9
end.