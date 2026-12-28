{ Z-MCP Hub - runtime monitor dashboard (LCL host form + Z.DrawEngine canvas) }

unit Z.McpHub.DashboardForm;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, StrUtils, Math, Controls, Forms, ExtCtrls, Graphics, LCLType,
  IniFiles, Dialogs,
  Z.Core, Z.Geometry2D, Z.DrawEngine, Z.DrawEngine.LCL.Image,
  Z.DrawEngine.UI.Types, Z.DrawEngine.UI.Theme, Z.DrawEngine.UI.Core, Z.DrawEngine.UI.Widgets,
  Z.McpHub.Theme, Z.McpHub.Types, Z.McpHub.Service,
  Z.McpHub.Board, Z.McpHub.SettingsForm, Z.McpHub.Form;

type
  TZMcpHubDashboardForm = class;

  TMonitorRoundThread = class(TThread)
  public
    Form: TZMcpHubDashboardForm;
    ServerIds: TStringList;
    CurrentIndex: Integer;
    CurrentId: string;
    Done: Boolean;
    OkCount, FailCount, CheckedCount, ToolSum, AvgSum, MaxMs: Integer;
    StartTick: QWord;
    constructor Create(AForm: TZMcpHubDashboardForm);
    destructor Destroy; override;
    procedure Execute; override;
    procedure SyncBefore;
    procedure SyncAfter;
    procedure SyncDone;
  end;

  TZMcpHubDashboardForm = class(TForm)
    imgBoard: TImage;
    tmrTick: TTimer;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure FormResize(Sender: TObject);
    procedure FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure FormCloseQuery(Sender: TObject; var CanClose: Boolean);
    procedure tmrTickTimer(Sender: TObject);
    procedure imgBoardMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure imgBoardMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure imgBoardMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  private
    FService: TMcpHubService;
    FAdapter: TDrawEngineLCLImage;
    FScene: TUIScene;
    FBoard: TZMcpHubBoard;
    FTheme: TUITheme;
    FBtnStart, FBtnStop, FBtnSettings, FBtnBig, FBtnClose: TUIButton;
    FOptDataDir, FOptSuite, FOptAgentHub: string;
    FCmdDarkSet, FCmdDark, FCmdFull, FCmdNoAuto: Boolean;
    FCmdInterval: Integer;
    FIniPath, FMonDir, FMetricsPath, FEventsPath: string;
    FDark: Boolean;
    FIntervalSec: Integer;
    FAutoStart, FStartFullScreen: Boolean;
    FMonitorOn: Boolean;
    FActiveRound: TMonitorRoundThread;
    FNextRoundAt: TDateTime;
    FFullscreen: Boolean;
    FPrevBounds: TRect;
    FShownOnce: Boolean;
    procedure LoadOptions;
    procedure LoadSettings;
    procedure SaveSettings;
    procedure InitUi;
    procedure BuildButtons;
    function MakeButton(const AName, ACaption: string; Kind: TUIButtonKind; Handler: TNotifyEvent): TUIButton;
    procedure ApplyTheme;
    procedure LayoutUi;
    procedure RenderBoard;
    procedure LoadHistory;
    procedure LoadEvents;
    procedure AppendTextFile(const fn, s: string);
    procedure LogEvent(const kind, text: string; at: TDateTime);
    procedure StartRound;
    procedure StartMonitor;
    procedure StopMonitor;
    procedure ToggleFullscreen;
    procedure OpenSettingsDialog;
    procedure AdvanceRoundIfDue;
    procedure OnBtnStart(Sender: TObject);
    procedure OnBtnStop(Sender: TObject);
    procedure OnBtnSettings(Sender: TObject);
    procedure OnBtnBig(Sender: TObject);
    procedure OnBtnClose(Sender: TObject);
  public
    procedure DoException(Sender: TObject; E: Exception);
    property Service: TMcpHubService read FService;
    property Board: TZMcpHubBoard read FBoard;
  end;

var
  ZMcpHubDashboard: TZMcpHubDashboardForm;

implementation

{$R *.lfm}

function ParseStamp(const s: string; out dt: TDateTime): Boolean;
var
  y, mo, d, h, mi, se: Integer;
begin
  Result := False;
  dt := 0;
  if Length(s) < 19 then Exit;
  y := StrToIntDef(Trim(Copy(s, 1, 4)), -1);
  mo := StrToIntDef(Trim(Copy(s, 6, 2)), -1);
  d := StrToIntDef(Trim(Copy(s, 9, 2)), -1);
  h := StrToIntDef(Trim(Copy(s, 12, 2)), -1);
  mi := StrToIntDef(Trim(Copy(s, 15, 2)), -1);
  se := StrToIntDef(Trim(Copy(s, 18, 2)), -1);
  if (y < 2000) or (mo < 1) or (mo > 12) or (d < 1) or (d > 31) then Exit;
  if (h < 0) or (h > 23) or (mi < 0) or (mi > 59) or (se < 0) or (se > 59) then Exit;
  try
    dt := EncodeDate(y, mo, d) + EncodeTime(h, mi, se, 0);
    Result := True;
  except
    Result := False;
  end;
