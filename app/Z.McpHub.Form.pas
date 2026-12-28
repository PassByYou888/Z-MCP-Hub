{ Z-MCP Hub - main LCL form (UI is declared in Z.McpHub.Form.lfm) }

unit Z.McpHub.Form;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, StrUtils, Controls, Forms, StdCtrls, ExtCtrls, Grids, Dialogs,
  Z.McpHub.Theme, Z.McpHub.Types, Z.McpHub.Service, Z.McpHub.Json, Z.McpHub.Config;

type
  TTaskKind = (tkHealthAll, tkHealthOne, tkTools, tkCall, tkApply, tkRollback, tkExport);

  TZMcpHubForm = class;

  TZHubTask = class(TThread)
  private
    FForm: TZMcpHubForm;
  public
    Kind: TTaskKind;
    ServerId: string;
    ToolName: string;
    ArgsJSON: string;
    Confirm: Boolean;
    TimeoutMs: Integer;
    Tools: TList;
    Result: TMcpHubResult;
    procedure Execute; override;
    procedure NotifyDone;
  end;

  TZMcpHubForm = class(TForm)
    pnlTop: TPanel;
    lblLogo: TLabel;
    lblBrand: TLabel;
    lblBrandSub: TLabel;
    sepTop: TPanel;
    lblPageTitle: TLabel;
    lblPageSub: TLabel;
    lblBadgeEngine: TLabel;
    btnRefresh: TButton;
    btnTheme: TButton;
    pnlTopLine: TPanel;
    pnlStatus: TPanel;
    lblStatusDot: TLabel;
    lblStatusLeft: TLabel;
    lblStatusRight: TLabel;
    pnlLeft: TPanel;
    lblServersTitle: TLabel;
    lblServersCount: TLabel;
    btnRediscover: TButton;
    lblLeftHint: TLabel;
    gridServers: TStringGrid;
    lblEmptyHint: TLabel;
    btnHealthAll: TButton;
    btnWire: TButton;
    btnRollback: TButton;
    btnExport: TButton;
    lblLeftFoot: TLabel;
    pnlLeftLine: TPanel;
    pnlRight: TPanel;
    lblDetailName: TLabel;
    lblDetailState: TLabel;
    lblDetailMeta: TLabel;
    lblToolsTitle: TLabel;
    btnLoadTools: TButton;
    lbTools: TListBox;
    lblArgsTitle: TLabel;
    mmArgs: TMemo;
    btnCall: TButton;
    lblResultTitle: TLabel;
    mmResult: TMemo;
    lblLogTitle: TLabel;
    mmLog: TMemo;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure gridServersClick(Sender: TObject);
    procedure btnRefreshClick(Sender: TObject);
    procedure btnRediscoverClick(Sender: TObject);
    procedure btnThemeClick(Sender: TObject);
    procedure btnHealthAllClick(Sender: TObject);
    procedure btnWireClick(Sender: TObject);
    procedure btnRollbackClick(Sender: TObject);
    procedure btnExportClick(Sender: TObject);
    procedure btnLoadToolsClick(Sender: TObject);
    procedure btnCallClick(Sender: TObject);
    procedure lbToolsClick(Sender: TObject);
  private
    FService: TMcpHubService;
    FBusy: Boolean;
    FOptDataDir: string;
    FOptSuite: string;
    FOptAgentHub: string;
    FCurServerId: string;
    FTools: TList;
    FToolNames: TStringList;
    FTask: TZHubTask;
    procedure LoadOptions;
    procedure ApplyTheme;
    procedure ApplyLabelTags;
    procedure SetStatus(const s: string; kind: Integer);
    procedure SetBusy(Busy: Boolean; const what: string);
    procedure RefreshGrid(const keepId: string);
    procedure UpdateDetail;
    function MaskPaths(const s: string): string;
    procedure ClearTools;
    procedure ShowTools(Tools: TList);
    function SelectedServerId: string;
    function SelectedToolName: string;
    procedure StartTask(Kind: TTaskKind; const serverId, toolName, argsJSON: string; confirm: Boolean = False; timeoutMs: Integer = 0);
    procedure TaskDone(Task: TZHubTask);
    procedure ShowResult(const res: TMcpHubResult);
    procedure AppendLog(const s: string);
  public
    procedure DoException(Sender: TObject; E: Exception);
  end;

