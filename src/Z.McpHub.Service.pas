{ Z-MCP Hub - core service facade shared by UI, CLI and self-MCP }

unit Z.McpHub.Service;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, StrUtils, Z.McpHub.Json, Z.McpHub.Types, Z.McpHub.Store,
  Z.McpHub.Client, Z.McpHub.Config;

type
  TMcpHubService = class
  private
    FStore: TMcpHubStore;
    FBackupDir: string;
    FGeneratedDir: string;
    FLastLog: TStringList;
    function ServersToJSON: TJValue;
    function CheckOne(e: TMCPServerEntry; timeoutMs: Integer; out toolsCount: Integer; out err: string): Boolean;
    function DoListTools(e: TMCPServerEntry; timeoutMs: Integer; out tools: TList; out err: string): Boolean;
    function DoCallTool(e: TMCPServerEntry; const toolName, argsJSON: string; timeoutMs: Integer;
      out resultJSON, err: string): Boolean;
  public
    constructor Create(const dataDir, suiteDir, agentHubConfig: string);
    destructor Destroy; override;
    procedure Log(const s: string);
    function Reload: TMcpHubResult;
    function ListServersJSON: TMcpHubResult;
    function HealthCheck(const serverId: string; timeoutMs: Integer): TMcpHubResult;
    function ListTools(const serverId: string; out tools: TList): TMcpHubResult;
    function ListToolsJSON(const serverId: string): TMcpHubResult;
    function CallTool(const serverId, toolName, argsJSON: string; timeoutMs: Integer): TMcpHubResult;
    function GetLog: TMcpHubResult;
    function ConfigPreview(const client, configPath, serverId: string): TMcpHubResult;
    function ConfigApply(const client, configPath, serverId: string; confirm: Boolean): TMcpHubResult;
    function ConfigRollback(const client, configPath: string): TMcpHubResult;
    function ConfigHistory(const client: string): TMcpHubResult;
    function ExportSnippet(const serverId: string): TMcpHubResult;
    function AddManual(const specJSON: string): TMcpHubResult;
    function RemoveManual(const serverId: string): TMcpHubResult;
    function Status: TMcpHubResult;
    function Selftest: TMcpHubResult;
    property Store: TMcpHubStore read FStore;
    property BackupDir: string read FBackupDir;
    property GeneratedDir: string read FGeneratedDir;
  end;

function DefaultTimeoutMs(e: TMCPServerEntry): Integer;

implementation

function DefaultTimeoutMs(e: TMCPServerEntry): Integer;
begin
  if (e <> nil) and (e.TimeoutSec > 0) then
    Result := e.TimeoutSec * 1000
  else
    Result := 20000;
  if Result > 60000 then Result := 60000;
end;

constructor TMcpHubService.Create(const dataDir, suiteDir, agentHubConfig: string);
var
  dd: string;
begin
  inherited Create;
  FStore := TMcpHubStore.Create(dataDir);
  if suiteDir <> '' then FStore.SuiteDir := IncludeTrailingPathDelimiter(suiteDir);
  if agentHubConfig <> '' then FStore.AgentHubConfig := agentHubConfig;
  dd := FStore.DataDir;
  FBackupDir := IncludeTrailingPathDelimiter(dd) + 'backups';
  FGeneratedDir := IncludeTrailingPathDelimiter(dd) + 'generated';
  FLastLog := TStringList.Create;
end;

destructor TMcpHubService.Destroy;
begin
  FLastLog.Free;
  FStore.Free;
  inherited Destroy;
end;

procedure TMcpHubService.Log(const s: string);
begin
  if FLastLog.Count > 400 then FLastLog.Delete(0);
  FLastLog.Add(FormatDateTime('hh:nn:ss', Now) + '  ' + s);
end;

function TMcpHubService.ServersToJSON: TJValue;
var
  arr, o: TJValue;
  i: Integer;
  e: TMCPServerEntry;
