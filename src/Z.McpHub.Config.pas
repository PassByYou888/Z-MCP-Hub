{ Z-MCP Hub - client config adapters (Z-AgentHub JSON config) with backup / rollback }

unit Z.McpHub.Config;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Z.McpHub.Json, Z.McpHub.Types, Z.McpHub.Store;

type
  TMcpHubConfigAdapter = class
  public
    class function ResolvePath(const kind, explicitPath, suiteDir: string): string;
    class function Preview(const kind, configPath: string; e: TMCPServerEntry;
      out resultJSON, err: string): Boolean;
    class function Apply(const kind, configPath, backupDir: string; e: TMCPServerEntry;
      confirm: Boolean; out resultJSON, err: string): Boolean;
    class function Rollback(const kind, configPath, backupDir: string;
      out resultJSON, err: string): Boolean;
    class function History(const backupDir: string): string;
    class function BuildAgentHubEntry(e: TMCPServerEntry): TJValue;
    class function EntryToArgHubJSON(e: TMCPServerEntry; const configPath: string; out json, err: string): Boolean;
  private
    class function LoadServersArray(root: TJValue; createIfMissing: Boolean; out arr: TJValue; out err: string): Boolean;
    class function RecordHistory(const backupDir, kind, configPath, action, backupFile, serverId, note: string): Boolean;
  end;

implementation

function Stamp: string;
begin
  Result := FormatDateTime('yyyymmdd_hhnnss_zzz', Now);
end;

class function TMcpHubConfigAdapter.ResolvePath(const kind, explicitPath, suiteDir: string): string;
var
  env: string;
  cands: array[0..2] of string;
  i: Integer;
begin
  Result := '';
  if explicitPath <> '' then exit(explicitPath);
  if SameText(kind, 'z-agenthub') then
    begin
      env := GetEnvironmentVariable('Z_AGENTHUB_CONFIG');
      if (env <> '') and FileExists(env) then exit(env);
      if suiteDir <> '' then
        begin
          cands[0] := IncludeTrailingPathDelimiter(suiteDir) + 'apps\z-agenthub\z_agenthub.json';
          cands[1] := IncludeTrailingPathDelimiter(suiteDir) + 'z-agenthub\z_agenthub.json';
        end
      else
        begin
          cands[0] := '';
          cands[1] := '';
        end;
      cands[2] := '';
      for i := 0 to 2 do
        if (cands[i] <> '') and FileExists(cands[i]) then exit(cands[i]);
    end;
end;

class function TMcpHubConfigAdapter.LoadServersArray(root: TJValue; createIfMissing: Boolean;
  out arr: TJValue; out err: string): Boolean;
var
  sources: TJValue;
begin
  Result := False;
  arr := nil;
  err := '';
  if root.Kind <> jkObject then
    begin
      err := 'config root is not a JSON object';
      exit;
    end;
  sources := root.Prop('sources');
  if (sources = nil) or (sources.Kind <> jkObject) then
    begin
      if not createIfMissing then
        begin
          err := 'sources object not found in config';
          exit;
        end;
      sources := NewJObject;
      root.SetProp('sources', sources);
    end;
  arr := sources.Prop('mcp_servers');
  if (arr = nil) or (arr.Kind <> jkArray) then
    begin
      if not createIfMissing then
        begin
          err := 'sources.mcp_servers not found in config';
          exit;
        end;
      arr := NewJArray;
      sources.SetProp('mcp_servers', arr);
    end;
  Result := True;
end;

class function TMcpHubConfigAdapter.BuildAgentHubEntry(e: TMCPServerEntry): TJValue;
var
  envObj: TJValue;
  i: Integer;
begin
  Result := NewJObject;
  Result.SetProp('id', NewJStr(e.Id));
  Result.SetProp('enabled', NewJBool(True));
  Result.SetProp('transport', NewJStr(e.Transport));
  Result.SetProp('command', NewJStr(e.Command));
  Result.SetProp('args', e.ArgsJSON);
  Result.SetProp('cwd', NewJStr(e.Cwd));
  envObj := NewJObject;
  for i := 0 to e.Env.Count - 1 do
    if Pos('=', e.Env[i]) > 1 then
      envObj.SetProp(Copy(e.Env[i], 1, Pos('=', e.Env[i]) - 1),
        NewJStr(Copy(e.Env[i], Pos('=', e.Env[i]) + 1, MaxInt)));
  Result.SetProp('env', envObj);
  Result.SetProp('risk', NewJStr(e.Risk));
  Result.SetProp('timeout_s', NewJInt(e.TimeoutSec));
end;

class function TMcpHubConfigAdapter.EntryToArgHubJSON(e: TMCPServerEntry; const configPath: string;
  out json, err: string): Boolean;
var
  v: TJValue;
begin
  Result := False;
  err := '';
  v := BuildAgentHubEntry(e);
  try
    json := SerializeJSON(v);
    Result := True;
  finally
    v.Free;
  end;
end;

class function TMcpHubConfigAdapter.Preview(const kind, configPath: string; e: TMCPServerEntry;
  out resultJSON, err: string): Boolean;
