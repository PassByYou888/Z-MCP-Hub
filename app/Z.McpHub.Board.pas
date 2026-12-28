{ Z-MCP Hub - runtime presentation board (Z.DrawEngine custom view) }

unit Z.McpHub.Board;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Math,
  Z.Core, Z.Geometry2D, Z.DrawEngine,
  Z.DrawEngine.UI.Types, Z.DrawEngine.UI.Theme, Z.DrawEngine.UI.Core,
  LazUTF8, Z.McpHub.Types;

type
  TMHServerSnap = class
  public
    Id, Name, Desc, Transport, Source, Risk, Health, HealthError: string;
    LastChecked, Version, Protocol, ServerName, Wired, Endpoint: string;
    Enabled: Boolean;
    TimeoutSec, HealthMs, ToolCount: Integer;
    History: array of Integer;
    procedure AddHistory(ms: Integer);
    function LastHistory: Integer;
  end;

  TMHMonSample = record
    Tick: Integer;
    At: TDateTime;
    Total, OkCount, FailCount, AvgMs, MaxMs, Tools: Integer;
    RoundMs: Int64;
    Success: Boolean;
  end;

  TMHEvent = record
    At: TDateTime;
    Kind: string;
    Text: string;
  end;

  TMHPalette = record
    Dark: Boolean;
    Bg, Card, CardAlt, CardSel, Border, BorderStrong: TDEColor;
    TextPrimary, TextSecondary, TextMuted: TDEColor;
    Accent, AccentSoft, AccentLine: TDEColor;
    Ok, OkSoft, Fail, FailSoft, Warn, WarnSoft: TDEColor;
    Grid, PlotBg, SparkBg: TDEColor;
  end;

  TZMcpHubBoard = class(TUIView)
  private
    FSnaps: TList;
    FSamples: array of TMHMonSample;
    FEvents: array of TMHEvent;
    FSelectedId: string;
    FCardRects: array of TUIRect;
    FCardIds: array of string;
    function GetSnapCount: Integer;
    function GetSnap(Index: Integer): TMHServerSnap;
    function GetSampleCount: Integer;
    function GetSample(Index: Integer): TMHMonSample;
    function GetEventCount: Integer;
    function GetEvent(Index: Integer): TMHEvent;
    function Palette: TMHPalette;
    function Ellipsize(const s: string; maxPx, size: TDEFloat): string;
    procedure DrawHeader(D: TDrawEngine; W, H: TDEFloat; const P: TMHPalette);
    procedure DrawKpis(D: TDrawEngine; W: TDEFloat; const P: TMHPalette);
    procedure DrawServiceMatrix(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
    procedure DrawHealthDonut(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
    procedure DrawLatencyChart(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
    procedure DrawSelectedDetail(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
    procedure DrawEvents(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
    function HealthColor(const health: string; const P: TMHPalette): TDEColor;
    function HealthText(const health: string): string;
  protected
    procedure DoPaint(D: TDrawEngine); override;
    procedure DoMouseDown(const P: TUIPointerEvent; var Handled: Boolean); override;
  public
    Dark: Boolean;
    MonitorState: Integer; { 0 stopped, 1 running, 2 scanning }
    ScanIndex, ScanTotal: Integer;
    ScanCurrent: string;
    StartedAt, LastRoundAt, NextRoundAt: TDateTime;
    IntervalSec, Rounds: Integer;
    LastRoundMs: Int64;
    constructor Create; override;
    destructor Destroy; override;
    procedure ClearData;
    procedure RebuildSnaps(Servers: TList);
    procedure UpdateSnapFrom(Index: Integer; e: TMCPServerEntry);
    procedure SelectId(const id: string);
    function SelectedSnap: TMHServerSnap;
    procedure AddSample(const s: TMHMonSample);
    procedure AddEvent(const kind, text: string; at: TDateTime);
    procedure TrimEvents(maxCount: Integer);
    property SnapCount: Integer read GetSnapCount;
    property Snaps[Index: Integer]: TMHServerSnap read GetSnap;
    property SampleCount: Integer read GetSampleCount;
    property Samples[Index: Integer]: TMHMonSample read GetSample;
    property EventCount: Integer read GetEventCount;
    property Events[Index: Integer]: TMHEvent read GetEvent;
    property SelectedId: string read FSelectedId;
  end;

function BoardC(R, G, B: Byte; A: TDEFloat = 1.0): TDEColor;

implementation

function BoardC(R, G, B: Byte; A: TDEFloat): TDEColor;
begin
  Result := DEColor(R / 255.0, G / 255.0, B / 255.0, A);
end;

{ ---------------- TMHServerSnap ---------------- }

procedure TMHServerSnap.AddHistory(ms: Integer);
var
  i, n: Integer;
begin
  n := Length(History);
  if n >= 24 then
    begin
      for i := 1 to n - 1 do History[i - 1] := History[i];
      History[n - 1] := ms;
    end
  else
    begin
      SetLength(History, n + 1);
      History[n] := ms;
    end;
end;

function TMHServerSnap.LastHistory: Integer;
begin
  if Length(History) = 0 then Result := 0
  else Result := History[High(History)];
end;

{ ---------------- helpers ---------------- }

procedure AddPolyPt(var arr: TArrayVec2; var n: Integer; x, y: TDEFloat);
begin
  if n >= Length(arr) then SetLength(arr, n + 32);
  arr[n] := Vec2(x, y);
  Inc(n);
end;

procedure FillRoundRect(D: TDrawEngine; const R: TDERect; rad: TDEFloat; color: TDEColor);
var
  pts: TArrayVec2;
  n, i: Integer;
  x1, y1, x2, y2, cx, cy, a: TDEFloat;
const
  STEPS = 8;
begin
  x1 := R[0, 0]; y1 := R[0, 1]; x2 := R[1, 0]; y2 := R[1, 1];
  if (x2 <= x1) or (y2 <= y1) then Exit;
  if rad > (x2 - x1) * 0.5 then rad := (x2 - x1) * 0.5;
  if rad > (y2 - y1) * 0.5 then rad := (y2 - y1) * 0.5;
  n := 0;
  SetLength(pts, 40);
  { top-left: pi .. 1.5pi }
  cx := x1 + rad; cy := y1 + rad;
  for i := 0 to STEPS do
    begin
      a := Pi + (Pi * 0.5) * i / STEPS;
      AddPolyPt(pts, n, cx + Cos(a) * rad, cy + Sin(a) * rad);
    end;
  { top-right: 1.5pi .. 2pi }
  cx := x2 - rad; cy := y1 + rad;
  for i := 0 to STEPS do
    begin
      a := Pi * 1.5 + (Pi * 0.5) * i / STEPS;
      AddPolyPt(pts, n, cx + Cos(a) * rad, cy + Sin(a) * rad);
    end;
  { bottom-right: 0 .. 0.5pi }
  cx := x2 - rad; cy := y2 - rad;
  for i := 0 to STEPS do
    begin
      a := (Pi * 0.5) * i / STEPS;
      AddPolyPt(pts, n, cx + Cos(a) * rad, cy + Sin(a) * rad);
    end;
  { bottom-left: 0.5pi .. pi }
  cx := x1 + rad; cy := y2 - rad;
  for i := 0 to STEPS do
    begin
      a := Pi * 0.5 + (Pi * 0.5) * i / STEPS;
      AddPolyPt(pts, n, cx + Cos(a) * rad, cy + Sin(a) * rad);
    end;
  SetLength(pts, n);
  D.FillPolygon(pts, color);
end;

procedure StrokeRoundRect(D: TDrawEngine; const R: TDERect; rad: TDEFloat; color: TDEColor; width: TDEFloat);
var
  pts: TArrayVec2;
  n, i: Integer;
  x1, y1, x2, y2, cx, cy, a: TDEFloat;
const
  STEPS = 8;
begin
  x1 := R[0, 0]; y1 := R[0, 1]; x2 := R[1, 0]; y2 := R[1, 1];
  if (x2 <= x1) or (y2 <= y1) then Exit;
  if rad > (x2 - x1) * 0.5 then rad := (x2 - x1) * 0.5;
  if rad > (y2 - y1) * 0.5 then rad := (y2 - y1) * 0.5;
  n := 0;
  SetLength(pts, 40);
  cx := x1 + rad; cy := y1 + rad;
  for i := 0 to STEPS do
    begin
      a := Pi + (Pi * 0.5) * i / STEPS;
      AddPolyPt(pts, n, cx + Cos(a) * rad, cy + Sin(a) * rad);
    end;
  cx := x2 - rad; cy := y1 + rad;
  for i := 0 to STEPS do
    begin
      a := Pi * 1.5 + (Pi * 0.5) * i / STEPS;
      AddPolyPt(pts, n, cx + Cos(a) * rad, cy + Sin(a) * rad);
    end;
  cx := x2 - rad; cy := y2 - rad;
  for i := 0 to STEPS do
    begin
      a := (Pi * 0.5) * i / STEPS;
      AddPolyPt(pts, n, cx + Cos(a) * rad, cy + Sin(a) * rad);
    end;
  cx := x1 + rad; cy := y2 - rad;
  for i := 0 to STEPS do
    begin
      a := Pi * 0.5 + (Pi * 0.5) * i / STEPS;
      AddPolyPt(pts, n, cx + Cos(a) * rad, cy + Sin(a) * rad);
    end;
  SetLength(pts, n);
  D.DrawArrayLine(pts, True, color, width);
end;

procedure CardBox(D: TDrawEngine; const R: TDERect; const P: TMHPalette; selected: Boolean = False; radius: TDEFloat = 12);
begin
  if selected then
    FillRoundRect(D, R, radius, P.CardSel)
  else
    FillRoundRect(D, R, radius, P.Card);
  if selected then
    StrokeRoundRect(D, R, radius, P.AccentLine, 2)
  else
    StrokeRoundRect(D, R, radius, P.Border, 1);
end;

function R2(x1, y1, x2, y2: TDEFloat): TDERect;
begin
  Result := RectV2(x1, y1, x2, y2);
end;

{ ---------------- TZMcpHubBoard ---------------- }

constructor TZMcpHubBoard.Create;
begin
  inherited Create;
  FSnaps := TList.Create;
  MonitorState := 0;
  IntervalSec := 30;
  Rounds := 0;
  ScanTotal := 0;
end;

destructor TZMcpHubBoard.Destroy;
begin
  ClearData;
  FSnaps.Free;
  inherited Destroy;
end;

procedure TZMcpHubBoard.ClearData;
var
  i: Integer;
begin
  for i := 0 to FSnaps.Count - 1 do TObject(FSnaps[i]).Free;
  FSnaps.Clear;
  SetLength(FSamples, 0);
  SetLength(FEvents, 0);
  SetLength(FCardRects, 0);
  SetLength(FCardIds, 0);
  FSelectedId := '';
  Rounds := 0;
  LastRoundAt := 0;
  NextRoundAt := 0;
  StartedAt := 0;
end;

procedure TZMcpHubBoard.RebuildSnaps(Servers: TList);
var
  i, j, n: Integer;
  e: TMCPServerEntry;
  s, old: TMHServerSnap;
  olds: TList;
begin
  { Preserve latency history for ids that still exist }
  olds := TList.Create;
  try
    for i := 0 to FSnaps.Count - 1 do olds.Add(FSnaps[i]);
    FSnaps.Clear;
    if Servers <> nil then
      for i := 0 to Servers.Count - 1 do
        begin
          e := TMCPServerEntry(Servers[i]);
          s := TMHServerSnap.Create;
          s.Id := e.Id;
          s.Name := e.Name;
          s.Desc := e.Description;
          s.Transport := e.Transport;
          s.Source := e.Source;
          s.Risk := e.Risk;
          s.Health := e.Health;
          s.HealthMs := e.HealthMs;
          s.HealthError := e.HealthError;
          s.LastChecked := e.LastChecked;
          s.Version := e.ServerVersion;
          s.Protocol := e.ProtocolVersion;
          s.ServerName := e.ServerName;
          s.Wired := e.WiredClients;
          s.Enabled := e.Enabled;
          s.TimeoutSec := e.TimeoutSec;
          s.ToolCount := e.ToolCount;
          if e.Transport = 'stdio' then s.Endpoint := e.CommandForDisplay
          else s.Endpoint := e.Url;
          for j := 0 to olds.Count - 1 do
            begin
              old := TMHServerSnap(olds[j]);
              if old.Id = s.Id then
                begin
                  s.History := Copy(old.History);
                  Break;
                end;
            end;
          FSnaps.Add(s);
        end;
  finally
    for i := 0 to olds.Count - 1 do TObject(olds[i]).Free;
    olds.Free;
  end;
  n := FSnaps.Count;
  if (FSelectedId = '') and (n > 0) then FSelectedId := TMHServerSnap(FSnaps[0]).Id;
  if (FSelectedId <> '') then
    begin
      j := 0;
      for i := 0 to n - 1 do
        if TMHServerSnap(FSnaps[i]).Id = FSelectedId then j := 1;
      if j = 0 then
        if n > 0 then FSelectedId := TMHServerSnap(FSnaps[0]).Id else FSelectedId := '';
    end;
end;

procedure TZMcpHubBoard.UpdateSnapFrom(Index: Integer; e: TMCPServerEntry);
var
  s: TMHServerSnap;
begin
  if (Index < 0) or (Index >= FSnaps.Count) or (e = nil) then Exit;
  s := TMHServerSnap(FSnaps[Index]);
  s.Name := e.Name;
  s.Desc := e.Description;
  s.Transport := e.Transport;
  s.Source := e.Source;
  s.Risk := e.Risk;
  s.Health := e.Health;
  s.HealthMs := e.HealthMs;
  s.HealthError := e.HealthError;
  s.LastChecked := e.LastChecked;
  s.Version := e.ServerVersion;
  s.Protocol := e.ProtocolVersion;
  s.ServerName := e.ServerName;
  s.Wired := e.WiredClients;
  s.Enabled := e.Enabled;
  s.TimeoutSec := e.TimeoutSec;
  s.ToolCount := e.ToolCount;
  if e.Transport = 'stdio' then s.Endpoint := e.CommandForDisplay
  else s.Endpoint := e.Url;
  s.AddHistory(e.HealthMs);
end;

procedure TZMcpHubBoard.SelectId(const id: string);
begin
  FSelectedId := id;
  Repaint;
end;

function TZMcpHubBoard.SelectedSnap: TMHServerSnap;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FSnaps.Count - 1 do
    if TMHServerSnap(FSnaps[i]).Id = FSelectedId then Exit(TMHServerSnap(FSnaps[i]));
end;

procedure TZMcpHubBoard.AddSample(const s: TMHMonSample);
var
  n: Integer;
begin
  n := Length(FSamples);
  if n >= 48 then
    begin
      Move(FSamples[1], FSamples[0], (n - 1) * SizeOf(TMHMonSample));
      FSamples[n - 1] := s;
    end
  else
    begin
      SetLength(FSamples, n + 1);
      FSamples[n] := s;
    end;
end;

procedure TZMcpHubBoard.AddEvent(const kind, text: string; at: TDateTime);
var
  n: Integer;
begin
  n := Length(FEvents);
  SetLength(FEvents, n + 1);
  FEvents[n].At := at;
  FEvents[n].Kind := kind;
  FEvents[n].Text := text;
  TrimEvents(40);
end;

procedure TZMcpHubBoard.TrimEvents(maxCount: Integer);
var
  n, i, cut: Integer;
begin
  n := Length(FEvents);
  if n <= maxCount then Exit;
  cut := n - maxCount;
  for i := cut to n - 1 do
    FEvents[i - cut] := FEvents[i];
  SetLength(FEvents, maxCount);
end;

function TZMcpHubBoard.GetSnapCount: Integer;
begin
  Result := FSnaps.Count;
end;

function TZMcpHubBoard.GetSnap(Index: Integer): TMHServerSnap;
begin
  Result := TMHServerSnap(FSnaps[Index]);
end;

function TZMcpHubBoard.GetSampleCount: Integer;
begin
  Result := Length(FSamples);
end;

function TZMcpHubBoard.GetSample(Index: Integer): TMHMonSample;
begin
  Result := FSamples[Index];
end;

function TZMcpHubBoard.GetEventCount: Integer;
begin
  Result := Length(FEvents);
end;

function TZMcpHubBoard.GetEvent(Index: Integer): TMHEvent;
begin
  Result := FEvents[Index];
end;

function TZMcpHubBoard.Palette: TMHPalette;
begin
  Result.Dark := Dark;
  if Dark then
    begin
      Result.Bg := BoardC(8, 11, 18);
      Result.Card := BoardC(13, 21, 36);
      Result.CardAlt := BoardC(17, 27, 45);
      Result.CardSel := BoardC(17, 32, 54);
      Result.Border := BoardC(34, 52, 76);
      Result.BorderStrong := BoardC(56, 80, 110);
      Result.TextPrimary := BoardC(233, 240, 250);
      Result.TextSecondary := BoardC(158, 176, 200);
      Result.TextMuted := BoardC(108, 128, 154);
      Result.Accent := BoardC(77, 216, 255);
      Result.AccentSoft := BoardC(16, 46, 64);
      Result.AccentLine := BoardC(77, 216, 255);
      Result.Ok := BoardC(79, 224, 141);
      Result.OkSoft := BoardC(16, 54, 38);
      Result.Fail := BoardC(255, 93, 115);
      Result.FailSoft := BoardC(66, 24, 35);
      Result.Warn := BoardC(255, 184, 77);
      Result.WarnSoft := BoardC(62, 46, 18);
      Result.Grid := BoardC(26, 40, 60);
      Result.PlotBg := BoardC(10, 16, 28);
      Result.SparkBg := BoardC(16, 26, 42);
    end
  else
    begin
      Result.Bg := BoardC(243, 245, 251);
      Result.Card := BoardC(255, 255, 255);
      Result.CardAlt := BoardC(248, 250, 252);
      Result.CardSel := BoardC(238, 242, 255);
      Result.Border := BoardC(221, 228, 240);
      Result.BorderStrong := BoardC(199, 210, 229);
      Result.TextPrimary := BoardC(15, 23, 42);
      Result.TextSecondary := BoardC(71, 85, 105);
      Result.TextMuted := BoardC(82, 96, 120);
      Result.Accent := BoardC(67, 56, 202);
      Result.AccentSoft := BoardC(224, 231, 255);
      Result.AccentLine := BoardC(67, 56, 202);
      Result.Ok := BoardC(21, 128, 61);
      Result.OkSoft := BoardC(220, 252, 231);
      Result.Fail := BoardC(190, 18, 60);
      Result.FailSoft := BoardC(255, 228, 230);
      Result.Warn := BoardC(180, 83, 9);
      Result.WarnSoft := BoardC(254, 243, 199);
      Result.Grid := BoardC(226, 232, 240);
      Result.PlotBg := BoardC(248, 250, 252);
      Result.SparkBg := BoardC(248, 250, 252);
    end;
end;

function TZMcpHubBoard.Ellipsize(const s: string; maxPx, size: TDEFloat): string;
var
  i, n, w: Integer;
  ch: string;
  total: TDEFloat;
begin
  Result := s;
  if (s = '') or (maxPx <= 0) then Exit;
  n := UTF8Length(s);
  total := 0;
  for i := 1 to n do
    begin
      ch := UTF8Copy(s, i, 1);
      if Ord(ch[1]) >= 128 then w := Round(size * 1.02)
      else w := Round(size * 0.72);
      total := total + w;
    end;
  if total <= maxPx then Exit;
  total := 0;
  for i := 1 to n do
    begin
      ch := UTF8Copy(s, i, 1);
      if Ord(ch[1]) >= 128 then w := Round(size * 1.02)
      else w := Round(size * 0.72);
      if total + w + size > maxPx then Break;
      total := total + w;
      Result := UTF8Copy(s, 1, i);
    end;
  if i <= n then Result := Result + #$E2#$80#$A6; { ellipsis }
end;

function TZMcpHubBoard.HealthColor(const health: string; const P: TMHPalette): TDEColor;
begin
  if health = 'ok' then Result := P.Ok
  else if health = 'fail' then Result := P.Fail
  else Result := P.TextMuted;
end;

function TZMcpHubBoard.HealthText(const health: string): string;
begin
  if health = 'ok' then Result := '正常'
  else if health = 'fail' then Result := '异常'
  else Result := '待检查';
end;

procedure TZMcpHubBoard.DrawHeader(D: TDrawEngine; W, H: TDEFloat; const P: TMHPalette);
var
  i, okN, failN, total: Integer;
  s: TMHServerSnap;
  runText, pillText: string;
  pillW, x, y: TDEFloat;
  pillBg, pillFg: TDEColor;
  secs: Int64;
  metaRight: TDEFloat;
  rr: TDERect;
begin
  total := FSnaps.Count;
  okN := 0; failN := 0;
  for i := 0 to total - 1 do
    begin
      s := TMHServerSnap(FSnaps[i]);
      if s.Health = 'ok' then Inc(okN)
      else if s.Health = 'fail' then Inc(failN);
    end;

  { brand mark }
  rr := R2(24, 10, 58, 44);
  FillRoundRect(D, rr, 9, P.Accent);
  D.DrawText('Z', 19, R2(24, 10, 58, 44), P.Card, True);
  D.DrawText('Z-MCP Hub · 运行呈现中心', 18.5, R2(70, 3, 640, 32), P.TextPrimary, False);
  D.DrawText('MCP 服务运行监视 / 实时巡检 / 健康与延迟态势', 9.2, R2(71, 38, 640, 54), P.TextSecondary, False);

  { live clock right }
  D.DrawText(FormatDateTime('hh:nn:ss', Now), 20, R2(W - 210, 2, W - 24, 33), P.TextPrimary, False);
  D.DrawText(FormatDateTime('yyyy-mm-dd dddd', Now), 8.8, R2(W - 210, 38, W - 24, 53), P.TextSecondary, False);

  { status toolbar strip y=70..108 }
  y := 70;
  { status pill }
  if MonitorState = 2 then
    begin
      pillText := Format('巡检中 %d/%d · %s', [ScanIndex, ScanTotal, ScanCurrent]);
      pillBg := P.AccentSoft; pillFg := P.Accent;
    end
  else if MonitorState = 1 then
    begin
      pillText := '监测中 · 在线 ' + IntToStr(okN) + '/' + IntToStr(total);
      pillBg := P.OkSoft; pillFg := P.Ok;
    end
  else
    begin
      pillText := '监测已停止';
      pillBg := P.WarnSoft; pillFg := P.Warn;
    end;
  pillW := Min(300.0, 74.0 + UTF8Length(pillText) * 11.0);
  rr := R2(24, y, 24 + pillW, y + 32);
  FillRoundRect(D, rr, 16, pillBg);
  StrokeRoundRect(D, rr, 16, pillFg, 1);
  D.FillEllipse(Vec2(24 + 16, y + 16), 4, pillFg);
  D.DrawText(Ellipsize(pillText, pillW - 44, 10.5), 10.5, R2(24 + 28, y + 6, 24 + pillW - 10, y + 28), pillFg, False);

  { runtime + round metadata }
  if StartedAt > 0 then
    begin
      secs := Round((Now - StartedAt) * 86400);
      if secs < 0 then secs := 0;
      runText := Format('运行 %s · 第 %d 轮', [FormatDateTime('hh:nn:ss', secs / 86400), Rounds]);
    end
  else
    runText := '尚未开始监测';
  D.DrawText(runText, 10.5, R2(24 + pillW + 16, y + 1, 24 + pillW + 360, y + 16), P.TextSecondary, False);

  if LastRoundAt > 0 then
    runText := '最后巡检 ' + FormatDateTime('hh:nn:ss', LastRoundAt) + ' · ' + Format('耗时 %.1f 秒', [LastRoundMs / 1000.0])
  else
    runText := '尚未完成首轮巡检';
  if (MonitorState = 1) and (NextRoundAt > 0) then
    begin
      secs := Round((NextRoundAt - Now) * 86400);
      if secs < 0 then secs := 0;
      runText := runText + Format(' · 下次 %d 秒后', [secs]);
    end;
  metaRight := Min(W - 584, 24 + pillW + 400);
  if metaRight > 24 + pillW + 140 then
    D.DrawText(Ellipsize(runText, metaRight - (24 + pillW + 16), 9.5), 9.5,
      R2(24 + pillW + 16, y + 18, metaRight, y + 33), P.TextMuted, False);

  D.DrawLine(Vec2(24, 110), Vec2(W - 24, 110), P.Border, 1);
end;

procedure TZMcpHubBoard.DrawKpis(D: TDrawEngine; W: TDEFloat; const P: TMHPalette);
var
  i, sampleN, tmpOk, total, okN, failN, unknownN, tools, avgMs, maxMs, okPct: Integer;
  s: TMHServerSnap;
  sumMs: Int64;
  x, y, cw, gap: TDEFloat;
  rr: TDERect;
  labels, vals, subs: array[0..5] of string;
  valColors: array[0..5] of TDEColor;
  secs: Int64;

const
  ACCENTS: array[0..5] of Integer = (0, 1, 2, 3, 4, 5); { 0 ok, 1 fail, 2 accent, 3 accent, 4 ok, 5 warn }
begin
  total := FSnaps.Count;
  okN := 0; failN := 0; unknownN := 0; tools := 0; sumMs := 0; maxMs := 0;
  for i := 0 to total - 1 do
    begin
      s := TMHServerSnap(FSnaps[i]);
      if s.Health = 'ok' then Inc(okN)
      else if s.Health = 'fail' then Inc(failN)
      else Inc(unknownN);
      tools := tools + s.ToolCount;
      if s.Health = 'ok' then
        begin
          sumMs := sumMs + s.HealthMs;
          if s.HealthMs > maxMs then maxMs := s.HealthMs;
        end;
    end;
  if okN > 0 then avgMs := Round(sumMs / okN) else avgMs := 0;

  sampleN := Length(FSamples);
  if sampleN = 0 then
    begin
      labels[4] := '巡检成功率'; vals[4] := '—'; subs[4] := '尚未完成巡检'; valColors[4] := P.TextMuted;
    end
  else
    begin
      tmpOk := 0;
      for i := 0 to sampleN - 1 do
        if FSamples[i].Success then Inc(tmpOk);
      okPct := Round(tmpOk * 100.0 / sampleN);
      labels[4] := '巡检成功率'; vals[4] := Format('%d%%', [okPct]);
      subs[4] := Format('累计 %d 轮 · 本轮 %.1f 秒', [Rounds, LastRoundMs / 1000.0]);
      if okPct >= 95 then valColors[4] := P.Ok
      else if okPct >= 60 then valColors[4] := P.Warn
      else valColors[4] := P.Fail;
    end;

  labels[0] := '在线服务'; vals[0] := Format('%d / %d', [okN, total]); subs[0] := '正常响应';
  if failN > 0 then subs[0] := Format('%d 个正常 · %d 个异常', [okN, failN]);
  valColors[0] := P.Ok;

  labels[1] := '异常服务'; vals[1] := IntToStr(failN);
  if unknownN > 0 then subs[1] := Format('待检查 %d 个', [unknownN]) else subs[1] := '无待检查项';
  if failN > 0 then valColors[1] := P.Fail else valColors[1] := P.TextMuted;

  labels[2] := '平均延迟'; vals[2] := Format('%d ms', [avgMs]); subs[2] := Format('最大 %d ms', [maxMs]);
  valColors[2] := P.Accent;

  labels[3] := '工具总数'; vals[3] := IntToStr(tools);
  subs[3] := Format('MCP %s · %s', [MCPHUB_PROTOCOL, '工具清单']);
  valColors[3] := P.Accent;

  labels[5] := '运行时长'; 
  if StartedAt > 0 then
    begin
      secs := Round((Now - StartedAt) * 86400);
      if secs < 0 then secs := 0;
      vals[5] := Format('%s', [FormatDateTime('hh:nn:ss', secs / 86400)]);
    end
  else vals[5] := '--:--:--';
  subs[5] := Format('每 %d 秒巡检一次', [IntervalSec]);
  valColors[5] := P.Warn;

  y := 120; cw := (W - 48 - 5 * 10) / 6; gap := 10;
  for i := 0 to 5 do
    begin
      x := 24 + i * (cw + gap);
      rr := R2(x, y, x + cw, y + 92);
      CardBox(D, rr, P, False, 12);
      { accent top line }
      D.FillBox(R2(x + 14, y + 1, x + 46, y + 4), valColors[i]);
      D.DrawText(labels[i], 9.2, R2(x + 14, y + 9, x + cw - 12, y + 23), P.TextMuted, False);
      D.DrawText(vals[i], 19.5, R2(x + 14, y + 24, x + cw - 12, y + 55), valColors[i], False);
      D.DrawText(Ellipsize(subs[i], cw - 26, 8.8), 8.8, R2(x + 14, y + 64, x + cw - 12, y + 82), P.TextSecondary, False);
    end;
end;

procedure TZMcpHubBoard.DrawServiceMatrix(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
var
  x1, y1, x2, y2, cx, cy, cw, ch, gap, sx, sy, px, py, maxMs, pw, ph: TDEFloat;
  i, n, cols, rows, col, row, idx, hi, msVal, hcnt: Integer;
  s: TMHServerSnap;
  rr, tr, sr: TDERect;
  pts: TArrayVec2;
  dotC: TDEColor;
  nameS, metaS, msS: string;
  sw: Integer;
begin
  x1 := R[0, 0]; y1 := R[0, 1]; x2 := R[1, 0]; y2 := R[1, 1];
  CardBox(D, R, P, False, 14);
  D.DrawText('服务运行矩阵', 14, R2(x1 + 18, y1 + 12, x1 + 280, y1 + 34), P.TextPrimary, False);
  D.DrawText(Format('%d 个 MCP 服务 · 点击卡片查看详情', [FSnaps.Count]), 9.5, R2(x1 + 150, y1 + 16, x2 - 18, y1 + 32), P.TextMuted, False);
  { legend at top right }
  cx := x2 - 18;
  D.DrawText('正常', 9, R2(cx - 38, y1 + 14, cx, y1 + 28), P.TextSecondary, False);
  D.FillEllipse(Vec2(cx - 46, y1 + 21), 4, P.Ok);
  D.DrawText('异常', 9, R2(cx - 96, y1 + 14, cx - 50, y1 + 28), P.TextSecondary, False);
  D.FillEllipse(Vec2(cx - 104, y1 + 21), 4, P.Fail);
  D.DrawText('待查', 9, R2(cx - 154, y1 + 14, cx - 108, y1 + 28), P.TextSecondary, False);
  D.FillEllipse(Vec2(cx - 162, y1 + 21), 4, P.TextMuted);

  n := FSnaps.Count;
  SetLength(FCardRects, n);
  SetLength(FCardIds, n);
  if n = 0 then
    begin
      D.DrawText('尚未发现 MCP 服务 · 请点击“设置 → 高级工作台 → 重新发现”', 11, R2(x1 + 18, y1 + 80, x2 - 18, y1 + 110), P.TextMuted, False);
      Exit;
    end;
  cols := 3;
  if (x2 - x1) < 520 then cols := 2;
  rows := (n + cols - 1) div cols;
  gap := 10;
  sx := x1 + 16; sy := y1 + 46;
  cw := (x2 - sx - 16 - (cols - 1) * gap) / cols;
  ch := (y2 - sy - 14 - (rows - 1) * gap) / rows;
  if ch > 128 then ch := 128;
  for i := 0 to n - 1 do
    begin
      col := i mod cols;
      row := i div cols;
      cx := sx + col * (cw + gap);
      cy := sy + row * (ch + gap);
      rr := R2(cx, cy, cx + cw, cy + ch);
      FCardRects[i] := rr;
      FCardIds[i] := TMHServerSnap(FSnaps[i]).Id;
      s := TMHServerSnap(FSnaps[i]);
      CardBox(D, rr, P, s.Id = FSelectedId, 10);
      dotC := HealthColor(s.Health, P);
      D.FillEllipse(Vec2(cx + 16, cy + 19), 5, dotC);
      nameS := Ellipsize(s.Name, cw - 130, 10);
      D.DrawText(nameS, 10, R2(cx + 28, cy + 9, cx + cw - 92, cy + 29), P.TextPrimary, False);
      if s.HealthMs > 0 then msS := Format('%d ms', [s.HealthMs]) else msS := '— ms';
      D.DrawText_R(msS, 9.5, R2(cx + cw - 84, cy + 9, cx + cw - 12, cy + 28), dotC, False);
      metaS := Format('%s · %s · %d 工具', [s.Transport, s.Source, s.ToolCount]);
      D.DrawText(Ellipsize(metaS, cw - 24, 8.6), 8.6, R2(cx + 14, cy + 30, cx + cw - 10, cy + 45), P.TextSecondary, False);

      { sparkline area }
      sr := R2(cx + 12, cy + 50, cx + cw - 12, cy + ch - 10);
      if sr[1, 1] > sr[0, 1] + 12 then
        begin
          FillRoundRect(D, sr, 6, P.SparkBg);
          hcnt := Length(s.History);
          if hcnt >= 1 then
            begin
              maxMs := 1;
              for hi := 0 to hcnt - 1 do
                if s.History[hi] > maxMs then maxMs := s.History[hi];
              pw := sr[1, 0] - sr[0, 0] - 12;
              ph := sr[1, 1] - sr[0, 1] - 10;
              px := sr[0, 0] + 6;
              py := sr[1, 1] - 5;
              SetLength(pts, hcnt);
              for hi := 0 to hcnt - 1 do
                begin
                  if hcnt = 1 then
                    pts[hi] := Vec2(px + pw, py - ph * s.History[hi] / maxMs)
                  else
                    pts[hi] := Vec2(px + pw * hi / (hcnt - 1),
                      py - ph * s.History[hi] / maxMs);
                end;
              if hcnt >= 2 then
                D.DrawArrayLine(pts, False, P.AccentLine, 1.6);
              D.FillEllipse(pts[hcnt - 1], 2.8, P.AccentLine);
            end
          else
            D.DrawText('等待首次巡检…', 8, R2(sr[0, 0] + 8, sr[0, 1] + 4, sr[1, 0] - 6, sr[1, 1] - 3), P.TextMuted, False);
        end;
    end;
end;

procedure TZMcpHubBoard.DrawHealthDonut(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
var
  x1, y1, x2, y2, cx, cy, radOut, radIn, a, a0, a1, mid: TDEFloat;
  i, j, okN, failN, unkN, total, segs, gi, n0, n1: Integer;
  s: TMHServerSnap;
  quad: TArrayVec2;
  ang, st: TDEFloat;
  k: Integer;
  cat: array of Integer;
  col: TDEColor;
  sliceStart: TDEFloat;
  procedure QuadFill(aStart, aEnd: TDEFloat; C: TDEColor);
  var
    q: TArrayVec2;
    aa0, aa1, aa2, aa3: TDEFloat;
  begin
    aa0 := aStart; aa1 := aEnd; aa2 := aEnd; aa3 := aStart;
    SetLength(q, 4);
    q[0] := Vec2(cx + Cos(aa0) * radOut, cy + Sin(aa0) * radOut);
    q[1] := Vec2(cx + Cos(aa1) * radOut, cy + Sin(aa1) * radOut);
    q[2] := Vec2(cx + Cos(aa2) * radIn, cy + Sin(aa2) * radIn);
    q[3] := Vec2(cx + Cos(aa3) * radIn, cy + Sin(aa3) * radIn);
    D.FillPolygon(q, C);
  end;
begin
  x1 := R[0, 0]; y1 := R[0, 1]; x2 := R[1, 0]; y2 := R[1, 1];
  CardBox(D, R, P, False, 14);
  D.DrawText('健康分布', 13, R2(x1 + 16, y1 + 12, x2 - 12, y1 + 32), P.TextPrimary, False);

  total := FSnaps.Count;
  okN := 0; failN := 0; unkN := 0;
  for i := 0 to total - 1 do
    begin
      s := TMHServerSnap(FSnaps[i]);
      if s.Health = 'ok' then Inc(okN)
      else if s.Health = 'fail' then Inc(failN)
      else Inc(unkN);
    end;
  mid := (y1 + 38 + y2 - 10) * 0.5;
  radOut := Min(42.0, (y2 - y1 - 58) * 0.5);
  if radOut < 24 then radOut := 24;
  radIn := radOut * 0.68;
  cx := x1 + 14 + radOut;
  cy := mid;

  segs := 72;
  { background ring }
  for gi := 0 to segs - 1 do
    QuadFill(gi * 2 * Pi / segs, (gi + 1) * 2 * Pi / segs, P.Grid);

  if total > 0 then
    begin
      SetLength(cat, total);
      for i := 0 to total - 1 do
        begin
          s := TMHServerSnap(FSnaps[i]);
          if s.Health = 'ok' then cat[i] := 0
          else if s.Health = 'fail' then cat[i] := 1
          else cat[i] := 2;
        end;
      { draw contiguous segments by category counts }
      sliceStart := -Pi / 2;
      for gi := 0 to 2 do
        begin
          case gi of
            0: n0 := okN;
            1: n0 := failN;
            else n0 := unkN;
          end;
          if gi = 0 then col := P.Ok
          else if gi = 1 then col := P.Fail
          else col := P.TextMuted;
          if n0 > 0 then
            begin
              a0 := sliceStart;
              a1 := sliceStart + 2 * Pi * n0 / total;
              { draw small quads }
              k := 0;
              st := a0;
              while st < a1 - 0.0001 do
                begin
                  ang := Min(a1, st + 2 * Pi / segs);
                  if ang <= st + 0.00001 then Break;
                  QuadFill(st, ang, col);
                  st := ang;
                  Inc(k);
                end;
              sliceStart := a1;
            end;
        end;
      SetLength(cat, 0);
    end;

  D.DrawText(IntToStr(total), 22, R2(cx - radIn, cy - 17, cx + radIn, cy + 12), P.TextPrimary, True);
  D.DrawText('服务', 8.5, R2(cx - radIn, cy + 11, cx + radIn, cy + 27), P.TextMuted, True);

  { legend to right of donut }
  i := Round(cx + radOut + 10);
  if (x2 - 10 - i) >= 58 then
    begin
      D.FillEllipse(Vec2(i + 4, cy - 25), 4.5, P.Ok);
      D.DrawText('正常', 9, R2(i + 13, cy - 34, i + 40, cy - 18), P.TextSecondary, False);
      D.DrawText(IntToStr(okN), 12, R2(x2 - 46, cy - 36, x2 - 12, cy - 16), P.Ok, True);
      D.FillEllipse(Vec2(i + 4, cy + 4), 4.5, P.Fail);
      D.DrawText('异常', 9, R2(i + 13, cy - 5, i + 40, cy + 11), P.TextSecondary, False);
      D.DrawText(IntToStr(failN), 12, R2(x2 - 46, cy - 7, x2 - 12, cy + 13), P.Fail, True);
      D.FillEllipse(Vec2(i + 4, cy + 32), 4.5, P.TextMuted);
      D.DrawText('待查', 9, R2(i + 13, cy + 23, i + 40, cy + 39), P.TextSecondary, False);
      D.DrawText(IntToStr(unkN), 12, R2(x2 - 46, cy + 21, x2 - 12, cy + 41), P.TextMuted, True);
    end
  else
    begin
      D.DrawText(Format('正常 %d · 异常 %d · 待查 %d', [okN, failN, unkN]), 9, R2(x1 + 14, y2 - 24, x2 - 10, y2 - 8), P.TextSecondary, False);
    end;
end;

procedure TZMcpHubBoard.DrawLatencyChart(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
var
  x1, y1, x2, y2, px1, py1, px2, py2, maxV, cw, chh, x, y: TDEFloat;
  n, i, shown, startIdx, maxMs: Integer;
  pts, maxPts: TArrayVec2;
  rr: TDERect;
  lbl: string;
begin
  x1 := R[0, 0]; y1 := R[0, 1]; x2 := R[1, 0]; y2 := R[1, 1];
  CardBox(D, R, P, False, 14);
  D.DrawText('延迟趋势 (ms)', 13, R2(x1 + 16, y1 + 12, x1 + 180, y1 + 32), P.TextPrimary, False);
  { legend }
  D.DrawLine(Vec2(x2 - 120, y1 + 22), Vec2(x2 - 98, y1 + 22), P.AccentLine, 2);
  D.DrawText('平均', 8.8, R2(x2 - 94, y1 + 14, x2 - 64, y1 + 30), P.TextSecondary, False);
  D.DrawLine(Vec2(x2 - 58, y1 + 22), Vec2(x2 - 36, y1 + 22), P.Warn, 2);
  D.DrawText('最大', 8.8, R2(x2 - 32, y1 + 14, x2 - 8, y1 + 30), P.TextSecondary, False);

  rr := R2(x1 + 14, y1 + 40, x2 - 14, y2 - 10);
  FillRoundRect(D, rr, 8, P.PlotBg);
  px1 := rr[0, 0] + 34; py1 := rr[0, 1] + 10;
  px2 := rr[1, 0] - 10; py2 := rr[1, 1] - 18;
  if (px2 <= px1 + 20) or (py2 <= py1 + 12) then Exit;

  n := Length(FSamples);
  maxV := 100;
  shown := Min(n, 24);
  startIdx := n - shown;
  for i := startIdx to n - 1 do
    if FSamples[i].MaxMs > maxV then maxV := FSamples[i].MaxMs;
  maxV := maxV * 1.15;

  { grid + y labels }
  for i := 0 to 3 do
    begin
      y := py1 + (py2 - py1) * i / 3;
      D.DrawLine(Vec2(px1, y), Vec2(px2, y), P.Grid, 1);
      lbl := IntToStr(Round(maxV * (3 - i) / 3));
      D.DrawText(lbl, 8, R2(rr[0, 0] + 4, y - 7, px1 - 4, y + 7), P.TextMuted, True);
    end;

  if shown >= 1 then
    begin
      SetLength(pts, shown);
      SetLength(maxPts, shown);
      for i := 0 to shown - 1 do
        begin
          if shown = 1 then x := px2
          else x := px1 + (px2 - px1) * i / (shown - 1);
          y := py2 - (py2 - py1) * FSamples[startIdx + i].AvgMs / maxV;
          pts[i] := Vec2(x, y);
          maxPts[i] := Vec2(x, py2 - (py2 - py1) * FSamples[startIdx + i].MaxMs / maxV);
        end;
      { area under avg }
      if shown >= 2 then
        begin
          D.DrawArrayLine(pts, False, P.AccentLine, 2.2);
          D.DrawArrayLine(maxPts, False, P.Warn, 1.5);
        end;
      D.FillEllipse(pts[shown - 1], 3.5, P.AccentLine);
      D.FillEllipse(maxPts[shown - 1], 3, P.Warn);
      D.DrawText(Format('最近 %d 轮 · 峰值 %d ms', [shown, Round(maxV / 1.15)]), 8.2,
        R2(px1, rr[1, 1] - 17, px2, rr[1, 1] - 3), P.TextMuted, False);
    end
  else
    begin
      D.DrawText('等待首轮巡检完成…', 10, R2(px1, (py1 + py2) * 0.5 - 9, px2, (py1 + py2) * 0.5 + 9), P.TextMuted, True);
    end;
end;

procedure TZMcpHubBoard.DrawSelectedDetail(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
var
  x1, y1, x2, y2, bx, by, colW: TDEFloat;
  s: TMHServerSnap;
  hc: TDEColor;
  hp: string;
  wiredS, footS: string;
  procedure KV(const labelS, valS: string; x, y, w: TDEFloat; valCol: TDEColor);
  begin
    D.DrawText(labelS, 8.4, R2(x, y, x + w, y + 13), P.TextMuted, False);
    D.DrawText(Ellipsize(valS, w - 4, 9.6), 9.6, R2(x, y + 12, x + w, y + 26), valCol, False);
  end;
begin
  x1 := R[0, 0]; y1 := R[0, 1]; x2 := R[1, 0]; y2 := R[1, 1];
  CardBox(D, R, P, False, 14);
  D.DrawText('选中服务详情', 13, R2(x1 + 16, y1 + 10, x1 + 180, y1 + 30), P.TextPrimary, False);
  s := SelectedSnap;
  if s = nil then
    begin
      D.DrawText('点击左侧服务卡片查看运行详情', 10, R2(x1 + 16, y1 + 52, x2 - 16, y1 + 76), P.TextMuted, False);
      Exit;
    end;
  hc := HealthColor(s.Health, P);
  hp := HealthText(s.Health);
  D.DrawText(Ellipsize(s.Name, (x2 - x1) * 0.58, 13.5), 13.5, R2(x1 + 16, y1 + 32, x1 + (x2 - x1) * 0.66, y1 + 54), P.TextPrimary, False);
  bx := x2 - 102;
  FillRoundRect(D, R2(bx, y1 + 34, x2 - 16, y1 + 54), 10, hc);
  D.DrawText(hp, 9, R2(bx, y1 + 34, x2 - 16, y1 + 54), P.Card, True);
  if s.Version <> '' then
    D.DrawText('v' + s.Version + ' · ' + s.Id, 8.6, R2(x1 + 16, y1 + 53, x2 - 16, y1 + 68), P.TextMuted, False)
  else
    D.DrawText(s.Id, 8.6, R2(x1 + 16, y1 + 53, x2 - 16, y1 + 68), P.TextMuted, False);

  colW := (x2 - x1 - 32 - 14) / 2;
  bx := x1 + 16;
  by := y1 + 72;
  KV('传输 / 来源', Format('%s · %s', [s.Transport, s.Source]), bx, by, colW, P.TextPrimary);
  if s.HealthMs > 0 then
    KV('延迟 / 工具数', Format('%d ms · %d 个工具', [s.HealthMs, s.ToolCount]), bx + colW + 14, by, colW, P.TextPrimary)
  else
    KV('延迟 / 工具数', Format('— · %d 个工具', [s.ToolCount]), bx + colW + 14, by, colW, P.TextPrimary);

  by := by + 36;
  if s.TimeoutSec > 0 then
    KV('超时 / 风险级别', Format('%d 秒 · %s', [s.TimeoutSec, s.Risk]), bx, by, colW, P.TextPrimary)
  else
    KV('超时 / 风险级别', Format('默认 20 秒 · %s', [s.Risk]), bx, by, colW, P.TextPrimary);
  if Trim(s.Wired) <> '' then wiredS := s.Wired else wiredS := '未接入客户端';
  KV('已接入客户端', wiredS, bx + colW + 14, by, colW, P.TextPrimary);

  by := by + 36;
  if s.LastChecked <> '' then
    KV('最后检查', Copy(s.LastChecked, 1, 19), bx, by, colW, P.TextPrimary)
  else
    KV('最后检查', '尚未检查', bx, by, colW, P.TextMuted);
  if s.Protocol <> '' then
    KV('协议版本', s.Protocol, bx + colW + 14, by, colW, P.TextPrimary)
  else
    KV('协议版本', '—', bx + colW + 14, by, colW, P.TextMuted);

  if s.HealthError <> '' then
    footS := '错误：' + s.HealthError
  else if s.Endpoint <> '' then
    footS := '入口：' + s.Endpoint
  else
    footS := '';
  if footS <> '' then
    begin
      if s.HealthError <> '' then hc := P.Fail else hc := P.TextMuted;
      D.DrawText(Ellipsize(footS, x2 - x1 - 32, 8.4), 8.4, R2(x1 + 16, y2 - 24, x2 - 16, y2 - 8), hc, False);
    end;
end;

procedure TZMcpHubBoard.DrawEvents(D: TDrawEngine; const R: TDERect; const P: TMHPalette);
var
  x1, y1, x2, y2, y, rowH: TDEFloat;
  i, idx, maxRows, n: Integer;
  ev: TMHEvent;
  c: TDEColor;
begin
  x1 := R[0, 0]; y1 := R[0, 1]; x2 := R[1, 0]; y2 := R[1, 1];
  CardBox(D, R, P, False, 14);
  n := Length(FEvents);
  D.DrawText('运行事件流', 13, R2(x1 + 16, y1 + 12, x1 + 160, y1 + 32), P.TextPrimary, False);
  D.DrawText(Format('最近 %d 条', [Min(n, 40)]), 9, R2(x2 - 110, y1 + 15, x2 - 16, y1 + 31), P.TextMuted, False);
  if n = 0 then
    begin
      D.DrawText('暂无事件 · 点击“开始监测”后在此显示巡检记录', 10, R2(x1 + 16, y1 + 48, x2 - 16, y1 + 70), P.TextMuted, False);
      Exit;
    end;
  rowH := 21;
  maxRows := Floor((y2 - 42 - y1) / rowH);
  if maxRows < 1 then maxRows := 1;
  y := y1 + 42;
  for i := 0 to maxRows - 1 do
    begin
      idx := n - 1 - i;
      if idx < 0 then Break;
      ev := FEvents[idx];
      if ev.Kind = 'ok' then c := P.Ok
      else if ev.Kind = 'fail' then c := P.Fail
      else if ev.Kind = 'warn' then c := P.Warn
      else c := P.Accent;
      D.FillEllipse(Vec2(x1 + 21, y + 8), 3.5, c);
      D.DrawText(FormatDateTime('hh:nn:ss', ev.At), 8.8, R2(x1 + 32, y, x1 + 88, y + 16), P.TextMuted, False);
      D.DrawText(Ellipsize(ev.Text, x2 - x1 - 110, 9.5), 9.5, R2(x1 + 92, y, x2 - 14, y + 16), P.TextPrimary, False);
      y := y + rowH;
    end;
end;

procedure TZMcpHubBoard.DoPaint(D: TDrawEngine);
var
  W, H: TDEFloat;
  P: TMHPalette;
  sy1, sy2, sx2, rx1, rx2, ry1, ry2, topH, detailH, gap: TDEFloat;
  sr, hr, cr, dr, er: TDERect;
begin
  W := Width; H := Height;
  if (W < 10) or (H < 10) then Exit;
  P := Palette;
  D.FillBox(R2(0, 0, W, H), P.Bg);

  DrawHeader(D, W, H, P);
  if H < 520 then Exit;
  DrawKpis(D, W, P);

  ry1 := 224;
  ry2 := H - 20;
  sx2 := Round(W * 0.585) - 8;
  rx1 := sx2 + 16;
  rx2 := W - 24;
  gap := 12;

  sr := R2(24, ry1, sx2, ry2);
  DrawServiceMatrix(D, sr, P);

  { right column stacked cards }
  topH := (ry2 - ry1) * 0.34;
  if topH < 150 then topH := 150;
  if topH > 196 then topH := 196;
  detailH := (ry2 - ry1) * 0.37;
  if detailH < 176 then detailH := 176;
  if detailH > 214 then detailH := 214;

  { health donut + latency side by side, donut ~38% }
  hr := R2(rx1, ry1, rx1 + (rx2 - rx1) * 0.43, ry1 + topH);
  cr := R2(hr[1, 0] + 10, ry1, rx2, ry1 + topH);
  DrawHealthDonut(D, hr, P);
  DrawLatencyChart(D, cr, P);

  dr := R2(rx1, ry1 + topH + gap, rx2, ry1 + topH + gap + detailH);
  DrawSelectedDetail(D, dr, P);

  er := R2(rx1, dr[1, 1] + gap, rx2, ry2);
  DrawEvents(D, er, P);
end;

procedure TZMcpHubBoard.DoMouseDown(const P: TUIPointerEvent; var Handled: Boolean);
var
  i: Integer;
  r: TUIRect;
begin
  inherited DoMouseDown(P, Handled);
  for i := 0 to High(FCardRects) do
    begin
      r := FCardRects[i];
      if (P.X >= r[0, 0]) and (P.X <= r[1, 0]) and (P.Y >= r[0, 1]) and (P.Y <= r[1, 1]) then
        begin
          if FSelectedId <> FCardIds[i] then
            begin
              FSelectedId := FCardIds[i];
              Repaint;
            end;
          Handled := True;
          Exit;
        end;
    end;
end;

end.