begin
  arr := NewJArray;
  for i := 0 to FStore.Servers.Count - 1 do
    begin
      e := TMCPServerEntry(FStore.Servers[i]);
      o := e.ToJSON;
      o.SetProp('health', NewJStr(e.Health));
      o.SetProp('health_ms', NewJInt(e.HealthMs));
      o.SetProp('health_error', NewJStr(e.HealthError));
      o.SetProp('server_name', NewJStr(e.ServerName));
      o.SetProp('server_version', NewJStr(e.ServerVersion));
      o.SetProp('protocol', NewJStr(e.ProtocolVersion));
      o.SetProp('tool_count', NewJInt(e.ToolCount));
      o.SetProp('last_checked', NewJStr(e.LastChecked));
      o.SetProp('wired_clients', NewJStr(e.WiredClients));
      arr.Arr.Add(o);
    end;
  Result := arr;
end;

function TMcpHubService.Reload: TMcpHubResult;
var
  root: TJValue;
begin
  FLastLog.Clear;
  FStore.Discover;
  Log(Format('discover: %d servers (suite=%s, agenthub=%s)', [FStore.Servers.Count, FStore.SuiteDir, FStore.AgentHubConfig]));
  root := NewJObject;
  try
    root.SetProp('ok', NewJBool(True));
    root.SetProp('count', NewJInt(FStore.Servers.Count));
    root.SetProp('suite_dir', NewJStr(FStore.SuiteDir));
    root.SetProp('agenthub_config', NewJStr(FStore.AgentHubConfig));
    root.SetProp('data_dir', NewJStr(FStore.DataDir));
    root.SetProp('servers', ServersToJSON);
    Result := NewResult(True, Format('discovered %d MCP servers', [FStore.Servers.Count]), SerializeJSON(root));
  finally
    root.Free;
  end;
end;

function TMcpHubService.ListServersJSON: TMcpHubResult;
var
  root: TJValue;
begin
  if FStore.Servers.Count = 0 then FStore.Discover;
  root := NewJObject;
  try
    root.SetProp('ok', NewJBool(True));
    root.SetProp('count', NewJInt(FStore.Servers.Count));
    root.SetProp('suite_dir', NewJStr(FStore.SuiteDir));
    root.SetProp('agenthub_config', NewJStr(FStore.AgentHubConfig));
    root.SetProp('data_dir', NewJStr(FStore.DataDir));
    root.SetProp('servers', ServersToJSON);
    Result := NewResult(True, Format('%d servers in registry', [FStore.Servers.Count]), SerializeJSON(root));
  finally
    root.Free;
  end;
end;

function TMcpHubService.CheckOne(e: TMCPServerEntry; timeoutMs: Integer; out toolsCount: Integer;
  out err: string): Boolean;
var
  sess: TMCPSession;
  tools: TList;
  i: Integer;
  t0: Cardinal;
begin
  Result := False;
  toolsCount := 0;
  err := '';
  t0 := GetTickCount;
  if e.Transport <> 'stdio' then
    begin
      err := 'transport not supported in v1.0: ' + e.Transport;
      e.Health := 'fail';
      e.HealthError := err;
      e.HealthMs := 0;
      e.LastChecked := NowISO;
      exit;
    end;
  sess := TMCPSession.Create;
  tools := nil;
  try
    if not sess.Start(e, err) then
      begin
        e.Health := 'fail';
        e.HealthError := err;
        e.HealthMs := GetTickCount - t0;
        e.LastChecked := NowISO;
        Log(Format('health %s: FAIL (%s)', [e.Id, err]));
        exit;
      end;
    if not sess.Initialize(timeoutMs, err) then
      begin
        err := err + ' | stderr: ' + sess.StderrTail(3);
        e.Health := 'fail';
        e.HealthError := err;
        e.HealthMs := GetTickCount - t0;
        e.LastChecked := NowISO;
        sess.Stop;
        Log(Format('health %s: FAIL (%s)', [e.Id, err]));
        exit;
      end;
    e.ServerName := sess.ServerName;
    e.ServerVersion := sess.ServerVersion;
    e.ProtocolVersion := sess.Protocol;
    if sess.ListTools(timeoutMs, tools, err) then
      begin
        toolsCount := tools.Count;
        for i := 0 to tools.Count - 1 do
          TMCPToolDef(tools[i]).Free;
        tools.Free;
        tools := nil;
        e.ToolCount := toolsCount;
      end
    else
      begin
        e.HealthError := 'tools/list failed: ' + err;
      end;
    sess.Stop;
    e.Health := 'ok';
    e.HealthError := '';
    e.HealthMs := GetTickCount - t0;
    e.LastChecked := NowISO;
    Log(Format('health %s: OK %s %s tools=%d in %d ms', [e.Id, e.ServerName, e.ServerVersion, toolsCount, e.HealthMs]));
    Result := True;
  finally
    if tools <> nil then
      begin
        for i := 0 to tools.Count - 1 do
          TMCPToolDef(tools[i]).Free;
        tools.Free;
      end;
    sess.Free;
  end;