end;

function ReadAllTextUtf8(const fn: string): string;
var
  fs: TFileStream;
  buf: UTF8String;
begin
  Result := '';
  if not FileExists(fn) then Exit;
  fs := TFileStream.Create(fn, fmOpenRead or fmShareDenyNone);
  try
    SetLength(buf, fs.Size);
    if fs.Size > 0 then fs.ReadBuffer(buf[1], fs.Size);
  finally
    fs.Free;
  end;
  Result := string(buf);
end;

procedure SplitExact(const line: string; sep: Char; parts: TStrings);
var
  p, start: Integer;
begin
  parts.Clear;
  start := 1;
  for p := 1 to Length(line) do
    if line[p] = sep then
      begin
        parts.Add(Copy(line, start, p - start));
        start := p + 1;
      end;
  parts.Add(Copy(line, start, Length(line) - start + 1));
end;

procedure SplitLines(const text: string; lines: TStrings);
var
  i, start: Integer;
  ch: Char;
begin
  lines.Clear;
  start := 1;
  for i := 1 to Length(text) do
    begin
      ch := text[i];
      if ch = #10 then
        begin
          if (i > start) and (text[i - 1] = #13) then
            lines.Add(Copy(text, start, i - start - 1))
          else
            lines.Add(Copy(text, start, i - start));
          start := i + 1;
        end;
    end;
  if start <= Length(text) then
    lines.Add(Copy(text, start, Length(text) - start + 1));
end;

{ ---------------- TMonitorRoundThread ---------------- }

constructor TMonitorRoundThread.Create(AForm: TZMcpHubDashboardForm);
begin
  inherited Create(True);
  Form := AForm;
  ServerIds := TStringList.Create;
  FreeOnTerminate := False;
  Done := False;
  OkCount := 0; FailCount := 0; CheckedCount := 0; ToolSum := 0; AvgSum := 0; MaxMs := 0;
end;

destructor TMonitorRoundThread.Destroy;
begin
  ServerIds.Free;
  inherited Destroy;
end;

procedure TMonitorRoundThread.Execute;
var
  idx: Integer;
begin
  StartTick := GetTickCount64;
  for idx := 0 to ServerIds.Count - 1 do
    begin
      if Terminated then Break;
      CurrentIndex := idx;
      CurrentId := ServerIds[idx];
      Synchronize(SyncBefore);
      if Terminated then Break;
      try
        Form.FService.HealthCheck(CurrentId, 0);
      except
        on E: Exception do ;
      end;
      Synchronize(SyncAfter);
      if Terminated then Break;
    end;
  Synchronize(SyncDone);
end;

procedure TMonitorRoundThread.SyncBefore;
var
  nm: string;
begin
  if Form = nil then Exit;
  nm := CurrentId;
  if (Form.Board <> nil) and (CurrentIndex >= 0) and (CurrentIndex < Form.Board.SnapCount) then
    nm := Form.Board.Snaps[CurrentIndex].Name;
  if Form.Board <> nil then
    begin
      Form.FBoard.ScanIndex := CurrentIndex + 1;
      Form.FBoard.ScanTotal := ServerIds.Count;
      Form.FBoard.ScanCurrent := nm;
      Form.FBoard.MonitorState := 2;
    end;
  Form.RenderBoard;
end;

procedure TMonitorRoundThread.SyncAfter;
var
  e: TMCPServerEntry;
  s: TMHServerSnap;
  kind, tx: string;
begin
  if Form = nil then Exit;
  e := Form.FService.Store.FindServer(CurrentId);
  if (e <> nil) and (CurrentIndex >= 0) and (CurrentIndex < Form.Board.SnapCount) then
    begin
      Form.Board.UpdateSnapFrom(CurrentIndex, e);
      s := Form.Board.Snaps[CurrentIndex];
    end
  else
    s := nil;
  Inc(CheckedCount);
  if e <> nil then
    begin
      if e.Health = 'ok' then
        begin
          Inc(OkCount);
          Inc(AvgSum, e.HealthMs);
          if e.HealthMs > MaxMs then MaxMs := e.HealthMs;
          Inc(ToolSum, e.ToolCount);
          kind := 'ok';
          tx := Format('%s 正常 · %d ms · %d 个工具', [e.Name, e.HealthMs, e.ToolCount]);
        end
      else
        begin
          Inc(FailCount);
          kind := 'fail';
          if e.HealthError <> '' then
            tx := Format('%s 异常 · %s', [e.Name, e.HealthError])
          else
            tx := Format('%s 异常', [e.Name]);
        end;
      Form.LogEvent(kind, tx, Now);
    end
  else
    begin
      Inc(FailCount);
      Form.LogEvent('fail', CurrentId + ' 未找到服务定义', Now);
    end;
  if s <> nil then ;
  Form.RenderBoard;
end;

procedure TMonitorRoundThread.SyncDone;
var
  ms, avg: Int64;
  n, ok, fail, avgMs: Integer;
  smp: TMHMonSample;
  aborted: Boolean;
  tx, kind: string;
begin
  if Form = nil then Exit;
  aborted := Terminated or (CheckedCount < ServerIds.Count);
  if Form.Board = nil then begin Done := True; Exit; end;
  if aborted then
    begin
      Form.LogEvent('warn', '本轮巡检已中止，未写入统计样本', Now);
      Form.FBoard.ScanCurrent := '';
      Form.FBoard.ScanIndex := 0;
      Form.FBoard.MonitorState := 0;
      Form.FNextRoundAt := 0;
      Done := True;
      Form.RenderBoard;
      Exit;
    end;
  ms := GetTickCount64 - StartTick;
  n := ServerIds.Count;
  ok := OkCount; fail := FailCount;
  if ok > 0 then avgMs := Round(AvgSum / ok) else avgMs := 0;
  Form.Board.Rounds := Form.Board.Rounds + 1;
  smp.Tick := Form.Board.Rounds;
  smp.At := Now;
  smp.Total := n;
  smp.OkCount := ok;
  smp.FailCount := fail;
  smp.AvgMs := avgMs;
  smp.MaxMs := MaxMs;
  smp.Tools := ToolSum;
  smp.RoundMs := ms;
  smp.Success := (n > 0) and (fail = 0);
  Form.Board.AddSample(smp);
  Form.Board.LastRoundAt := Now;
  Form.Board.LastRoundMs := ms;
  Form.FBoard.ScanCurrent := '';
  Form.FBoard.ScanIndex := 0;
  if smp.Success then kind := 'ok' else kind := 'warn';
  tx := Format('第 %d 轮巡检完成：%d/%d 正常，平均 %d ms，耗时 %.1f 秒',
    [smp.Tick, ok, n, avgMs, ms / 1000.0]);
  Form.LogEvent(kind, tx, Now);
  { append metrics.csv }
  Form.AppendTextFile(Form.FMetricsPath,
    FormatDateTime('yyyy-mm-dd hh:nn:ss', smp.At) + ',' +
    IntToStr(smp.Total) + ',' + IntToStr(smp.OkCount) + ',' + IntToStr(smp.FailCount) + ',' +
    IntToStr(smp.AvgMs) + ',' + IntToStr(smp.MaxMs) + ',' + IntToStr(smp.Tools) + ',' +
    IntToStr(smp.RoundMs) + ',' + IfThen(smp.Success, '1', '0') + #13#10);
  if Form.FMonitorOn then
    begin
      Form.FNextRoundAt := Now + Form.FIntervalSec / 86400.0;
      Form.FBoard.MonitorState := 1;
    end
  else
    begin
      Form.FNextRoundAt := 0;
      Form.FBoard.MonitorState := 0;
    end;
  Done := True;
  Form.RenderBoard;
end;

{ ---------------- TZMcpHubDashboardForm ---------------- }

procedure TZMcpHubDashboardForm.LoadOptions;
var
  i: Integer;
  p: string;
begin
  FOptDataDir := ''; FOptSuite := ''; FOptAgentHub := '';
  FCmdDarkSet := False; FCmdDark := False; FCmdFull := False; FCmdNoAuto := False; FCmdInterval := 0;
  for i := 1 to ParamCount do
    begin
      p := ParamStr(i);
      if Copy(p, 1, 11) = '--data-dir=' then FOptDataDir := Copy(p, 12, MaxInt)
      else if Copy(p, 1, 8) = '--suite=' then FOptSuite := Copy(p, 9, MaxInt)
      else if Copy(p, 1, 18) = '--agenthub-config=' then FOptAgentHub := Copy(p, 19, MaxInt)
      else if p = '--dark' then begin FCmdDarkSet := True; FCmdDark := True; end
      else if p = '--light' then begin FCmdDarkSet := True; FCmdDark := False; end
      else if p = '--fullscreen' then FCmdFull := True
      else if p = '--no-autostart' then FCmdNoAuto := True
      else if Copy(p, 1, 11) = '--interval=' then
        FCmdInterval := StrToIntDef(Copy(p, 12, MaxInt), 0);
    end;
end;

procedure TZMcpHubDashboardForm.LoadSettings;
var
  ini: TIniFile;
begin
  FIniPath := IncludeTrailingPathDelimiter(FService.Store.DataDir) + 'ui.ini';
  FDark := False;
  FIntervalSec := 30;
  FAutoStart := True;
  FStartFullScreen := False;
  if FileExists(FIniPath) then
    begin
      ini := TIniFile.Create(FIniPath);
      try
        FDark := ini.ReadBool('ui', 'Dark', False);
        FIntervalSec := ini.ReadInteger('ui', 'IntervalSec', 30);
        FAutoStart := ini.ReadBool('ui', 'AutoStart', True);
        FStartFullScreen := ini.ReadBool('ui', 'StartFullScreen', False);
      finally
        ini.Free;
      end;
    end;
  if (FIntervalSec < 5) or (FIntervalSec > 3600) then FIntervalSec := 30;
  if FCmdDarkSet then FDark := FCmdDark;
  if FCmdInterval > 0 then
    begin
      if FCmdInterval < 5 then FCmdInterval := 5;
      if FCmdInterval > 3600 then FCmdInterval := 3600;
      FIntervalSec := FCmdInterval;
    end;
  if FCmdFull then FStartFullScreen := True;
  if FCmdNoAuto then FAutoStart := False;
end;

procedure TZMcpHubDashboardForm.SaveSettings;
var
  ini: TIniFile;
begin
  if FIniPath = '' then Exit;
  ini := TIniFile.Create(FIniPath);
  try
    ini.WriteBool('ui', 'Dark', FDark);
    ini.WriteInteger('ui', 'IntervalSec', FIntervalSec);
    ini.WriteBool('ui', 'AutoStart', FAutoStart);
    ini.WriteBool('ui', 'StartFullScreen', FStartFullScreen);
    ini.UpdateFile;
  finally
    ini.Free;
  end;
end;

procedure TZMcpHubDashboardForm.AppendTextFile(const fn, s: string);
var
  fs: TFileStream;
  buf: UTF8String;
begin
  if fn = '' then Exit;
  ForceDirectories(ExtractFileDir(fn));
  buf := UTF8String(s);
  if FileExists(fn) then
    fs := TFileStream.Create(fn, fmOpenReadWrite or fmShareDenyNone)
  else
    fs := TFileStream.Create(fn, fmCreate);
  try
    fs.Position := fs.Size;
    if Length(buf) > 0 then fs.WriteBuffer(buf[1], Length(buf));
  finally
    fs.Free;
  end;
end;

procedure TZMcpHubDashboardForm.LogEvent(const kind, text: string; at: TDateTime);
begin
  if FBoard <> nil then FBoard.AddEvent(kind, text, at);
  if FEventsPath <> '' then
    AppendTextFile(FEventsPath, FormatDateTime('yyyy-mm-dd hh:nn:ss', at) + #9 +
      kind + #9 + StringReplace(StringReplace(text, #9, ' ', [rfReplaceAll]), #13, ' ', [rfReplaceAll]) + #13#10);
end;

procedure TZMcpHubDashboardForm.LoadEvents;
var
  txt, line: string;
  lines, parts: TStringList;
  i, start, n: Integer;
  dt: TDateTime;
  kind, msg: string;
begin
  txt := ReadAllTextUtf8(FEventsPath);
  if txt = '' then Exit;
  lines := TStringList.Create;
  parts := TStringList.Create;
  try
    SplitLines(txt, lines);
    start := 0;
    if lines.Count > 30 then start := lines.Count - 30;
    for i := start to lines.Count - 1 do
      begin
        line := lines[i];
        if Trim(line) = '' then Continue;
        SplitExact(line, #9, parts);
        if parts.Count < 3 then Continue;
        if not ParseStamp(parts[0], dt) then Continue;
        kind := parts[1];
        msg := parts[2];
        if FBoard <> nil then FBoard.AddEvent(kind, msg, dt);
      end;
    if FBoard <> nil then FBoard.TrimEvents(30);
  finally
    parts.Free;
    lines.Free;
  end;
end;

procedure TZMcpHubDashboardForm.LoadHistory;
var
  txt, line: string;
  lines, parts: TStringList;
  i, start, n, v0: Integer;
  dt: TDateTime;
  smp: TMHMonSample;
  ok: Boolean;
begin
  txt := ReadAllTextUtf8(FMetricsPath);
  if txt = '' then Exit;
  lines := TStringList.Create;
  parts := TStringList.Create;
  try
    SplitLines(txt, lines);
    start := 0;
    n := 0;
    for i := 0 to lines.Count - 1 do
      if Trim(lines[i]) <> '' then Inc(n);
    if n > 24 then start := 0;
    { load rows after header, keep last 24 }
    n := 0;
    for i := 0 to lines.Count - 1 do
      if Trim(lines[i]) <> '' then begin Inc(n); if n > 1 then start := start + 1; end;
    { simpler: iterate and keep sliding window }
    lines.Clear; n := 0;
    { re-parse fresh for clarity }
  finally
    parts.Free;
    lines.Free;
  end;
  { Re-read into lines array and keep last 24 data rows }
  lines := TStringList.Create;
  parts := TStringList.Create;
  try
    SplitLines(txt, lines);
    start := 0;
    for i := lines.Count - 1 downto 0 do
      begin
        if Trim(lines[i]) = '' then Continue;
        if i = 0 then Break; { header }
        Inc(start);
        if start >= 24 then begin start := i; Break; end;
      end;
    if lines.Count > 0 then
      begin
        start := Max(1, lines.Count - 24);
        for i := start to lines.Count - 1 do
          begin
            line := Trim(lines[i]);
            if line = '' then Continue;
            SplitExact(line, ',', parts);
            if parts.Count < 9 then Continue;
            if not ParseStamp(parts[0], dt) then Continue;
            smp.At := dt;
            smp.Total := StrToIntDef(parts[1], 0);
            smp.OkCount := StrToIntDef(parts[2], 0);
            smp.FailCount := StrToIntDef(parts[3], 0);
            smp.AvgMs := StrToIntDef(parts[4], 0);
            smp.MaxMs := StrToIntDef(parts[5], 0);
            smp.Tools := StrToIntDef(parts[6], 0);
            smp.RoundMs := StrToInt64Def(parts[7], 0);
            v0 := StrToIntDef(parts[8], 0);
            smp.Success := v0 <> 0;
            smp.Tick := 0;
            if FBoard <> nil then FBoard.AddSample(smp);
          end;
      end;
    if (FBoard <> nil) and (FBoard.SampleCount > 0) then
      begin
        FBoard.Rounds := FBoard.SampleCount;
        smp := FBoard.Samples[FBoard.SampleCount - 1];
        FBoard.LastRoundAt := smp.At;
        FBoard.LastRoundMs := smp.RoundMs;
      end;
  finally
    parts.Free;
    lines.Free;
  end;
end;

function TZMcpHubDashboardForm.MakeButton(const AName, ACaption: string; Kind: TUIButtonKind;
  Handler: TNotifyEvent): TUIButton;
begin
  Result := TUIButton.Create;
  Result.Name := AName;
  Result.Caption := ACaption;
  Result.Kind := Kind;
  Result.OnClick := Handler;
  FScene.Root.Add(Result);
end;

procedure TZMcpHubDashboardForm.BuildButtons;
begin
  FBtnStart := MakeButton('btnStart', '开始监测', ubPrimary, OnBtnStart);
  FBtnStop := MakeButton('btnStop', '停止监测', ubNormal, OnBtnStop);
  FBtnSettings := MakeButton('btnSettings', '设置', ubNormal, OnBtnSettings);
  FBtnBig := MakeButton('btnBig', '大屏', ubGhost, OnBtnBig);
  FBtnClose := MakeButton('btnClose', '关闭', ubDanger, OnBtnClose);
  FBtnClose.Hint := '停止监测并退出（也可按 Alt+F4）';
end;

procedure TZMcpHubDashboardForm.ApplyTheme;
var
  newTheme: TUITheme;
begin
  if FDark then newTheme := TUITheme.Dark else newTheme := TUITheme.Light;
  newTheme.FontSize := 13.5;
  newTheme.PadX := 10;
  if FScene <> nil then
    begin
      FScene.Theme := newTheme;
      FTheme.Free;
      FTheme := newTheme;
    end
  else
    FTheme := newTheme;
  if FBoard <> nil then FBoard.Dark := FDark;
  SetCurrentTheme(FDark);
  CurrentUIThemeDark := FDark;
end;

procedure TZMcpHubDashboardForm.LayoutUi;
var
  W, H, bw, bh, gap, x, y: Integer;
  i: Integer;
  btns: array[0..4] of TUIButton;
begin
  if (FScene = nil) or (FBoard = nil) or (FAdapter = nil) then Exit;
  W := imgBoard.ClientWidth;
  H := imgBoard.ClientHeight;
  if (W < 200) or (H < 150) then Exit;
  if (Round(FScene.Width) <> W) or (Round(FScene.Height) <> H) then
    FScene.Resize(W, H);
  FBoard.Bounds := UIRectWH(0, 0, W, H);
  btns[0] := FBtnStart; btns[1] := FBtnStop; btns[2] := FBtnSettings; btns[3] := FBtnBig; btns[4] := FBtnClose;
  bw := 104; bh := 34; gap := 8;
  x := W - 24 - (5 * bw + 4 * gap);
  y := 70;
  for i := 0 to 4 do
    begin
      if btns[i] <> nil then
        btns[i].Bounds := UIRectWH(x + i * (bw + gap), y, bw, bh);
    end;
end;

procedure TZMcpHubDashboardForm.RenderBoard;
var
  W, H: Integer;
begin
  if (FAdapter = nil) or (FScene = nil) or (FBoard = nil) then Exit;
  W := imgBoard.ClientWidth;
  H := imgBoard.ClientHeight;
  if (W < 20) or (H < 20) then Exit;
  if (FAdapter.Width <> W) or (FAdapter.Height <> H) then
    FAdapter.SetSize(W, H);
  FScene.Tick(0.016);
  FScene.Paint(FAdapter.Engine);
  FAdapter.Render;
end;

procedure TZMcpHubDashboardForm.InitUi;
var
  res: TMcpHubResult;
begin
  ForceDirectories(IncludeTrailingPathDelimiter(FService.Store.DataDir) + 'monitor');
  FMonDir := IncludeTrailingPathDelimiter(FService.Store.DataDir) + 'monitor';
  FMetricsPath := IncludeTrailingPathDelimiter(FMonDir) + 'metrics.csv';
  FEventsPath := IncludeTrailingPathDelimiter(FMonDir) + 'events.log';
  if (not FileExists(FMetricsPath)) or (Length(ReadAllTextUtf8(FMetricsPath)) = 0) then
    AppendTextFile(FMetricsPath, 'time,total,ok,fail,avg_ms,max_ms,tools,round_ms,success' + #13#10);

  FScene := TUIScene.Create(ClientWidth, ClientHeight);
  FScene.Opaque := False;
  FTheme := nil;
  ApplyTheme;
  FBoard := TZMcpHubBoard.Create;
  FBoard.Dark := FDark;
  FBoard.IntervalSec := FIntervalSec;
  FBoard.Bounds := UIRectWH(0, 0, ClientWidth, ClientHeight);
  FScene.Root.Add(FBoard);
  FAdapter := TDrawEngineLCLImage.Create(imgBoard);
  BuildButtons;
  LoadHistory;
  LoadEvents;

  try
    res := FService.Reload;
    if res.Ok then
      LogEvent('info', Format('界面启动：发现 %d 个 MCP 服务', [FService.Store.Servers.Count]), Now)
    else
      LogEvent('warn', '服务发现失败：' + res.Text, Now);
  except
    on E: Exception do
      LogEvent('fail', '服务发现异常：' + E.Message, Now);
  end;
  FBoard.RebuildSnaps(FService.Store.Servers);
  FBoard.IntervalSec := FIntervalSec;
  LayoutUi;
  RenderBoard;
end;

procedure TZMcpHubDashboardForm.FormCreate(Sender: TObject);
begin
  FShownOnce := False;
  FFullscreen := False;
  FMonitorOn := False;
  FActiveRound := nil;
  FNextRoundAt := 0;
  LoadOptions;
  FService := TMcpHubService.Create(FOptDataDir, FOptSuite, FOptAgentHub);
  LoadSettings;
  InitUi;
end;

procedure TZMcpHubDashboardForm.FormShow(Sender: TObject);
begin
  if FShownOnce then Exit;
  FShownOnce := True;
  LayoutUi;
  RenderBoard;
  if FStartFullScreen and (not FFullscreen) then ToggleFullscreen;
  if FAutoStart then StartMonitor;
end;

procedure TZMcpHubDashboardForm.FormDestroy(Sender: TObject);
begin
  if tmrTick <> nil then tmrTick.Enabled := False;
  if FActiveRound <> nil then
    begin
      FActiveRound.Terminate;
      FActiveRound.WaitFor;
      FActiveRound.Free;
      FActiveRound := nil;
    end;
  if FAdapter <> nil then
    begin
      FAdapter.Detach;
      FAdapter.Free;
      FAdapter := nil;
    end;
  if FScene <> nil then
    begin
      FScene.Free;
      FScene := nil;
      FBoard := nil;
    end;
  if FTheme <> nil then
    begin
      FTheme.Free;
      FTheme := nil;
    end;
  if FService <> nil then
    begin
      FService.Free;
      FService := nil;
    end;
end;

procedure TZMcpHubDashboardForm.FormResize(Sender: TObject);
begin
  if FScene = nil then Exit;
  LayoutUi;
  RenderBoard;
end;

procedure TZMcpHubDashboardForm.FormCloseQuery(Sender: TObject; var CanClose: Boolean);
begin
  if FActiveRound <> nil then FActiveRound.Terminate;
  CanClose := True;
end;

procedure TZMcpHubDashboardForm.FormKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
var
  idx, next: Integer;
begin
  if Key = VK_ESCAPE then
    begin
      if FFullscreen then begin ToggleFullscreen; Key := 0; end;
    end
  else if Key = VK_F11 then
    begin
      ToggleFullscreen; Key := 0;
    end
  else if Key = VK_F5 then
    begin
      StartMonitor; Key := 0;
    end
  else if Key = VK_F6 then
    begin
      StopMonitor; Key := 0;
    end
  else if Key = VK_F8 then
    begin
      OpenSettingsDialog; Key := 0;
    end
  else if (Key = VK_RIGHT) or (Key = VK_LEFT) then
    begin
      if (FBoard <> nil) and (FBoard.SnapCount > 0) then
        begin
          idx := 0;
          if FBoard.SelectedId <> '' then
            for idx := 0 to FBoard.SnapCount - 1 do
              if FBoard.Snaps[idx].Id = FBoard.SelectedId then Break;
          if Key = VK_RIGHT then next := (idx + 1) mod FBoard.SnapCount
          else next := (idx - 1 + FBoard.SnapCount) mod FBoard.SnapCount;
          FBoard.SelectId(FBoard.Snaps[next].Id);
          RenderBoard;
        end;
      Key := 0;
    end;
end;

procedure TZMcpHubDashboardForm.ToggleFullscreen;
var
  M: TMonitor;
begin
  if not FFullscreen then
    begin
      FPrevBounds := BoundsRect;
      BorderStyle := bsNone;
      M := Screen.MonitorFromWindow(Handle);
      if M <> nil then BoundsRect := M.BoundsRect
      else BoundsRect := Screen.WorkAreaRect;
      FFullscreen := True;
    end
  else
    begin
      BorderStyle := bsSingle;
      BoundsRect := FPrevBounds;
      FFullscreen := False;
    end;
  LayoutUi;
  RenderBoard;
end;

procedure TZMcpHubDashboardForm.OnBtnStart(Sender: TObject);
begin
  StartMonitor;
end;

procedure TZMcpHubDashboardForm.OnBtnStop(Sender: TObject);
begin
  StopMonitor;
end;

procedure TZMcpHubDashboardForm.OnBtnSettings(Sender: TObject);
begin
  OpenSettingsDialog;
end;

procedure TZMcpHubDashboardForm.OnBtnBig(Sender: TObject);
begin
  ToggleFullscreen;
end;

procedure TZMcpHubDashboardForm.OnBtnClose(Sender: TObject);
begin
  Close;
end;

procedure TZMcpHubDashboardForm.StartRound;
var
  t: TMonitorRoundThread;
  i: Integer;
  e: TMCPServerEntry;
begin
  if FActiveRound <> nil then Exit;
  if FService.Store.Servers.Count = 0 then
    begin
      try FService.Reload; except end;
    end;
  if FBoard.SnapCount <> FService.Store.Servers.Count then
    FBoard.RebuildSnaps(FService.Store.Servers);
  t := TMonitorRoundThread.Create(Self);
  for i := 0 to FService.Store.Servers.Count - 1 do
    begin
      e := TMCPServerEntry(FService.Store.Servers[i]);
      t.ServerIds.Add(e.Id);
    end;
  FBoard.ScanTotal := t.ServerIds.Count;
  FBoard.ScanIndex := 0;
  FBoard.ScanCurrent := '';
  FBoard.MonitorState := 2;
  FNextRoundAt := 0;
  FActiveRound := t;
  RenderBoard;
  t.Start;
end;

procedure TZMcpHubDashboardForm.AdvanceRoundIfDue;
begin
  if (FActiveRound <> nil) and FActiveRound.Done then
    begin
      FActiveRound.WaitFor;
      FActiveRound.Free;
      FActiveRound := nil;
    end;
  if FMonitorOn and (FActiveRound = nil) and (FNextRoundAt > 0) and (Now >= FNextRoundAt) then
    StartRound;
end;

procedure TZMcpHubDashboardForm.tmrTickTimer(Sender: TObject);
begin
  AdvanceRoundIfDue;
  RenderBoard;
end;

procedure TZMcpHubDashboardForm.StartMonitor;
begin
  if FActiveRound <> nil then
    begin
      if FActiveRound.Terminated or FActiveRound.Done then
        begin
          ApplyTheme; { harmless; keeps palette }
          LogEvent('warn', '上一轮巡检正在收尾，请稍候再开始', Now);
          RenderBoard;
          Exit;
        end;
      if FMonitorOn then Exit;
    end;
  if FMonitorOn and (FActiveRound <> nil) then Exit;
  if FActiveRound <> nil then Exit;
  FMonitorOn := True;
  FBoard.MonitorState := 1;
  FBoard.StartedAt := Now;
  FBoard.IntervalSec := FIntervalSec;
  FBoard.ScanTotal := FBoard.SnapCount;
  FNextRoundAt := Now;
  LogEvent('info', Format('开始监测：%d 个服务 · 每 %d 秒巡检一轮', [FBoard.SnapCount, FIntervalSec]), Now);
  StartRound;
end;

procedure TZMcpHubDashboardForm.StopMonitor;
begin
  if (not FMonitorOn) and (FActiveRound = nil) then Exit;
  FMonitorOn := False;
  FNextRoundAt := 0;
  if FActiveRound <> nil then FActiveRound.Terminate;
  if FBoard <> nil then
    begin
      FBoard.MonitorState := 0;
      FBoard.ScanCurrent := '';
      FBoard.ScanIndex := 0;
    end;
  LogEvent('warn', '监测已停止', Now);
  RenderBoard;
end;

procedure TZMcpHubDashboardForm.OpenSettingsDialog;
var
  d: TZMcpHubSettingsForm;
  res: Integer;
  adv: TZMcpHubForm;
begin
  d := TZMcpHubSettingsForm.Create(nil);
  try
    d.InitDark := FDark;
    d.InitInterval := FIntervalSec;
    d.InitAutoStart := FAutoStart;
    d.InitFullScreen := FStartFullScreen;
    d.DataDirText := FService.Store.DataDir;
    d.SuiteText := FService.Store.SuiteDir;
    d.AgentHubText := FService.Store.AgentHubConfig;
    res := d.ShowModal;
    if res = mrOK then
      begin
        FDark := d.SelectedDark;
        FIntervalSec := d.IntervalSec;
        FAutoStart := d.AutoStart;
        FStartFullScreen := d.StartFull;
        SaveSettings;
        ApplyTheme;
        if FBoard <> nil then
          begin
            FBoard.Dark := FDark;
            FBoard.IntervalSec := FIntervalSec;
          end;
        if FMonitorOn and (FActiveRound = nil) and (FNextRoundAt > 0) then
          FNextRoundAt := Now + FIntervalSec / 86400.0;
        LogEvent('info', Format('设置已保存：%s主题 · 巡检间隔 %d 秒 · 自动开始 %s',
          [IfThen(FDark, '深色', '浅色'), FIntervalSec, IfThen(FAutoStart, '开', '关')]), Now);
        LayoutUi;
        RenderBoard;
      end;
    if d.OpenAdvanced then
      begin
        if FActiveRound <> nil then
          MessageDlg('当前巡检仍在收尾，请稍候或先停止监测，再打开高级工作台。', mtInformation, [mbOK], 0)
        else
          begin
            if FMonitorOn then StopMonitor;
            adv := TZMcpHubForm.Create(nil);
            try
              adv.Caption := 'Z-MCP Hub · 高级操作工作台（工具试调 / 接入 / 回滚）';
              adv.ShowModal;
            finally
              adv.Free;
            end;
            if FBoard <> nil then
              begin
                RenderBoard;
              end;
          end;
      end;
  finally
    d.Free;
  end;
end;

procedure TZMcpHubDashboardForm.imgBoardMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if FScene = nil then Exit;
  FScene.PointerDown(X, Y, pbLeft, ssShift in Shift, ssCtrl in Shift, ssAlt in Shift);
  RenderBoard;
end;

procedure TZMcpHubDashboardForm.imgBoardMouseMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if FScene = nil then Exit;
  FScene.PointerMove(X, Y, ssShift in Shift, ssCtrl in Shift, ssAlt in Shift);
  RenderBoard;
end;

procedure TZMcpHubDashboardForm.imgBoardMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if FScene = nil then Exit;
  FScene.PointerUp(X, Y, pbLeft, ssShift in Shift, ssCtrl in Shift, ssAlt in Shift);
  RenderBoard;
end;

procedure TZMcpHubDashboardForm.DoException(Sender: TObject; E: Exception);
var
  tf: TextFile;
  logPath: string;
begin
  try
    logPath := ExtractFilePath(ParamStr(0)) + 'data\ui_error.log';
    ForceDirectories(ExtractFileDir(logPath));
    if not FileExists(logPath) then
      begin
        AssignFile(tf, logPath); Rewrite(tf);
      end
    else
      begin
        AssignFile(tf, logPath); Append(tf);
      end;
    try
      WriteLn(tf, FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + E.ClassName + ': ' + E.Message);
      Flush(tf);
    finally
      CloseFile(tf);
    end;
  except
  end;
  if FBoard <> nil then
    begin
      LogEvent('fail', '界面异常：' + E.Message, Now);
      RenderBoard;
    end;
end;

end.