var
  txt, perr: string;
  root, arr: TJValue;
  i: Integer;
  existingIdx: Integer;
  outObj, entryObj: TJValue;
begin
  Result := False;
  err := '';
  resultJSON := '';
  if (e = nil) then
    begin
      err := 'server entry is required';
      exit;
    end;
  outObj := NewJObject;
  try
    outObj.SetProp('client', NewJStr(kind));
    outObj.SetProp('config_path', NewJStr(configPath));
    entryObj := BuildAgentHubEntry(e);
    outObj.SetProp('entry', entryObj);
    outObj.SetProp('config_exists', NewJBool(FileExists(configPath)));
    existingIdx := -1;
    if FileExists(configPath) then
      begin
        txt := ReadFileText(configPath, err);
        if err <> '' then
          begin
            outObj.SetProp('ok', NewJBool(False));
            outObj.SetProp('error', NewJStr('read failed: ' + err));
            resultJSON := SerializeJSON(outObj);
            exit;
          end;
        if ParseJSON(txt, root, perr) then
          begin
            try
              if LoadServersArray(root, False, arr, perr) then
                begin
                  outObj.SetProp('before_count', NewJInt(arr.Arr.Count));
                  for i := 0 to arr.Arr.Count - 1 do
                    if SameText(TJValue(arr.Arr[i]).GetStr('id', ''), e.Id) then
                      begin
                        existingIdx := i;
                        break;
                      end;
                  outObj.SetProp('already_wired', NewJBool(existingIdx >= 0));
                  outObj.SetProp('after_count', NewJInt(arr.Arr.Count + Ord(existingIdx < 0)));
                end
              else
                begin
                  outObj.SetProp('already_wired', NewJBool(False));
                  outObj.SetProp('note', NewJStr(perr));
                end;
            finally
              root.Free;
            end;
          end
        else
          begin
            outObj.SetProp('note', NewJStr('config parse error: ' + perr));
            outObj.SetProp('already_wired', NewJBool(False));
          end;
      end
    else
      begin
        outObj.SetProp('already_wired', NewJBool(False));
        outObj.SetProp('before_count', NewJInt(0));
        outObj.SetProp('after_count', NewJInt(1));
      end;
    outObj.SetProp('ok', NewJBool(True));
    resultJSON := SerializeJSON(outObj);
    Result := True;
  finally
    outObj.Free;
  end;
end;

class function TMcpHubConfigAdapter.RecordHistory(const backupDir, kind, configPath, action,
  backupFile, serverId, note: string): Boolean;
var
  histPath, txt, err: string;
  root, items, rec: TJValue;
begin
  Result := False;
  root := nil;
  EnsureDir(backupDir);
  histPath := IncludeTrailingPathDelimiter(backupDir) + 'history.json';
  if FileExists(histPath) then
    begin
      txt := ReadFileText(histPath, err);
      if (err = '') and ParseJSON(txt, root, err) then
        ; { parsed below }
    end;
  if root = nil then
    begin
      root := NewJObject;
      root.SetProp('schema', NewJInt(1));
      root.SetProp('items', NewJArray);
    end;
  items := root.Prop('items');
  if (items = nil) or (items.Kind <> jkArray) then
    begin
      items := NewJArray;
      root.SetProp('items', items);
    end;
  rec := NewJObject;
  rec.SetProp('time', NewJStr(NowISO));
  rec.SetProp('kind', NewJStr(kind));
  rec.SetProp('config', NewJStr(configPath));
  rec.SetProp('action', NewJStr(action));
  rec.SetProp('backup', NewJStr(backupFile));
  rec.SetProp('server_id', NewJStr(serverId));
  rec.SetProp('note', NewJStr(note));
  items.Arr.Add(rec);
  Result := WriteFileText(histPath, SerializeJSON(root), err);
  root.Free;
end;

class function TMcpHubConfigAdapter.Apply(const kind, configPath, backupDir: string;
  e: TMCPServerEntry; confirm: Boolean; out resultJSON, err: string): Boolean;
var
  txt, perr, backupPath, tmpPath: string;
  root, arr, newEntry, outObj: TJValue;
  i, existingIdx: Integer;
  okWrite: Boolean;