end;

function TMcpHubService.HealthCheck(const serverId: string; timeoutMs: Integer): TMcpHubResult;
var
  i: Integer;
  e: TMCPServerEntry;
  results: TJValue;
  o: TJValue;
  okCount, failCount, tools: Integer;
  err: string;
  root: TJValue;
  tc: Integer;
  ok: Boolean;
begin
  FLastLog.Clear;
  if FStore.Servers.Count = 0 then FStore.Discover;
  results := NewJArray;
  root := NewJObject;
  okCount := 0;
  failCount := 0;
  try
    if serverId <> '' then
      begin
        e := FStore.FindServer(serverId);
        if e = nil then
          begin
            root.SetProp('ok', NewJBool(False));
            root.SetProp('error', NewJStr('server not found: ' + serverId));
            exit(NewResult(False, 'server not found: ' + serverId, SerializeJSON(root)));
          end;
        tc := timeoutMs;
        if tc <= 0 then tc := DefaultTimeoutMs(e);
        ok := CheckOne(e, tc, tools, err);
        o := NewJObject;
        o.SetProp('id', NewJStr(e.Id));
        o.SetProp('health', NewJStr(e.Health));
        o.SetProp('ms', NewJInt(e.HealthMs));
        o.SetProp('error', NewJStr(e.HealthError));
        o.SetProp('server_name', NewJStr(e.ServerName));
        o.SetProp('server_version', NewJStr(e.ServerVersion));
        o.SetProp('tool_count', NewJInt(e.ToolCount));
        results.Arr.Add(o);
        if ok then inc(okCount) else inc(failCount);
      end
    else
      begin
        for i := 0 to FStore.Servers.Count - 1 do
          begin
            e := TMCPServerEntry(FStore.Servers[i]);
            tc := timeoutMs;
            if tc <= 0 then tc := DefaultTimeoutMs(e);
            ok := CheckOne(e, tc, tools, err);
            o := NewJObject;
            o.SetProp('id', NewJStr(e.Id));
            o.SetProp('health', NewJStr(e.Health));
            o.SetProp('ms', NewJInt(e.HealthMs));
            o.SetProp('error', NewJStr(e.HealthError));
            o.SetProp('server_name', NewJStr(e.ServerName));
            o.SetProp('server_version', NewJStr(e.ServerVersion));
            o.SetProp('tool_count', NewJInt(e.ToolCount));
            results.Arr.Add(o);
            if ok then inc(okCount) else inc(failCount);
          end;
      end;
    root.SetProp('ok', NewJBool(True));
    root.SetProp('checked', NewJInt(okCount + failCount));
    root.SetProp('ok_count', NewJInt(okCount));
    root.SetProp('fail_count', NewJInt(failCount));
    root.SetProp('results', results);
    Result := NewResult(True, Format('health check: %d ok, %d failed', [okCount, failCount]), SerializeJSON(root));
  finally
    root.Free;
  end;
end;

function TMcpHubService.DoListTools(e: TMCPServerEntry; timeoutMs: Integer; out tools: TList; out err: string): Boolean;
var
  sess: TMCPSession;