var
  ZMcpHubForm: TZMcpHubForm;

implementation

{$R *.lfm}

{ ---------------- TZHubTask ---------------- }

procedure TZHubTask.Execute;
begin
  Result.Ok := False;
  Result.Text := '';
  Result.Json := '';
  Tools := nil;
  try
    case Kind of
      tkHealthAll: Result := FForm.FService.HealthCheck('', TimeoutMs);
      tkHealthOne: Result := FForm.FService.HealthCheck(ServerId, TimeoutMs);
      tkTools: Result := FForm.FService.ListTools(ServerId, Tools);
      tkCall: Result := FForm.FService.CallTool(ServerId, ToolName, ArgsJSON, TimeoutMs);
      tkApply: Result := FForm.FService.ConfigApply('z-agenthub', '', ServerId, Confirm);
      tkRollback: Result := FForm.FService.ConfigRollback('z-agenthub', '');
      tkExport: Result := FForm.FService.ExportSnippet(ServerId);
    end;
  except
    on E: Exception do
      begin
        Result.Ok := False;
        Result.Text := 'exception: ' + E.Message;
        Result.Json := '{"ok":false,"error":' + JsonQuote(E.Message) + '}';
      end;
  end;
  Synchronize(NotifyDone);
end;

procedure TZHubTask.NotifyDone;
begin
  if FForm <> nil then
    FForm.TaskDone(Self);
end;

{ ---------------- TZMcpHubForm ---------------- }

procedure TZMcpHubForm.LoadOptions;
var
  i: Integer;
  p: string;
begin
  FOptDataDir := '';
  FOptSuite := '';
  FOptAgentHub := '';
  for i := 1 to ParamCount do
    begin
      p := ParamStr(i);
      if Copy(p, 1, 11) = '--data-dir=' then FOptDataDir := Copy(p, 12, MaxInt)
      else if Copy(p, 1, 8) = '--suite=' then FOptSuite := Copy(p, 9, MaxInt)
      else if Copy(p, 1, 18) = '--agenthub-config=' then FOptAgentHub := Copy(p, 19, MaxInt)
      else if p = '--dark' then CurrentUIThemeDark := True;
    end;
end;

procedure TZMcpHubForm.FormCreate(Sender: TObject);
begin
  LoadOptions;
  SetCurrentTheme(CurrentUIThemeDark);
  FService := TMcpHubService.Create(FOptDataDir, FOptSuite, FOptAgentHub);
  FTools := nil;
  FToolNames := TStringList.Create;
  FCurServerId := '';

  { grid columns }
  gridServers.RowCount := 1;
  gridServers.ColWidths[0] := 178;
  gridServers.ColWidths[1] := 64;
  gridServers.ColWidths[2] := 86;
  gridServers.ColWidths[3] := 56;
  gridServers.Cells[0, 0] := '服务';
  gridServers.Cells[1, 0] := '传输';
  gridServers.Cells[2, 0] := '健康';
  gridServers.Cells[3, 0] := '工具';
  gridServers.DefaultRowHeight := 28;
  gridServers.DoubleBuffered := True;

  ApplyTheme;

  FService.Reload;
  RefreshGrid('');
  AppendLog(Format('启动 · 已发现 %d 个 MCP 服务（suite=%s）', [FService.Store.Servers.Count, FService.Store.SuiteDir]));
  SetStatus(Format('就绪 · 发现 %d 个 MCP 服务，点击「健康检查全部服务」开始验证', [FService.Store.Servers.Count]), 4);
end;

procedure TZMcpHubForm.FormDestroy(Sender: TObject);
begin
  if FTask <> nil then
    begin
      FTask.FForm := nil;
      FTask := nil;
    end;
  ClearTools;
  FToolNames.Free;
  FService.Free;
