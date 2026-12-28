{ Z-MCP Hub - stdio MCP client session over zShell (TShellRunner) }

unit Z.McpHub.Client;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes,
  Z.PascalStrings, Z.UnicodeMixedLib,
  Z.ShellRunner,
  Z.McpHub.Json, Z.McpHub.Types;

type
  TMCPSession = class
  private
    FRunner: TShellRunner;
    FLock: TRTLCriticalSection;
    FStdOut: TStringList;
    FStdErr: TStringList;
    FExited: Boolean;
    FNextId: Integer;
    FEntry: TMCPServerEntry;
    FServerName: string;
    FServerVersion: string;
    FProtocol: string;
    FStderrTruncated: Integer;
    procedure OnOutLine(Sender: TShellRunner; const Line: TPascalString; const IsError: Boolean);
    procedure OnErrLine(Sender: TShellRunner; const Line: TPascalString; const IsError: Boolean);
    procedure OnProcExit(Sender: TShellRunner; const ExitCode: Cardinal);
    function WaitResponse(Id: Integer; TimeoutMs: Integer; out ResultText, ErrText: string; out GotError: Boolean): Boolean;
    function NextId: Integer;
  public
    constructor Create;
    destructor Destroy; override;
    function Start(e: TMCPServerEntry; out err: string): Boolean;
    function Request(const method: string; const paramsJSON: string; TimeoutMs: Integer;
      out resultJSON: string; out errMsg: string): Boolean;
    procedure Notify(const method: string; const paramsJSON: string);
    function Initialize(TimeoutMs: Integer; out err: string): Boolean;
    function ListTools(TimeoutMs: Integer; out tools: TList; out err: string): Boolean;
    function CallTool(const toolName, argsJSON: string; TimeoutMs: Integer; out resultJSON, err: string): Boolean;
    procedure Stop;
    function StderrTail(MaxLines: Integer): string;
    property ServerName: string read FServerName;
    property ServerVersion: string read FServerVersion;
    property Protocol: string read FProtocol;
    property Exited: Boolean read FExited;
  end;

implementation

{$IFDEF MSWINDOWS}
uses
  Windows;
{$ENDIF}