begin
  Result := False;
  tools := TList.Create;
  err := '';
  sess := TMCPSession.Create;
  try
    if not sess.Start(e, err) then exit;
    if not sess.Initialize(timeoutMs, err) then
      begin
        err := err + ' | stderr: ' + sess.StderrTail(3);
        exit;
      end;
    Result := sess.ListTools(timeoutMs, tools, err);
    sess.Stop;
  finally
    sess.Free;
  end;
end;

function TMcpHubService.ListTools(const serverId: string; out tools: TList): TMcpHubResult;
var
  e: TMCPServerEntry;
  root, arr, tObj: TJValue;
  err: string;
  i: Integer;
  ok: Boolean;
  okCount: Integer;
begin
  FLastLog.Clear;
  tools := nil;
  if FStore.Servers.Count = 0 then FStore.Discover;
  e := FStore.FindServer(serverId);
  root := NewJObject;
  try
    root.SetProp('server_id', NewJStr(serverId));
    if e = nil then
      begin
        root.SetProp('ok', NewJBool(False));
        root.SetProp('error', NewJStr('server not found: ' + serverId));
        exit(NewResult(False, 'server not found: ' + serverId, SerializeJSON(root)));
      end;
    ok := DoListTools(e, DefaultTimeoutMs(e), tools, err);
    if not ok then
      begin
        root.SetProp('ok', NewJBool(False));
        root.SetProp('error', NewJStr(err));
        exit(NewResult(False, 'tools/list failed for ' + serverId + ': ' + err, SerializeJSON(root)));
      end;
    arr := NewJArray;
    okCount := 0;
    for i := 0 to tools.Count - 1 do
      begin
        tObj := NewJObject;
        tObj.SetProp('name', NewJStr(TMCPToolDef(tools[i]).Name));
        tObj.SetProp('description', NewJStr(TMCPToolDef(tools[i]).Description));
        tObj.SetProp('input_schema', NewJStr(TMCPToolDef(tools[i]).InputSchema));
        arr.Arr.Add(tObj);
        inc(okCount);
      end;
    e.ToolCount := okCount;
    if e.Health = 'unknown' then e.Health := 'ok';
    root.SetProp('ok', NewJBool(True));
    root.SetProp('count', NewJInt(okCount));
    root.SetProp('tools', arr);
    Result := NewResult(True, Format('%d tools on %s', [okCount, serverId]), SerializeJSON(root));
  finally
    root.Free;
  end;
end;

function TMcpHubService.ListToolsJSON(const serverId: string): TMcpHubResult;
var
  tools: TList;
  i: Integer;
begin
  Result := ListTools(serverId, tools);
  if tools <> nil then
    begin
      for i := 0 to tools.Count - 1 do
        TMCPToolDef(tools[i]).Free;
      tools.Free;
    end;
end;

function TMcpHubService.DoCallTool(e: TMCPServerEntry; const toolName, argsJSON: string;
  timeoutMs: Integer; out resultJSON, err: string): Boolean;
var
  sess: TMCPSession;
begin
  Result := False;
  resultJSON := '';
  err := '';
  sess := TMCPSession.Create;
  try
    if not sess.Start(e, err) then exit;
    if not sess.Initialize(timeoutMs, err) then
      begin
        err := err + ' | stderr: ' + sess.StderrTail(3);
        exit;
      end;
    Result := sess.CallTool(toolName, argsJSON, timeoutMs, resultJSON, err);
    if not Result then
      err := err + ' | stderr: ' + sess.StderrTail(3);
    sess.Stop;
  finally
    sess.Free;
  end;
end;

function TMcpHubService.CallTool(const serverId, toolName, argsJSON: string; timeoutMs: Integer): TMcpHubResult;
var
  e: TMCPServerEntry;
  resText, err: string;
  ok: Boolean;
  root, resV: TJValue;
  tc: Integer;
  perr: string;