end;

procedure TZMcpHubForm.DoException(Sender: TObject; E: Exception);
begin
  MessageDlg('发生异常：' + E.Message, mtError, [mbOK], 0);
end;

procedure TZMcpHubForm.ApplyLabelTags;
var
  i: Integer;
  c: TControl;
  o: TObject;
begin
  for i := 0 to ComponentCount - 1 do
    begin
      o := Components[i];
      if o is TLabel then
        begin
          c := TControl(o);
          case c.Tag of
            0: TLabel(c).Font.Color := CurrentTheme.TextPrimary;
            1: TLabel(c).Font.Color := CurrentTheme.TextSecondary;
            2: TLabel(c).Font.Color := CurrentTheme.TextMuted;
            4: TLabel(c).Font.Color := CurrentTheme.Accent;
            6: TLabel(c).Font.Color := CurrentTheme.Accent;
            7: TLabel(c).Font.Color := CurrentTheme.Accent;
          else
            TLabel(c).Font.Color := CurrentTheme.TextPrimary;
          end;
        end;
    end;
end;

procedure TZMcpHubForm.ApplyTheme;
begin
  SetCurrentTheme(CurrentUIThemeDark);
  Color := CurrentTheme.PageBg;
  pnlTop.Color := CurrentTheme.TopBar;
  pnlTopLine.Color := CurrentTheme.Border;
  sepTop.Color := CurrentTheme.Border;
  pnlStatus.Color := CurrentTheme.StatusBg;
  pnlLeft.Color := CurrentTheme.Surface;
  pnlLeftLine.Color := CurrentTheme.Border;
  pnlRight.Color := CurrentTheme.Surface;
  lblLogo.Color := CurrentTheme.AccentSoft;
  lblBadgeEngine.Color := CurrentTheme.AccentSoft;
  ApplyLabelTags;

  gridServers.Color := CurrentTheme.Surface;
  gridServers.FixedColor := CurrentTheme.SurfaceAlt;
  gridServers.Font.Color := CurrentTheme.TextPrimary;

  lbTools.Color := CurrentTheme.SurfaceAlt;
  lbTools.Font.Color := CurrentTheme.TextPrimary;
  mmArgs.Color := CurrentTheme.SurfaceAlt;
  mmArgs.Font.Color := CurrentTheme.TextPrimary;
  mmResult.Color := CurrentTheme.SurfaceAlt;
  mmResult.Font.Color := CurrentTheme.TextPrimary;
  mmLog.Color := CurrentTheme.SurfaceAlt;
  mmLog.Font.Color := CurrentTheme.TextSecondary;
  Repaint;
end;

procedure TZMcpHubForm.SetStatus(const s: string; kind: Integer);
begin
  lblStatusLeft.Caption := s;
  case kind of
    1: lblStatusDot.Font.Color := CurrentTheme.Success;
    2: lblStatusDot.Font.Color := CurrentTheme.Danger;
    3: lblStatusDot.Font.Color := CurrentTheme.Warning;
  else
    lblStatusDot.Font.Color := CurrentTheme.Accent;
  end;
end;

procedure TZMcpHubForm.AppendLog(const s: string);
begin
  if s = '' then exit;
  mmLog.Lines.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + MaskPaths(s));
  mmLog.SelStart := Length(mmLog.Text);
  mmLog.SelLength := 0;
end;

procedure TZMcpHubForm.SetBusy(Busy: Boolean; const what: string);
begin
  FBusy := Busy;
  btnRefresh.Enabled := not Busy;
  btnRediscover.Enabled := not Busy;
  btnHealthAll.Enabled := not Busy;
  btnWire.Enabled := not Busy;
  btnRollback.Enabled := not Busy;
  btnExport.Enabled := not Busy;
  btnLoadTools.Enabled := not Busy;
  btnCall.Enabled := not Busy;
  gridServers.Enabled := not Busy;
  if Busy then
    begin
      Screen.Cursor := crHourGlass;
      if what <> '' then SetStatus(what, 3);
    end
  else
    begin
      Screen.Cursor := crDefault;
      Application.ProcessMessages;
    end;