{ Mute zShell status output so the hub's stdio MCP mode keeps stdout clean. }
procedure SilenceShellRunnerLog;
begin
  Enabled_ShellRunnerLog := False;
  DoStatus_ShellRunnerLog := False;
end;

constructor TMCPSession.Create;
begin
  inherited Create;
  InitCriticalSection(FLock);
  FStdOut := TStringList.Create;
  FStdErr := TStringList.Create;
  FStdErr.Capacity := 64;
  FNextId := 0;
  FExited := False;
  FStderrTruncated := 0;
end;

destructor TMCPSession.Destroy;
begin
  Stop;
  FStdOut.Free;
  FStdErr.Free;
  DoneCriticalSection(FLock);
  inherited Destroy;
end;

function TMCPSession.NextId: Integer;
begin
  Inc(FNextId);
  Result := FNextId;
end;

procedure TMCPSession.OnOutLine(Sender: TShellRunner; const Line: TPascalString; const IsError: Boolean);
var
  s: string;
begin
  s := Line.Text;
  if Trim(s) = '' then exit;
  EnterCriticalSection(FLock);
  try
    if FStdOut.Count < 256 then
      FStdOut.Add(s);
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TMCPSession.OnErrLine(Sender: TShellRunner; const Line: TPascalString; const IsError: Boolean);
var
  s: string;
begin
  s := Line.Text;
  if Trim(s) = '' then exit;
  EnterCriticalSection(FLock);
  try
    FStdErr.Add(s);
    while FStdErr.Count > 40 do
      begin
        FStdErr.Delete(0);
        Inc(FStderrTruncated);
      end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

procedure TMCPSession.OnProcExit(Sender: TShellRunner; const ExitCode: Cardinal);
begin
  EnterCriticalSection(FLock);
  try
    FExited := True;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

function TMCPSession.Start(e: TMCPServerEntry; out err: string): Boolean;
var
  cmdLine: string;
begin
  Result := False;
  err := '';
  FEntry := e;
  FExited := False;
  FServerName := '';
  FServerVersion := '';
  FProtocol := '';
  SilenceShellRunnerLog;
  cmdLine := e.CommandLine;
  FRunner := TShellRunner.Create(cmdLine, e.Cwd);
  FRunner.HideWindow := True;
  FRunner.AutoShowStdOut := False;
  FRunner.AutoShowStdErr := False;
  FRunner.OnStdOutLine := OnOutLine;
  FRunner.OnStdErrLine := OnErrLine;
  FRunner.OnExit := OnProcExit;
  if not FRunner.Start then
    begin
      err := 'failed to start process: ' + FRunner.LastError + ' | cmd=' + cmdLine;
      FreeAndNil(FRunner);
      exit;
    end;
  Result := True;
end;

procedure TMCPSession.Notify(const method: string; const paramsJSON: string);
var
  p: string;
  line: string;
begin
  if FRunner = nil then exit;
  if Trim(paramsJSON) = '' then p := '{}' else p := paramsJSON;
  line := '{"jsonrpc":"2.0","method":' + JsonQuote(method) + ',"params":' + p + '}';
  FRunner.WriteStdinLine(RawByteString(line));
end;

function TMCPSession.WaitResponse(Id: Integer; TimeoutMs: Integer; out ResultText, ErrText: string;
  out GotError: Boolean): Boolean;
var
  deadline: Cardinal;
  i, n: Integer;
  s: string;
  v, idv, errObj, resObj: TJValue;
  perr: string;
  lines: TStringList;
  matched: Boolean;
begin
  Result := False;
  ResultText := '';
  ErrText := '';
  GotError := False;
  deadline := GetTickCount + Cardinal(TimeoutMs);
  lines := nil;
  while True do
    begin
      matched := False;
      EnterCriticalSection(FLock);
      try
        if lines = nil then
          lines := TStringList.Create;
        lines.Assign(FStdOut);
        FStdOut.Clear;
      finally
        LeaveCriticalSection(FLock);
      end;
      for i := 0 to lines.Count - 1 do
        begin
          s := Trim(lines[i]);
          if (s = '') or (s[1] <> '{') then continue;
          if not ParseJSON(s, v, perr) then continue;
          try
            idv := v.Prop('id');
            if (idv <> nil) and (idv.Kind = jkNumber) and (Round(idv.NumV) = Id) then
              begin
                errObj := v.Prop('error');
                resObj := v.Prop('result');
                if errObj <> nil then
                  begin
                    GotError := True;
                    ErrText := SerializeJSON(errObj);
                  end
                else
                  ResultText := SerializeJSON(resObj);
                matched := True;
                break;
              end
            else
              begin
                { keep unmatched notices in the queue }
                EnterCriticalSection(FLock);
                try
                  if FStdOut.Count < 256 then
                    FStdOut.Add(s);
                finally
                  LeaveCriticalSection(FLock);
                end;
              end;
          finally
            v.Free;
          end;
        end;
      if matched then
        begin
          Result := True;
          break;
        end;
      if FExited then
        begin
          ErrText := 'process exited before response';
          break;
        end;
      if GetTickCount >= deadline then
        begin
          ErrText := 'timeout after ' + IntToStr(TimeoutMs) + ' ms';
          break;
        end;
      Sleep(10);
    end;
  lines.Free;
end;

function TMCPSession.Request(const method: string; const paramsJSON: string; TimeoutMs: Integer;
  out resultJSON: string; out errMsg: string): Boolean;
var
  Id: Integer;
  p, line, resText, errText: string;
  gotErr: Boolean;
begin
  Result := False;
  resultJSON := '';
  errMsg := '';
  if (FRunner = nil) or FExited then
    begin
      errMsg := 'session not running';
      exit;
    end;
  Id := NextId;
  if Trim(paramsJSON) = '' then p := '{}' else p := paramsJSON;
  line := '{"jsonrpc":"2.0","id":' + IntToStr(Id) + ',"method":' + JsonQuote(method) + ',"params":' + p + '}';
  if not FRunner.WriteStdinLine(RawByteString(line)) then
    begin
      errMsg := 'write failed: ' + FRunner.LastError;
      exit;
    end;
  if not WaitResponse(Id, TimeoutMs, resText, errText, gotErr) then
    begin
      errMsg := errText;
      exit;
    end;
  if gotErr then
    begin
      errMsg := errText;
      exit;
    end;
  resultJSON := resText;
  Result := True;
end;

function TMCPSession.Initialize(TimeoutMs: Integer; out err: string): Boolean;
var
  params, resText: string;
  v, info: TJValue;
  perr: string;
begin
  Result := False;
  err := '';
  params := '{"protocolVersion":' + JsonQuote(MCPHUB_PROTOCOL) +
    ',"capabilities":{},"clientInfo":{"name":"z-mcp-hub","version":' + JsonQuote(MCPHUB_VERSION) + '}}';
  if not Request('initialize', params, TimeoutMs, resText, err) then
    begin
      if err = '' then err := 'initialize failed';
      exit;
    end;
  if ParseJSON(resText, v, perr) then
    begin
      try
        FProtocol := v.GetStr('protocolVersion', '');
        info := v.Prop('serverInfo');
        if info <> nil then
          begin
            FServerName := info.GetStr('name', '');
            FServerVersion := info.GetStr('version', '');
          end;
      finally
        v.Free;
      end;
    end;
  Notify('notifications/initialized', '');
  Result := True;
end;

function TMCPSession.ListTools(TimeoutMs: Integer; out tools: TList; out err: string): Boolean;
var
  resText: string;
  v, arr, t: TJValue;
  perr: string;
  i: Integer;
  td: TMCPToolDef;
  schema: TJValue;
begin
  Result := False;
  err := '';
  tools := TList.Create;
  if not Request('tools/list', '{}', TimeoutMs, resText, err) then exit;
  if not ParseJSON(resText, v, perr) then
    begin
      err := 'bad tools/list response: ' + perr;
      exit;
    end;
  try
    arr := v.Prop('tools');
    if (arr <> nil) and (arr.Kind = jkArray) then
      for i := 0 to arr.Arr.Count - 1 do
        begin
          t := TJValue(arr.Arr[i]);
          td := TMCPToolDef.Create;
          td.Name := t.GetStr('name', '');
          td.Description := t.GetStr('description', '');
          schema := t.Prop('inputSchema');
          if schema <> nil then
            td.InputSchema := SerializeJSON(schema);
          tools.Add(td);
        end;
    Result := True;
  finally
    v.Free;
  end;
end;

function TMCPSession.CallTool(const toolName, argsJSON: string; TimeoutMs: Integer;
  out resultJSON, err: string): Boolean;
var
  params, resText, reqErr: string;
  perr: string;
  v: TJValue;
  argsText: string;
begin
  Result := False;
  resultJSON := '';
  err := '';
  argsText := Trim(argsJSON);
  if argsText = '' then argsText := '{}';
  if not ParseJSON(argsText, v, perr) then
    v := nil;
  if v = nil then
    begin
      err := 'arguments must be a valid JSON object: ' + perr;
      exit;
    end;
  v.Free;
  params := '{"name":' + JsonQuote(toolName) + ',"arguments":' + argsText + '}';
  if not Request('tools/call', params, TimeoutMs, resText, reqErr) then
    begin
      err := reqErr;
      exit;
    end;
  resultJSON := resText;
  Result := True;
end;

procedure TMCPSession.Stop;
begin
  if FRunner = nil then exit;
  try
    FRunner.CloseStdin;
  except
  end;
  if FRunner.Running then
    begin
      if not FRunner.WaitForExit(250) then
        begin
          FRunner.Terminate;
          FRunner.WaitForExit(600);
        end;
    end;
  FreeAndNil(FRunner);
end;

function TMCPSession.StderrTail(MaxLines: Integer): string;
var
  i, start: Integer;
begin
  Result := '';
  EnterCriticalSection(FLock);
  try
    start := FStdErr.Count - MaxLines;
    if start < 0 then start := 0;
    for i := start to FStdErr.Count - 1 do
      begin
        if Result <> '' then Result := Result + #10;
        Result := Result + FStdErr[i];
      end;
  finally
    LeaveCriticalSection(FLock);
  end;
end;

initialization
  SilenceShellRunnerLog;
end.