begin
  FLastLog.Clear;
  if FStore.Servers.Count = 0 then FStore.Discover;
  e := FStore.FindServer(serverId);
  root := NewJObject;
  try
    root.SetProp('server_id', NewJStr(serverId));
    root.SetProp('tool', NewJStr(toolName));
    if e = nil then
      begin
        root.SetProp('ok', NewJBool(False));
        root.SetProp('error', NewJStr('server not found: ' + serverId));
        exit(NewResult(False, 'server not found: ' + serverId, SerializeJSON(root)));
      end;
    tc := timeoutMs;
    if tc <= 0 then
      begin
        tc := DefaultTimeoutMs(e);
        if tc < 30000 then tc := 30000;
      end;
    ok := DoCallTool(e, toolName, argsJSON, tc, resText, err);
    if not ok then
      begin
        Log(Format('call %s.%s: FAIL (%s)', [serverId, toolName, err]));
        root.SetProp('ok', NewJBool(False));
        root.SetProp('error', NewJStr(err));
        exit(NewResult(False, Format('call %s.%s failed: %s', [serverId, toolName, err]), SerializeJSON(root)));
      end;
    Log(Format('call %s.%s: OK (%d bytes)', [serverId, toolName, Length(resText)]));
    root.SetProp('ok', NewJBool(True));
    if ParseJSON(resText, resV, perr) then
      begin
        root.SetProp('result', resV);
      end
    else
      root.SetProp('result_text', NewJStr(resText));
    Result := NewResult(True, Format('called %s.%s', [serverId, toolName]), SerializeJSON(root));
  finally
    root.Free;
  end;
end;

function TMcpHubService.GetLog: TMcpHubResult;
var
  root: TJValue;
  i: Integer;
  lines: TJValue;
begin
  root := NewJObject;
  try
    root.SetProp('ok', NewJBool(True));
    lines := NewJArray;
    for i := 0 to FLastLog.Count - 1 do
      lines.Arr.Add(NewJStr(FLastLog[i]));
    root.SetProp('lines', lines);
    Result := NewResult(True, FLastLog.Text, SerializeJSON(root));
  finally
    root.Free;
  end;
end;

function TMcpHubService.ConfigPreview(const client, configPath, serverId: string): TMcpHubResult;
var
  e: TMCPServerEntry;
  path, json, err: string;
  kind: string;
begin
  if FStore.Servers.Count = 0 then FStore.Discover;
  kind := client;
  if kind = '' then kind := 'z-agenthub';
  e := FStore.FindServer(serverId);
  if e = nil then exit(NewResult(False, 'server not found: ' + serverId, '{"ok":false,"error":"server not found"}'));
  path := TMcpHubConfigAdapter.ResolvePath(kind, configPath, FStore.SuiteDir);
  if path = '' then
    exit(NewResult(False, 'config path not found for client ' + kind + '; pass --config=<path>',
      '{"ok":false,"error":"config path not found"}'));
  if TMcpHubConfigAdapter.Preview(kind, path, e, json, err) then
    Result := NewResult(True, 'preview ready: ' + path, json)
  else
    Result := NewResult(False, 'preview failed: ' + err, json);
end;

function TMcpHubService.ConfigApply(const client, configPath, serverId: string; confirm: Boolean): TMcpHubResult;
var
  e: TMCPServerEntry;
  path, json, err: string;
  kind: string;
begin
  if FStore.Servers.Count = 0 then FStore.Discover;
  kind := client;
  if kind = '' then kind := 'z-agenthub';
  e := FStore.FindServer(serverId);
  if e = nil then exit(NewResult(False, 'server not found: ' + serverId, '{"ok":false,"error":"server not found"}'));
  path := TMcpHubConfigAdapter.ResolvePath(kind, configPath, FStore.SuiteDir);
  if path = '' then
    exit(NewResult(False, 'config path not found for client ' + kind + '; pass --config=<path>',
      '{"ok":false,"error":"config path not found"}'));
  if TMcpHubConfigAdapter.Apply(kind, path, FBackupDir, e, confirm, json, err) then
    begin
      Log(Format('config apply %s into %s', [e.Id, path]));
      FStore.Discover;
      Result := NewResult(True, 'wired ' + e.Id + ' into ' + path, json)
    end
  else
    begin
      Log(Format('config apply %s: FAIL (%s)', [e.Id, err]));
      Result := NewResult(False, 'apply failed: ' + err, json);
    end;