end;

procedure TZMcpHubForm.RefreshGrid(const keepId: string);
var
  i, idx, okN: Integer;
  e: TMCPServerEntry;
  selId: string;
begin
  selId := keepId;
  if selId = '' then selId := FCurServerId;
  okN := 0;
  gridServers.RowCount := 1 + FService.Store.Servers.Count;
  for i := 0 to FService.Store.Servers.Count - 1 do
    begin
      e := TMCPServerEntry(FService.Store.Servers[i]);
      gridServers.Cells[0, i + 1] := e.Id;
      gridServers.Cells[1, i + 1] := e.Transport;
      if e.Health = 'ok' then
        begin
          gridServers.Cells[2, i + 1] := '正常';
          inc(okN);
        end
      else if e.Health = 'fail' then
        gridServers.Cells[2, i + 1] := '失败'
      else
        gridServers.Cells[2, i + 1] := '待检查';
      if e.ToolCount > 0 then
        gridServers.Cells[3, i + 1] := IntToStr(e.ToolCount)
      else
        gridServers.Cells[3, i + 1] := '-';
    end;
  lblServersCount.Caption := Format('%d 个服务 · %d 正常', [FService.Store.Servers.Count, okN]);
  lblEmptyHint.Visible := FService.Store.Servers.Count = 0;
  gridServers.Visible := FService.Store.Servers.Count > 0;

  idx := -1;
  if selId <> '' then
    begin
      for i := 0 to FService.Store.Servers.Count - 1 do
        if SameText(TMCPServerEntry(FService.Store.Servers[i]).Id, selId) then
          begin
            idx := i;
            break;
          end;
    end;
  if (idx < 0) and (FService.Store.Servers.Count > 0) then idx := 0;
  if idx >= 0 then
    begin
      gridServers.Row := idx + 1;
      FCurServerId := TMCPServerEntry(FService.Store.Servers[idx]).Id;
    end
  else
    FCurServerId := '';
  UpdateDetail;
end;

function TZMcpHubForm.SelectedServerId: string;
var
  r: Integer;
begin
  Result := '';
  if FService = nil then exit;
  r := gridServers.Row - 1;
  if (r >= 0) and (r < FService.Store.Servers.Count) then
    Result := TMCPServerEntry(FService.Store.Servers[r]).Id;
end;

function TZMcpHubForm.SelectedToolName: string;
begin
  Result := '';
  if (lbTools.ItemIndex >= 0) and (lbTools.ItemIndex < FToolNames.Count) then
    Result := FToolNames[lbTools.ItemIndex];
end;

procedure TZMcpHubForm.ClearTools;
var
  i: Integer;
begin
  lbTools.Items.Clear;
  FToolNames.Clear;
  if FTools <> nil then
    begin
      for i := 0 to FTools.Count - 1 do
        TMCPToolDef(FTools[i]).Free;
      FTools.Free;
      FTools := nil;
    end;
end;

procedure TZMcpHubForm.ShowTools(Tools: TList);
var
  i: Integer;
  td: TMCPToolDef;
  d: string;
