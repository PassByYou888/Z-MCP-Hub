{ Z-MCP Hub - server registry and discovery }

unit Z.McpHub.Store;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Z.McpHub.Json, Z.McpHub.Types;

function ReadFileText(const path: string; out err: string): string;
function WriteFileText(const path, content: string; out err: string): Boolean;
function EnsureDir(const path: string): Boolean;
function Lower(const s: string): string;

type
  TMcpHubStore = class
  private
    FDataDir: string;
    FSuiteDir: string;
    FAgentHubConfig: string;
    FServers: TList;
    FManual: TList;
    FLastError: string;
    procedure ClearServers;
    procedure ClearManual;
    procedure AddServer(e: TMCPServerEntry);
    procedure ScanToolBox;
    procedure ScanAgentHub;
    procedure ScanExtraDirs;
    procedure LoadManual;
    procedure SaveManual;
    procedure MergeManual;
    function FindByExeName(const exeName: string): TMCPServerEntry;
  public
    constructor Create(const ADataDir: string);
    destructor Destroy; override;
    procedure Discover;
    function FindServer(const id: string): TMCPServerEntry;
    function AddManualEntry(e: TMCPServerEntry; out err: string): Boolean;
    function RemoveManualEntry(const id: string; out err: string): Boolean;
    function RegistryFile: string;
    property DataDir: string read FDataDir;
    property SuiteDir: string read FSuiteDir write FSuiteDir;
    property AgentHubConfig: string read FAgentHubConfig write FAgentHubConfig;
    property Servers: TList read FServers;
    property LastError: string read FLastError;
  end;

function DefaultDataDir: string;
function DetectSuiteDir: string;

implementation

function SameTextBytes(const a, b: string): Boolean;
var
  i: Integer;
  ca, cb: Char;
begin
  Result := False;
  if Length(a) <> Length(b) then exit;
  for i := 1 to Length(a) do
    begin
      ca := a[i];
      cb := b[i];
      if (ca >= 'A') and (ca <= 'Z') then ca := Chr(Ord(ca) + 32);
      if (cb >= 'A') and (cb <= 'Z') then cb := Chr(Ord(cb) + 32);
      if ca <> cb then exit;
    end;
  Result := True;
end;

function Lower(const s: string): string;
begin
  Result := LowerCase(s);
end;

function ReadFileText(const path: string; out err: string): string;
var
  fs: TFileStream;
  raw: RawByteString;