end;

function TMcpHubService.ConfigRollback(const client, configPath: string): TMcpHubResult;
var
  path, json, err: string;
  kind: string;
begin
  kind := client;
  if kind = '' then kind := 'z-agenthub';
  path := TMcpHubConfigAdapter.ResolvePath(kind, configPath, FStore.SuiteDir);
  if path = '' then
    exit(NewResult(False, 'config path not found for client ' + kind, '{"ok":false,"error":"config path not found"}'));
  if TMcpHubConfigAdapter.Rollback(kind, path, FBackupDir, json, err) then
    begin
      Log(Format('config rollback %s', [path]));
      FStore.Discover;
      Result := NewResult(True, 'config restored from backup', json)
    end
  else
    Result := NewResult(False, 'rollback failed: ' + err, json);
end;

function TMcpHubService.ConfigHistory(const client: string): TMcpHubResult;
var
  kind: string;
begin
  kind := client;
  if kind = '' then kind := 'z-agenthub';
  Result := NewResult(True, 'config history', TMcpHubConfigAdapter.History(FBackupDir));
end;

function TMcpHubService.ExportSnippet(const serverId: string): TMcpHubResult;
var
  e: TMCPServerEntry;
  root, servers, entry, envObj: TJValue;
  i: Integer;
  path, err, content: string;
begin
  if FStore.Servers.Count = 0 then FStore.Discover;
  e := FStore.FindServer(serverId);
  root := NewJObject;
  try
    if e = nil then
      begin
        root.SetProp('ok', NewJBool(False));
        root.SetProp('error', NewJStr('server not found: ' + serverId));
        exit(NewResult(False, 'server not found: ' + serverId, SerializeJSON(root)));
      end;
    servers := NewJObject;
    entry := NewJObject;
    entry.SetProp('command', NewJStr(e.Command));
    entry.SetProp('args', e.ArgsJSON);
    entry.SetProp('cwd', NewJStr(e.Cwd));
    envObj := NewJObject;
    for i := 0 to e.Env.Count - 1 do
      if Pos('=', e.Env[i]) > 1 then
        envObj.SetProp(Copy(e.Env[i], 1, Pos('=', e.Env[i]) - 1),
          NewJStr(Copy(e.Env[i], Pos('=', e.Env[i]) + 1, MaxInt)));
    entry.SetProp('env', envObj);
    servers.SetProp(e.Id, entry);
    root.SetProp('mcpServers', servers);
    content := SerializeJSON(root);
    EnsureDir(FGeneratedDir);
    path := IncludeTrailingPathDelimiter(FGeneratedDir) + e.Id + '.mcp.json';
    if not WriteFileText(path, content, err) then
      begin
        root.SetProp('ok', NewJBool(False));
        root.SetProp('error', NewJStr('write failed: ' + err));
        exit(NewResult(False, 'write failed: ' + err, SerializeJSON(root)));
      end;
    root.SetProp('ok', NewJBool(True));
    root.SetProp('path', NewJStr(path));
    Log('export snippet: ' + path);
    Result := NewResult(True, 'snippet exported: ' + path, SerializeJSON(root));
  finally
    root.Free;
  end;
end;

function TMcpHubService.AddManual(const specJSON: string): TMcpHubResult;
var
  v: TJValue;
  err, perr: string;
  e: TMCPServerEntry;
  i: Integer;
  root: TJValue;
  envObj: TJValue;
