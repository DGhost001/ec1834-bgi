program Modes;
{ MODES [F] [C]: counts the mode switches of InitGraph.
  F: fakes the name of VE89.SYS. C: this program holds INT 10h itself }
uses Dos, Graph;
type Five = array[0..4] of Byte;
var f: Text; n, gd, gm: Integer; old: Pointer; seen, t: String;
  fake: array[0..4095] of Byte; orig, jump: Five; code: ^Five; patch: Boolean;
procedure H(Flags, CS, IP, AX, BX, CX, DX, SI, DI, DS, ES, BP: Word); interrupt;
var r: Registers;
begin
  if Hi(AX) = 0 then begin Inc(n); seen := seen + ' ' + Chr(48 + Lo(AX) mod 10); end;
  r.AX := AX; r.BX := BX; r.CX := CX; r.DX := DX; r.SI := SI; r.DI := DI; r.DS := DS; r.ES := ES; r.BP := BP;
  if patch then code^ := orig;
  Intr($60, r);
  if patch then code^ := jump;
  AX := r.AX; BX := r.BX; CX := r.CX; DX := r.DX; SI := r.SI; DI := r.DI; DS := r.DS; ES := r.ES; BP := r.BP;
end;
begin
  n := 0; seen := '';
  t := ParamStr(1);
  if t = 'F' then
  begin
    Move(Mem[$F000:$D206], fake[16], 4000);
    t := 'Eube'; Move(t[1], fake[4], 4);
    MemW[0:$74] := Ofs(fake) + 16; MemW[0:$76] := Seg(fake);
  end;
  GetIntVec($10, old); SetIntVec($60, old);
  code := old;
  patch := (ParamStr(1) <> 'C') and (Seg(code^) < $A000);
  if patch then
  begin
    orig := code^;
    jump[0] := $EA; MemW[Seg(jump):Ofs(jump) + 1] := Ofs(H); MemW[Seg(jump):Ofs(jump) + 3] := Seg(H);
    code^ := jump;
  end
  else SetIntVec($10, @H);
  gd := InstallUserDriver('EC1834', nil); gm := 0;
  InitGraph(gd, gm, '');
  gd := GraphResult;
  if patch then code^ := orig else SetIntVec($10, old);
  Str(gd, t);
  Assign(f, 'MODES.LOG'); Rewrite(f);
  WriteLn(f, ParamStr(1), ' result ', t, ', switches ', n, ':', seen, ', BIOS mode ', Mem[$40:$49]);
  Close(f);
  if gd = 0 then CloseGraph;
end.