begin
  Result := False;
  err := '';
  resultJSON := '';
  outObj := NewJObject;
  try
    outObj.SetProp('client', NewJStr(kind));
    outObj.SetProp('config_path', NewJStr(configPath));
    outObj.SetProp('server_id', NewJStr(e.Id));
    if not confirm then
      begin
        err := 'apply requires confirm=true (preview first, then confirm)';
        outObj.SetProp('ok', NewJBool(False));
        outObj.SetProp('error', NewJStr(err));
        resultJSON := SerializeJSON(outObj);
        exit;
      end;
    if not FileExists(configPath) then
      begin
        err := 'config not found: ' + configPath;
        outObj.SetProp('ok', NewJBool(False));
        outObj.SetProp('error', NewJStr(err));
        resultJSON := SerializeJSON(outObj);
        exit;
      end;
    txt := ReadFileText(configPath, err);
    if err <> '' then
      begin
        err := 'read config failed: ' + err;
        exit;
      end;
    if not ParseJSON(txt, root, perr) then
      begin
        err := 'parse config failed: ' + perr;
        exit;
      end;
    try
      if not LoadServersArray(root, True, arr, perr) then
        begin
          err := perr;
          exit;
        end;
      existingIdx := -1;
      for i := 0 to arr.Arr.Count - 1 do
        if SameText(TJValue(arr.Arr[i]).GetStr('id', ''), e.Id) then
          begin
            existingIdx := i;
            break;
          end;
      newEntry := BuildAgentHubEntry(e);
      if existingIdx >= 0 then
        begin
          TJValue(arr.Arr[existingIdx]).Free;
          arr.Arr[existingIdx] := newEntry;
        end
      else
        arr.Arr.Add(newEntry);
      outObj.SetProp('before_count', NewJInt(arr.Arr.Count - Ord(existingIdx < 0)));
      outObj.SetProp('after_count', NewJInt(arr.Arr.Count));
      outObj.SetProp('replaced', NewJBool(existingIdx >= 0));

      EnsureDir(backupDir);
      backupPath := IncludeTrailingPathDelimiter(backupDir) + kind + '-' + Stamp + '.json';
      if not WriteFileText(backupPath, txt, err) then
        begin
          err := 'backup failed: ' + err;
          exit;
        end;
      outObj.SetProp('backup', NewJStr(backupPath));

      tmpPath := configPath + '.zmcphub.tmp';
      if not WriteFileText(tmpPath, SerializeJSON(root), err) then
        begin
          err := 'write temp config failed: ' + err;
          exit;
        end;
      okWrite := RenameFile(tmpPath, configPath);
      if not okWrite then
        begin
          DeleteFile(configPath);
          okWrite := RenameFile(tmpPath, configPath);
        end;
      if not okWrite then
        begin
          DeleteFile(tmpPath);
          err := 'replace config failed: ' + configPath;
          exit;
        end;
      RecordHistory(backupDir, kind, configPath, 'apply', backupPath, e.Id, '');
      outObj.SetProp('ok', NewJBool(True));
      resultJSON := SerializeJSON(outObj);
      Result := True;
    finally
      root.Free;
    end;
  finally
    outObj.Free;
  end;
end;

class function TMcpHubConfigAdapter.Rollback(const kind, configPath, backupDir: string;
  out resultJSON, err: string): Boolean;
var
  histPath, txt, perr, backupPath, restored: string;
  root, items, rec: TJValue;
  i: Integer;
  outObj: TJValue;
begin
  Result := False;
  err := '';
  resultJSON := '';
  outObj := NewJObject;
  try
    outObj.SetProp('client', NewJStr(kind));
    outObj.SetProp('config_path', NewJStr(configPath));
    histPath := IncludeTrailingPathDelimiter(backupDir) + 'history.json';
    if not FileExists(histPath) then
      begin
        err := 'no backup history found for ' + kind;
        outObj.SetProp('ok', NewJBool(False));
        outObj.SetProp('error', NewJStr(err));
        resultJSON := SerializeJSON(outObj);
        exit;
      end;
    txt := ReadFileText(histPath, err);
    if (err <> '') or (not ParseJSON(txt, root, perr)) then
      begin
        err := 'read history failed';
        exit;
      end;
    try
      items := root.Prop('items');
      backupPath := '';
      if (items <> nil) and (items.Kind = jkArray) then
        for i := items.Arr.Count - 1 downto 0 do
          begin
            rec := TJValue(items.Arr[i]);
            if SameText(rec.GetStr('kind', ''), kind) and SameText(rec.GetStr('action', ''), 'apply') then
              begin
                backupPath := rec.GetStr('backup', '');
                if (backupPath <> '') and FileExists(backupPath) then break;
              end;
          end;
      if (backupPath = '') or (not FileExists(backupPath)) then
        begin
          err := 'no backup file available to restore';
          outObj.SetProp('ok', NewJBool(False));
          outObj.SetProp('error', NewJStr(err));
          resultJSON := SerializeJSON(outObj);
          exit;
        end;
      restored := ReadFileText(backupPath, err);
      if err <> '' then
        begin
          err := 'read backup failed: ' + err;
          exit;
        end;
      if not WriteFileText(configPath, restored, err) then
        begin
          err := 'restore failed: ' + err;
          exit;
        end;
      RecordHistory(backupDir, kind, configPath, 'rollback', backupPath, '', '');
      outObj.SetProp('restored_from', NewJStr(backupPath));
      outObj.SetProp('ok', NewJBool(True));
      resultJSON := SerializeJSON(outObj);
      Result := True;
    finally
      root.Free;
    end;
  finally
    outObj.Free;
  end;
end;

class function TMcpHubConfigAdapter.History(const backupDir: string): string;
var
  histPath, txt, err: string;
begin
  histPath := IncludeTrailingPathDelimiter(backupDir) + 'history.json';
  if not FileExists(histPath) then exit('{"schema":1,"items":[]}');
  txt := ReadFileText(histPath, err);
  if err <> '' then exit('{"schema":1,"items":[]}');
  Result := txt;
end;

end.