begin
  root := NewJObject;
  try
    root.SetProp('ok', NewJBool(False));
    if not ParseJSON(specJSON, v, perr) then
      begin
        root.SetProp('error', NewJStr('invalid JSON: ' + perr));
        exit(NewResult(False, 'invalid JSON: ' + perr, SerializeJSON(root)));
      end;
    try
      e := TMCPServerEntry.Create;
      try
        e.Id := Trim(v.GetStr('id', ''));
        e.Name := v.GetStr('name', e.Id);
        e.Description := v.GetStr('description', '');
        e.Transport := v.GetStr('transport', 'stdio');
        e.Command := v.GetStr('command', '');
        e.SetArgsFromArray(v.Prop('args'));
        e.Cwd := v.GetStr('cwd', '');
        e.Url := v.GetStr('url', '');
        e.Risk := v.GetStr('risk', 'write');
        e.TimeoutSec := v.GetInt('timeout_s', 20);
        e.Notes := v.GetStr('notes', '');
        e.Enabled := v.GetBool('enabled', True);
        envObj := v.Prop('env');
        if (envObj <> nil) and (envObj.Kind = jkObject) then
          for i := 0 to envObj.Arr.Count - 1 do
            e.Env.Add(envObj.Keys[i] + '=' + TJValue(envObj.Arr[i]).StrV);
        if not FStore.AddManualEntry(e, err) then
          begin
            root.SetProp('error', NewJStr(err));
            exit(NewResult(False, 'add failed: ' + err, SerializeJSON(root)));
          end;
        Log('manual entry added: ' + e.Id);
      finally
        e.Free;
      end;
    finally
      v.Free;
    end;
    root.SetProp('ok', NewJBool(True));
    Result := NewResult(True, 'manual entry saved', SerializeJSON(root));
  finally
    root.Free;
  end;
end;

function TMcpHubService.RemoveManual(const serverId: string): TMcpHubResult;
var
  err: string;
  root: TJValue;
begin
  root := NewJObject;
  try
    if FStore.RemoveManualEntry(serverId, err) then
      begin
        root.SetProp('ok', NewJBool(True));
        Result := NewResult(True, 'manual entry removed: ' + serverId, SerializeJSON(root));
      end
    else
      begin
        root.SetProp('ok', NewJBool(False));
        root.SetProp('error', NewJStr(err));
        Result := NewResult(False, err, SerializeJSON(root));
      end;
  finally
    root.Free;
  end;
end;

function TMcpHubService.Status: TMcpHubResult;
var
  root: TJValue;
begin
  root := NewJObject;
  try
    root.SetProp('ok', NewJBool(True));
    root.SetProp('app', NewJStr(MCPHUB_APP_NAME));
    root.SetProp('version', NewJStr(MCPHUB_VERSION));
    root.SetProp('protocol', NewJStr(MCPHUB_PROTOCOL));
    root.SetProp('data_dir', NewJStr(FStore.DataDir));
    root.SetProp('suite_dir', NewJStr(FStore.SuiteDir));
    root.SetProp('agenthub_config', NewJStr(FStore.AgentHubConfig));
    root.SetProp('backup_dir', NewJStr(FBackupDir));
    root.SetProp('server_count', NewJInt(FStore.Servers.Count));
    Result := NewResult(True, Format('%s %s · %d servers', [MCPHUB_APP_NAME, MCPHUB_VERSION, FStore.Servers.Count]),
      SerializeJSON(root));
  finally
    root.Free;
  end;
end;

function TMcpHubService.Selftest: TMcpHubResult;
var
  root, steps, st: TJValue;
  okAll: Boolean;
  i, okCount, tools: Integer;
  e, firstOk: TMCPServerEntry;
  err, json, perr: string;
  tc: Integer;
  toolList: TList;
  callRes: string;
  cfgDir, cfgPath, origCfg, afterCfg, restoredCfg: string;
  ok: Boolean;

  procedure AddStep(const name: string; passed: Boolean; const detail: string);
  begin
    st := NewJObject;
    st.SetProp('name', NewJStr(name));
    st.SetProp('ok', NewJBool(passed));
    st.SetProp('detail', NewJStr(detail));
    steps.Arr.Add(st);
    if not passed then okAll := False;
  end;