begin
  ClearTools;
  FTools := Tools;
  for i := 0 to FTools.Count - 1 do
    begin
      td := TMCPToolDef(FTools[i]);
      FToolNames.Add(td.Name);
      d := StringReplace(td.Description, #13#10, ' ', [rfReplaceAll]);
      d := StringReplace(d, #10, ' ', [rfReplaceAll]);
      if Length(d) > 86 then d := Copy(d, 1, 84) + '…';
      lbTools.Items.Add(td.Name + '  —  ' + d);
    end;
  if lbTools.Items.Count > 0 then
    begin
      lbTools.ItemIndex := 0;
      lbToolsClick(nil);
    end;
end;

function TZMcpHubForm.MaskPaths(const s: string): string;
var
  base, esc: string;
  r: string;
begin
  r := s;
  if FService = nil then exit(r);
  base := ExcludeTrailingPathDelimiter(FService.Store.DataDir);
  if base <> '' then
    begin
      esc := StringReplace(base, '\', '\\', [rfReplaceAll]);
      r := StringReplace(r, esc + '\\', '<data>', [rfReplaceAll]);
      r := StringReplace(r, base + '\', '<data>\', [rfReplaceAll]);
    end;
  base := ExcludeTrailingPathDelimiter(FService.Store.SuiteDir);
  if base <> '' then
    begin
      esc := StringReplace(base, '\', '\\', [rfReplaceAll]);
      r := StringReplace(r, esc + '\\', '<ZToolBox>', [rfReplaceAll]);
      r := StringReplace(r, base + '\', '<ZToolBox>\', [rfReplaceAll]);
    end;
  if FService.Store.AgentHubConfig <> '' then
    begin
      base := ExcludeTrailingPathDelimiter(ExtractFileDir(FService.Store.AgentHubConfig));
      if base <> '' then
        begin
          esc := StringReplace(base, '\', '\\', [rfReplaceAll]);
          r := StringReplace(r, esc + '\\', '<Z-AgentHub>', [rfReplaceAll]);
          r := StringReplace(r, base + '\', '<Z-AgentHub>\', [rfReplaceAll]);
        end;
    end;
  Result := r;
end;

procedure TZMcpHubForm.UpdateDetail;
var
  e: TMCPServerEntry;
  meta: string;
  wired: string;
begin
  e := nil;
  if (FService <> nil) and (FCurServerId <> '') then
    e := FService.Store.FindServer(FCurServerId);
  if e = nil then
    begin
      lblDetailName.Caption := '选择一个 MCP 服务';
      lblDetailState.Caption := '未选择';
      lblDetailState.Font.Color := CurrentTheme.TextMuted;
      lblDetailMeta.Caption := '左侧列表选择一个服务后，这里显示命令、来源与健康状态。';
      Exit;
    end;
  lblDetailName.Caption := e.Id + ' · ' + e.Name;
  if e.Health = 'ok' then
    begin
      lblDetailState.Caption := Format('● 正常 · %d ms · %d 工具', [e.HealthMs, e.ToolCount]);
      lblDetailState.Font.Color := CurrentTheme.Success;
    end
  else if e.Health = 'fail' then
    begin
      lblDetailState.Caption := '● 失败 · ' + e.HealthError;
      lblDetailState.Font.Color := CurrentTheme.Danger;
    end
  else
    begin
      lblDetailState.Caption := '○ 待检查';
      lblDetailState.Font.Color := CurrentTheme.TextMuted;
    end;
  wired := e.WiredClients;
  if wired = '' then wired := '未接入任何客户端';
  meta := '来源: ' + e.Source + ' · 传输: ' + e.Transport + ' · 超时: ' + IntToStr(e.TimeoutSec) + 's · 已接入: ' + wired + #13#10 +
    '命令: ' + MaskPaths(e.CommandForDisplay) + #13#10 +
    'CWD: ' + MaskPaths(e.Cwd);
  if e.ServerName <> '' then
    meta := meta + ' · 服务端: ' + e.ServerName + ' ' + e.ServerVersion + ' (' + e.ProtocolVersion + ')';
  if e.Notes <> '' then
    meta := meta + #13#10 + '备注: ' + e.Notes;
  lblDetailMeta.Caption := meta;
end;

procedure TZMcpHubForm.gridServersClick(Sender: TObject);
var
  id: string;
begin
  if FBusy then exit;
  id := SelectedServerId;
  if id = FCurServerId then exit;
  FCurServerId := id;
  ClearTools;
  UpdateDetail;
  mmArgs.Text := '{}';
  mmResult.Text := '';
  SetStatus('已选择 ' + FCurServerId, 4);
end;

procedure TZMcpHubForm.btnRefreshClick(Sender: TObject);
begin
  if FBusy then exit;
  FService.Reload;
  RefreshGrid('');
  AppendLog(Format('发现: %d 个服务（suite=%s, agenthub=%s）',
    [FService.Store.Servers.Count, FService.Store.SuiteDir, FService.Store.AgentHubConfig]));
  SetStatus(Format('发现 %d 个 MCP 服务', [FService.Store.Servers.Count]), 4);
end;

procedure TZMcpHubForm.btnRediscoverClick(Sender: TObject);
begin
  btnRefreshClick(Sender);
end;

procedure TZMcpHubForm.btnThemeClick(Sender: TObject);
begin
  CurrentUIThemeDark := not CurrentUIThemeDark;
  ApplyTheme;
  SetStatus('已切换主题: ' + IfThen(CurrentUIThemeDark, '深色', '浅色'), 4);
end;

procedure TZMcpHubForm.btnHealthAllClick(Sender: TObject);
begin
  StartTask(tkHealthAll, '', '', '');
end;

procedure TZMcpHubForm.btnLoadToolsClick(Sender: TObject);
var
  id: string;
begin
  id := SelectedServerId;
  if id = '' then
    begin
      SetStatus('请先在左侧选择一个服务', 3);
      exit;
    end;
  StartTask(tkTools, id, '', '');
end;

procedure TZMcpHubForm.btnCallClick(Sender: TObject);
var
  id, tool, args: string;
begin
  id := SelectedServerId;
  if id = '' then
    begin
      SetStatus('请先在左侧选择一个服务', 3);
      exit;
    end;
  tool := SelectedToolName;
  if tool = '' then
    begin
      SetStatus('请先点击「读取工具列表」并在工具列表中选择一个工具', 3);
      exit;
    end;
  args := Trim(mmArgs.Text);
  if args = '' then args := '{}';
  StartTask(tkCall, id, tool, args);
end;

procedure TZMcpHubForm.btnWireClick(Sender: TObject);
var
  id, path, previewText: string;
  res: TMcpHubResult;
begin
  if FBusy then exit;
  id := SelectedServerId;
  if id = '' then
    begin
      SetStatus('请先在左侧选择一个服务', 3);
      exit;
    end;
  res := FService.ConfigPreview('z-agenthub', '', id);
  previewText := res.Json;
  mmResult.Text := previewText;
  AppendLog('配置预览: ' + res.Text);
  path := TMcpHubConfigAdapter.ResolvePath('z-agenthub', '', FService.Store.SuiteDir);
  if not res.Ok then
    begin
      SetStatus('预览失败: ' + res.Text, 2);
      MessageDlg('预览失败：' + res.Text, mtWarning, [mbOK], 0);
      exit;
    end;
  if MessageDlg(Format('将把 %s 写入 Z-AgentHub 配置：'#13#10'%s'#13#10#13#10 +
    '写入前会自动备份，可随时用「回滚最近一次接入」恢复。确认写入？', [id, path]),
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then
    begin
      SetStatus('已取消接入', 4);
      exit;
    end;
  StartTask(tkApply, id, '', '', True);
end;

procedure TZMcpHubForm.btnRollbackClick(Sender: TObject);
var
  path: string;
begin
  if FBusy then exit;
  path := TMcpHubConfigAdapter.ResolvePath('z-agenthub', '', FService.Store.SuiteDir);
  if path = '' then
    begin
      SetStatus('未找到 Z-AgentHub 配置文件', 2);
      exit;
    end;
  if MessageDlg('将用最近一次备份恢复 Z-AgentHub 配置：'#13#10 + path + #13#10#13#10'确认回滚？',
    mtConfirmation, [mbYes, mbNo], 0) <> mrYes then exit;
  StartTask(tkRollback, '', '', '');
end;

procedure TZMcpHubForm.btnExportClick(Sender: TObject);
var
  id: string;
begin
  if FBusy then exit;
  id := SelectedServerId;
  if id = '' then
    begin
      SetStatus('请先在左侧选择一个服务', 3);
      exit;
    end;
  StartTask(tkExport, id, '', '');
end;

procedure TZMcpHubForm.lbToolsClick(Sender: TObject);
var
  i: Integer;
begin
  if Sender = nil then exit;
  i := lbTools.ItemIndex;
  if (i >= 0) and (FTools <> nil) and (i < FTools.Count) then
    begin
      mmResult.Text := TMCPToolDef(FTools[i]).Name + #13#10 + TMCPToolDef(FTools[i]).Description + #13#10#13#10 +
        'inputSchema:'#13#10 + TMCPToolDef(FTools[i]).InputSchema;
      if Trim(TMCPToolDef(FTools[i]).InputSchema) <> '' then
        mmArgs.Text := TMCPToolDef(FTools[i]).InputSchema;
    end;
end;

procedure TZMcpHubForm.StartTask(Kind: TTaskKind; const serverId, toolName, argsJSON: string;
  confirm: Boolean; timeoutMs: Integer);
var
  t: TZHubTask;
  what: string;
begin
  if FBusy then exit;
  what := '执行中…';
  case Kind of
    tkHealthAll: what := '正在健康检查全部服务（initialize + tools/list）…';
    tkHealthOne: what := '正在检查 ' + serverId + ' …';
    tkTools: what := '正在读取 ' + serverId + ' 的工具列表…';
    tkCall: what := '正在调用 ' + serverId + '.' + toolName + ' …';
    tkApply: what := '正在写入 Z-AgentHub 配置…';
    tkRollback: what := '正在回滚配置…';
    tkExport: what := '正在导出片段…';
  end;
  SetBusy(True, what);
  t := TZHubTask.Create(True);
  t.FreeOnTerminate := True;
  t.FForm := Self;
  t.Kind := Kind;
  t.ServerId := serverId;
  t.ToolName := toolName;
  t.ArgsJSON := argsJSON;
  t.Confirm := confirm;
  t.TimeoutMs := timeoutMs;
  FTask := t;
  t.Start;
end;

procedure TZMcpHubForm.ShowResult(const res: TMcpHubResult);
begin
  if Trim(res.Json) <> '' then mmResult.Text := MaskPaths(res.Json) else mmResult.Text := MaskPaths(res.Text);
end;

procedure TZMcpHubForm.TaskDone(Task: TZHubTask);
var
  keepId: string;
  res: TMcpHubResult;
  i: Integer;
begin
  res := Task.Result;
  keepId := FCurServerId;
  ShowResult(res);
  AppendLog(res.Text);
  case Task.Kind of
    tkHealthAll, tkHealthOne:
      begin
        RefreshGrid(keepId);
        if res.Ok then
          begin
            if Pos('0 failed', res.Text) > 0 then SetStatus(res.Text, 1)
            else SetStatus(res.Text, 3);
          end
        else SetStatus(res.Text, 2);
      end;
    tkTools:
      begin
        if res.Ok and (Task.Tools <> nil) then
          begin
            ShowTools(Task.Tools);
            Task.Tools := nil; { ownership moved to form }
            RefreshGrid(keepId);
            SetStatus(res.Text, 1);
          end
        else SetStatus('读取工具失败: ' + res.Text, 2);
      end;
    tkCall:
      begin
        if not res.Ok then SetStatus('调用失败: ' + res.Text, 2)
        else SetStatus(res.Text, 1);
      end;
    tkApply, tkRollback:
      begin
        RefreshGrid(keepId);
        if res.Ok then SetStatus(res.Text, 1) else SetStatus(res.Text, 2);
      end;
    tkExport:
      begin
        if res.Ok then SetStatus(res.Text, 1) else SetStatus(res.Text, 2);
      end;
  end;
  SetBusy(False, '');
  FTask := nil;
  if Task.Tools <> nil then
    begin
      for i := 0 to Task.Tools.Count - 1 do
        TMCPToolDef(Task.Tools[i]).Free;
      Task.Tools.Free;
    end;
end;

end.