begin
  Result := '';
  err := '';
  try
    fs := TFileStream.Create(path, fmOpenRead or fmShareDenyNone);
    try
      SetLength(raw, fs.Size);
      if fs.Size > 0 then
        fs.ReadBuffer(raw[1], fs.Size);
    finally
      fs.Free;
    end;
    { strip UTF-8 BOM }
    if (Length(raw) >= 3) and (raw[1] = #$EF) and (raw[2] = #$BB) and (raw[3] = #$BF) then
      Delete(raw, 1, 3);
    Result := string(raw);
  except
    on E: Exception do
      err := E.Message;
  end;
end;

function WriteFileText(const path, content: string; out err: string): Boolean;
var
  fs: TFileStream;
  raw: RawByteString;
begin
  Result := False;
  err := '';
  try
    EnsureDir(ExtractFileDir(path));
    raw := RawByteString(content);
    fs := TFileStream.Create(path, fmCreate);
    try
      if Length(raw) > 0 then
        fs.WriteBuffer(raw[1], Length(raw));
    finally
      fs.Free;
    end;
    Result := True;
  except
    on E: Exception do
      err := E.Message;
  end;
end;

function EnsureDir(const path: string): Boolean;
begin
  Result := True;
  if (path = '') or DirectoryExists(path) then exit;
  if not ForceDirectories(path) then Result := DirectoryExists(path);
end;

function DefaultDataDir: string;
begin
  Result := IncludeTrailingPathDelimiter(ExtractFileDir(ParamStr(0))) + 'data';
end;

function DetectSuiteDir: string;
var
  exeDir, cand, env: string;
  i: Integer;
  c: Char;
begin
  Result := '';
  exeDir := ExtractFileDir(ParamStr(0));
  { <suite>\apps\z-mcphub\zmcphub.exe -> <suite> }
  cand := ExcludeTrailingPathDelimiter(ExtractFileDir(ExtractFileDir(exeDir)));
  if (cand <> '') and FileExists(IncludeTrailingPathDelimiter(cand) + 'data\installed.json') then
    exit(IncludeTrailingPathDelimiter(cand));
  { portable / repo layout: walk up from the executable folder }
  cand := exeDir;
  for i := 1 to 6 do
    begin
      if cand = '' then Break;
      cand := ExcludeTrailingPathDelimiter(ExtractFileDir(cand));
      if (cand = '') or (cand = ExtractFileDir(cand)) then Break;
      if FileExists(IncludeTrailingPathDelimiter(cand) + 'data\installed.json') then
        exit(IncludeTrailingPathDelimiter(cand));
    end;
  { explicit override: ZTOOLBOX_ROOT=<suite dir> }
  env := ExcludeTrailingPathDelimiter(GetEnvironmentVariable('ZTOOLBOX_ROOT'));
  if (env <> '') and FileExists(IncludeTrailingPathDelimiter(env) + 'data\installed.json') then
    exit(IncludeTrailingPathDelimiter(env));
  { machine-agnostic scan: <drive>:\ZToolBox on every local drive }
  for c := 'C' to 'Z' do
    begin
      cand := c + ':\ZToolBox';
      if FileExists(cand + '\data\installed.json') then
        exit(cand + '\');
    end;
  if (exeDir <> '') and FileExists(IncludeTrailingPathDelimiter(exeDir) + 'data\installed.json') then
    exit(IncludeTrailingPathDelimiter(exeDir));
end;

constructor TMcpHubStore.Create(const ADataDir: string);
begin
  inherited Create;
  if ADataDir = '' then FDataDir := DefaultDataDir else FDataDir := ExcludeTrailingPathDelimiter(ADataDir);
  FServers := TList.Create;
  FManual := TList.Create;
  FSuiteDir := DetectSuiteDir;
  FAgentHubConfig := '';
end;

destructor TMcpHubStore.Destroy;
begin
  ClearServers;
  ClearManual;
  FServers.Free;
  FManual.Free;
  inherited Destroy;
end;

function TMcpHubStore.RegistryFile: string;
begin
  Result := IncludeTrailingPathDelimiter(FDataDir) + 'registry.json';
end;

procedure TMcpHubStore.ClearServers;
var
  i: Integer;
begin
  for i := 0 to FServers.Count - 1 do
    TMCPServerEntry(FServers[i]).Free;
  FServers.Clear;
end;

procedure TMcpHubStore.ClearManual;
var
  i: Integer;
begin
  for i := 0 to FManual.Count - 1 do
    TMCPServerEntry(FManual[i]).Free;
  FManual.Clear;
end;

procedure TMcpHubStore.AddServer(e: TMCPServerEntry);
begin
  if (e = nil) or (e.Id = '') then
    begin
      e.Free;
      exit;
    end;
  FServers.Add(e);
end;

function TMcpHubStore.FindServer(const id: string): TMCPServerEntry;
var
  i: Integer;
begin
  Result := nil;
  for i := 0 to FServers.Count - 1 do
    if SameText(TMCPServerEntry(FServers[i]).Id, id) then
      exit(TMCPServerEntry(FServers[i]));
end;

function TMcpHubStore.FindByExeName(const exeName: string): TMCPServerEntry;
var
  i: Integer;
  e: TMCPServerEntry;
begin
  Result := nil;
  if exeName = '' then exit;
  for i := 0 to FServers.Count - 1 do
    begin
      e := TMCPServerEntry(FServers[i]);
      if (e.Transport = 'stdio') and SameText(ExtractFileName(e.Command), exeName) then
        exit(e);
    end;
end;

procedure TMcpHubStore.Discover;
begin
  FLastError := '';
  ClearServers;
  ScanToolBox;
  ScanAgentHub;
  ScanExtraDirs;
  LoadManual;
  MergeManual;
end;

procedure TMcpHubStore.ScanToolBox;
var
  instPath, txt, err, installDir: string;
  root, tools, t: TJValue;
  i, j: Integer;
  toolId, toolName, exePath, exeName, baseId: string;
  found: TStringList;
  e: TMCPServerEntry;

  procedure ScanDir(const d: string; curDepth: Integer; list: TStringList);
  var
    sub: TSearchRec;
    p2: string;
    nm: string;
    dup: Boolean;
    k: Integer;
  begin
    if curDepth > 2 then exit;
    if FindFirst(IncludeTrailingPathDelimiter(d) + '*', faAnyFile, sub) <> 0 then exit;
    try
      repeat
        if (sub.Name = '.') or (sub.Name = '..') then continue;
        nm := Lower(sub.Name);
        if (sub.Attr and faDirectory) <> 0 then
          begin
            if (nm = 'temp') or (nm = 'dcu') or (nm = 'dep') or (nm = 'docs') or (nm = 'src') or
               (nm = 'release') or (nm = 'node_modules') or (nm = '.git') or (nm = 'lib') or (nm = 'screenshots') then
              continue;
            ScanDir(IncludeTrailingPathDelimiter(d) + sub.Name, curDepth + 1, list);
          end
        else
          begin
            if (Pos('mcp', nm) > 0) and (ExtractFileExt(nm) = '.exe') then
              begin
                p2 := IncludeTrailingPathDelimiter(d) + sub.Name;
                dup := False;
                for k := 0 to list.Count - 1 do
                  if SameTextBytes(list[k], p2) then
                    begin
                      dup := True;
                      break;
                    end;
                if not dup then
                  list.Add(p2);
              end;
          end;
      until FindNext(sub) <> 0;
    finally
      FindClose(sub);
    end;
  end;

begin
  if FSuiteDir = '' then exit;
  instPath := IncludeTrailingPathDelimiter(FSuiteDir) + 'data\installed.json';
  if not FileExists(instPath) then exit;
  txt := ReadFileText(instPath, err);
  if err <> '' then
    begin
      FLastError := 'installed.json: ' + err;
      exit;
    end;
  if not ParseJSON(txt, root, err) then
    begin
      FLastError := 'installed.json: ' + err;
      exit;
    end;
  try
    tools := root.Prop('tools');
    if (tools = nil) or (tools.Kind <> jkArray) then exit;
    for i := 0 to tools.Arr.Count - 1 do
      begin
        t := TJValue(tools.Arr[i]);
        toolId := t.GetStr('id', '');
        toolName := t.GetStr('name', toolId);
        if toolId = '' then continue;
        installDir := t.GetStr('install_dir', '');
        if installDir = '' then continue;
        if Pos(':', installDir) = 0 then
          installDir := IncludeTrailingPathDelimiter(FSuiteDir) + installDir;
        if not DirectoryExists(installDir) then continue;
        found := TStringList.Create;
        try
          ScanDir(installDir, 0, found);
          for j := 0 to found.Count - 1 do
            begin
              exePath := found[j];
              exeName := ExtractFileName(exePath);
              if found.Count = 1 then
                baseId := toolId
              else
                baseId := toolId + '-' + Lower(ChangeFileExt(exeName, ''));
              e := TMCPServerEntry.Create;
              e.Id := baseId;
              e.Name := toolName;
              e.Description := toolName + ' MCP server (auto-discovered from ZToolBox)';
              e.Transport := 'stdio';
              e.Command := exePath;
              e.Cwd := ExtractFileDir(exePath);
              e.Source := 'ztoolbox';
              e.Risk := 'write';
              e.TimeoutSec := 20;
              { known hints for servers that need explicit flags or longer start }
              if Pos('imlang', Lower(exeName)) > 0 then
                e.Args.Add('--stdio');
              if Pos('zsd', Lower(exeName)) > 0 then
                e.TimeoutSec := 25;
              if Pos('zft', Lower(exeName)) > 0 then
                begin
                  e.TimeoutSec := 10;
                  e.Notes := '需要口令（zft_mcp.exe 默认要求 --password 或 ZFT_PASSWORD）';
                end;
              AddServer(e);
            end;
        finally
          found.Free;
        end;
      end;
  finally
    root.Free;
  end;
end;

procedure TMcpHubStore.ScanAgentHub;
var
  cfgPath, txt, err, cmd, cmdExe, id, nm: string;
  root, sources, servers, s, ev, envObj: TJValue;
  i, k: Integer;
  e, existing: TMCPServerEntry;
begin
  cfgPath := FAgentHubConfig;
  if cfgPath = '' then
    begin
      cfgPath := GetEnvironmentVariable('Z_AGENTHUB_CONFIG');
      if (cfgPath <> '') and (not FileExists(cfgPath)) then cfgPath := '';
      if (cfgPath = '') and DirectoryExists(FSuiteDir) then
        begin
          if FileExists(IncludeTrailingPathDelimiter(FSuiteDir) + 'apps\z-agenthub\z_agenthub.json') then
            cfgPath := IncludeTrailingPathDelimiter(FSuiteDir) + 'apps\z-agenthub\z_agenthub.json';
          if (cfgPath = '') and FileExists(IncludeTrailingPathDelimiter(FSuiteDir) + 'z-agenthub\z_agenthub.json') then
            cfgPath := IncludeTrailingPathDelimiter(FSuiteDir) + 'z-agenthub\z_agenthub.json';
        end;
    end;
  if (cfgPath = '') or (not FileExists(cfgPath)) then exit;
  FAgentHubConfig := cfgPath;
  txt := ReadFileText(cfgPath, err);
  if err <> '' then exit;
  if not ParseJSON(txt, root, err) then exit;
  try
    sources := root.Prop('sources');
    if sources = nil then exit;
    servers := sources.Prop('mcp_servers');
    if (servers = nil) or (servers.Kind <> jkArray) then exit;
    for i := 0 to servers.Arr.Count - 1 do
      begin
        s := TJValue(servers.Arr[i]);
        id := s.GetStr('id', '');
        cmd := s.GetStr('command', '');
        if (id = '') or (cmd = '') then continue;
        cmdExe := ExtractFileName(cmd);
        existing := FindByExeName(cmdExe);
        if (existing <> nil) and (Pos('python', Lower(cmdExe)) = 0) then
          begin
            if Pos('z-agenthub', existing.WiredClients) = 0 then
              existing.WiredClients := Trim(existing.WiredClients + ',z-agenthub');
            if existing.Args.Count = 0 then
              existing.SetArgsFromArray(s.Prop('args'));
            if existing.Cwd = '' then
              existing.Cwd := s.GetStr('cwd', '');
            continue;
          end;
        e := TMCPServerEntry.Create;
        e.Id := id;
        e.Name := s.GetStr('name', id);
        e.Description := 'Wired in Z-AgentHub config';
        e.Transport := s.GetStr('transport', 'stdio');
        e.Command := cmd;
        e.SetArgsFromArray(s.Prop('args'));
        e.Cwd := s.GetStr('cwd', '');
        e.Risk := s.GetStr('risk', 'write');
        e.TimeoutSec := s.GetInt('timeout_s', 30);
        e.Enabled := s.GetBool('enabled', True);
        e.Source := 'agenthub';
        e.WiredClients := 'z-agenthub';
        envObj := s.Prop('env');
        if (envObj <> nil) and (envObj.Kind = jkObject) then
          for k := 0 to envObj.Arr.Count - 1 do
            e.Env.Add(envObj.Keys[k] + '=' + TJValue(envObj.Arr[k]).StrV);
        AddServer(e);
      end;
  finally
    root.Free;
  end;
end;

procedure TMcpHubStore.ScanExtraDirs;
var
  dirs: string;
  i: Integer;
  parts: TStringList;
begin
  dirs := GetEnvironmentVariable('ZMCPHUB_SCAN_DIRS');
  if dirs = '' then exit;
  parts := TStringList.Create;
  try
    parts.StrictDelimiter := True;
    parts.Delimiter := ';';
    parts.DelimitedText := dirs;
    for i := 0 to parts.Count - 1 do
      ; { extra dirs are intentionally handled by manual entries in v1 }
  finally
    parts.Free;
  end;
end;

procedure TMcpHubStore.LoadManual;
var
  txt, err: string;
  root, arr, s: TJValue;
  i, k: Integer;
  e: TMCPServerEntry;
  envObj: TJValue;
begin
  ClearManual;
  if not FileExists(RegistryFile) then exit;
  txt := ReadFileText(RegistryFile, err);
  if err <> '' then exit;
  if not ParseJSON(txt, root, err) then exit;
  try
    arr := root.Prop('servers');
    if (arr = nil) or (arr.Kind <> jkArray) then exit;
    for i := 0 to arr.Arr.Count - 1 do
      begin
        s := TJValue(arr.Arr[i]);
        e := TMCPServerEntry.Create;
        e.Id := s.GetStr('id', '');
        e.Name := s.GetStr('name', e.Id);
        e.Description := s.GetStr('description', '');
        e.Transport := s.GetStr('transport', 'stdio');
        e.Command := s.GetStr('command', '');
        e.SetArgsFromArray(s.Prop('args'));
        e.Cwd := s.GetStr('cwd', '');
        e.Url := s.GetStr('url', '');
        e.Risk := s.GetStr('risk', 'write');
        e.TimeoutSec := s.GetInt('timeout_s', 20);
        e.Enabled := s.GetBool('enabled', True);
        e.Notes := s.GetStr('notes', '');
        e.Source := 'manual';
        envObj := s.Prop('env');
        if (envObj <> nil) and (envObj.Kind = jkObject) then
          for k := 0 to envObj.Arr.Count - 1 do
            e.Env.Add(envObj.Keys[k] + '=' + TJValue(envObj.Arr[k]).StrV);
        if e.Id <> '' then FManual.Add(e) else e.Free;
      end;
  finally
    root.Free;
  end;
end;

procedure TMcpHubStore.SaveManual;
var
  root, arr: TJValue;
  i: Integer;
  err: string;
begin
  root := NewJObject;
  try
    root.SetProp('schema', NewJInt(1));
    root.SetProp('updated', NewJStr(NowISO));
    arr := NewJArray;
    for i := 0 to FManual.Count - 1 do
      arr.Arr.Add(TMCPServerEntry(FManual[i]).ToJSON);
    root.SetProp('servers', arr);
    WriteFileText(RegistryFile, SerializeJSON(root), err);
    if err <> '' then FLastError := err;
  finally
    root.Free;
  end;
end;

procedure TMcpHubStore.MergeManual;
var
  i, j: Integer;
  m, existing: TMCPServerEntry;
  replaced: Boolean;
begin
  for i := 0 to FManual.Count - 1 do
    begin
      m := TMCPServerEntry(FManual[i]);
      replaced := False;
      for j := 0 to FServers.Count - 1 do
        begin
          existing := TMCPServerEntry(FServers[j]);
          if SameText(existing.Id, m.Id) then
            begin
              FServers[j] := m.Clone;
              replaced := True;
              break;
            end;
        end;
      if not replaced then
        FServers.Add(m.Clone);
    end;
end;

function TMcpHubStore.AddManualEntry(e: TMCPServerEntry; out err: string): Boolean;
var
  i: Integer;
  copy: TMCPServerEntry;
begin
  Result := False;
  err := '';
  if (e = nil) or (Trim(e.Id) = '') then
    begin
      err := 'id is required';
      exit;
    end;
  if (e.Transport = 'stdio') and (Trim(e.Command) = '') then
    begin
      err := 'command is required for stdio transport';
      exit;
    end;
  for i := 0 to FManual.Count - 1 do
    if SameText(TMCPServerEntry(FManual[i]).Id, e.Id) then
      begin
        FManual[i] := e.Clone;
        SaveManual;
        Discover;
        exit(True);
      end;
  copy := e.Clone;
  copy.Source := 'manual';
  FManual.Add(copy);
  SaveManual;
  Discover;
  Result := True;
end;

function TMcpHubStore.RemoveManualEntry(const id: string; out err: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  err := '';
  for i := 0 to FManual.Count - 1 do
    if SameText(TMCPServerEntry(FManual[i]).Id, id) then
      begin
        TMCPServerEntry(FManual[i]).Free;
        FManual.Delete(i);
        SaveManual;
        Discover;
        exit(True);
      end;
  err := 'manual entry not found: ' + id;
end;

end.