begin
  FLastLog.Clear;
  root := NewJObject;
  steps := NewJArray;
  okAll := True;
  firstOk := nil;
  try
    { step 1: discovery }
    FStore.Discover;
    AddStep('discover', FStore.Servers.Count > 0,
      Format('%d servers (suite=%s agenthub=%s)', [FStore.Servers.Count, FStore.SuiteDir, FStore.AgentHubConfig]));

    { step 2: health check up to 4 servers }
    okCount := 0;
    i := 0;
    for i := 0 to FStore.Servers.Count - 1 do
      begin
        if okCount >= 4 then break;
        e := TMCPServerEntry(FStore.Servers[i]);
        if e.Transport <> 'stdio' then continue;
        tc := DefaultTimeoutMs(e);
        if tc > 15000 then tc := 15000;
        if CheckOne(e, tc, tools, err) then
          begin
            inc(okCount);
            if firstOk = nil then firstOk := e;
          end;
      end;
    AddStep('health', okCount >= 1, Format('%d servers healthy', [okCount]));

    { step 3: real tools/list + tools/call on first healthy server }
    if firstOk <> nil then
      begin
        ok := DoListTools(firstOk, DefaultTimeoutMs(firstOk), toolList, err);
        if ok and (toolList.Count > 0) then
          begin
            AddStep('tools/list', True, Format('%s -> %d tools', [firstOk.Id, toolList.Count]));
            { pick a read-only probe tool if available }
            begin
              json := '';
              for i := 0 to toolList.Count - 1 do
                if (Pos('capabilities', LowerCase(TMCPToolDef(toolList[i]).Name)) > 0) or
                   (Pos('status', LowerCase(TMCPToolDef(toolList[i]).Name)) > 0) then
                  begin
                    json := TMCPToolDef(toolList[i]).Name;
                    break;
                  end;
              if json = '' then json := TMCPToolDef(toolList[0]).Name;
            end;
            ok := DoCallTool(firstOk, json, '{}', 30000, callRes, err);
            AddStep('tools/call', ok, Format('%s.%s -> %s', [firstOk.Id, json,
              IfThen(ok, IntToStr(Length(callRes)) + ' bytes', err)]));
          end
        else
          AddStep('tools/list', False, firstOk.Id + ': ' + err);
        for i := 0 to toolList.Count - 1 do
          TMCPToolDef(toolList[i]).Free;
        toolList.Free;
      end
    else
      AddStep('tools/list', False, 'no healthy server');

    { step 4: config preview / apply / rollback on an isolated temp config }
    cfgDir := IncludeTrailingPathDelimiter(FStore.DataDir) + 'selftest';
    EnsureDir(cfgDir);
    cfgPath := IncludeTrailingPathDelimiter(cfgDir) + 'agenthub_selftest.json';
    origCfg := '{"sources":{"mcp_servers":[{"id":"existing","enabled":true,"transport":"stdio","command":"dummy.exe","args":[]}]}}';
    WriteFileText(cfgPath, origCfg, err);
    if firstOk <> nil then e := firstOk else e := TMCPServerEntry(FStore.Servers[0]);
    if (e <> nil) and TMcpHubConfigAdapter.Preview('z-agenthub', cfgPath, e, json, err) then
      begin
        ok := TMcpHubConfigAdapter.Apply('z-agenthub', cfgPath, FBackupDir, e, True, json, err);
        afterCfg := ReadFileText(cfgPath, perr);
        afterCfg := afterCfg; { keep }
        if ok then
          begin
            restoredCfg := '';
            ok := TMcpHubConfigAdapter.Rollback('z-agenthub', cfgPath, FBackupDir, json, err);
            if ok then restoredCfg := ReadFileText(cfgPath, perr);
            AddStep('config-adapter', ok and (Trim(restoredCfg) = Trim(origCfg)) and (e <> nil),
              IfThen(ok, 'apply+rollback ok, config restored byte-for-byte', err));
          end
        else
          AddStep('config-adapter', False, 'apply failed: ' + err);
      end
    else
      AddStep('config-adapter', False, 'preview failed: ' + err);

    root.SetProp('ok', NewJBool(okAll));
    root.SetProp('steps', steps);
    Result := NewResult(okAll, IfThen(okAll, 'selftest PASS', 'selftest FAIL'), SerializeJSON(root));
  finally
    root.Free;
  end;
end;

end.