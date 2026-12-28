{ Z-MCP Hub - shared data types }

unit Z.McpHub.Types;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Z.McpHub.Json;

const
  MCPHUB_VERSION = '1.1.0';
  MCPHUB_APP_NAME = 'Z-MCP Hub';
  MCPHUB_PROTOCOL = '2025-06-18';

type
  TMCPServerEntry = class
  public
    Id: string;
    Name: string;
    Description: string;
    Transport: string;   { 'stdio' | 'http' }
    Command: string;
    Args: TStringList;
    Cwd: string;
    Url: string;
    Env: TStringList;    { KEY=VALUE lines }
    Source: string;      { 'ztoolbox' | 'agenthub' | 'manual' | 'scan' }
    Risk: string;        { 'read' | 'write' | 'exec' }
    TimeoutSec: Integer;
    Enabled: Boolean;
    Notes: string;
    { runtime state (not persisted) }
    Health: string;      { 'unknown' | 'ok' | 'fail' }
    HealthMs: Integer;
    HealthError: string;
    ServerName: string;
    ServerVersion: string;
    ProtocolVersion: string;
    ToolCount: Integer;
    LastChecked: string;
    WiredClients: string; { comma separated client ids this entry is wired into }
    constructor Create;
    destructor Destroy; override;
    function Clone: TMCPServerEntry;
    function CommandLine: string;
    function CommandForDisplay: string;
    function ArgsJSON: TJValue;
    function ArgsAsArray: string;
    procedure SetArgsFromArray(v: TJValue);
    function ToJSON: TJValue;
    function ToDisplayRow(Index: Integer): string;
  end;

  TMCPToolDef = class
  public
    Name: string;
    Description: string;
    InputSchema: string; { raw JSON text }
    constructor Create;
  end;

  TMcpHubResult = record
    Ok: Boolean;
    Text: string;      { human readable summary or error message }
    Json: string;      { machine readable payload }
  end;

function QuoteWinArg(const s: string): string;
function BuildCmdLine(const Cmd: string; Args: TStringList): string;
function NowISO: string;
function NewResult(Ok: Boolean; const Text, JsonText: string): TMcpHubResult;

implementation

function QuoteWinArg(const s: string): string;
var
  i: Integer;
  needQuote: Boolean;
  backslashes: Integer;
begin
  if s = '' then exit('""');
  needQuote := False;
  for i := 1 to Length(s) do
    if s[i] in [' ', #9, '"'] then
      begin
        needQuote := True;
        break;
      end;
  if not needQuote then exit(s);
  Result := '"';
  backslashes := 0;
  for i := 1 to Length(s) do
    begin
      if s[i] = '\' then
        Inc(backslashes)
      else if s[i] = '"' then
        begin
          Result := Result + StringOfChar('\', backslashes * 2 + 1) + '"';
          backslashes := 0;
        end
      else
        begin
          if backslashes > 0 then
            begin
              Result := Result + StringOfChar('\', backslashes);
              backslashes := 0;
            end;
          Result := Result + s[i];
        end;
    end;
  if backslashes > 0 then
    Result := Result + StringOfChar('\', backslashes * 2);
  Result := Result + '"';
end;

function BuildCmdLine(const Cmd: string; Args: TStringList): string;
var
  i: Integer;
begin
  Result := QuoteWinArg(Cmd);
  if Args <> nil then
    for i := 0 to Args.Count - 1 do
      Result := Result + ' ' + QuoteWinArg(Args[i]);
end;

function NowISO: string;
begin
  Result := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
end;

function NewResult(Ok: Boolean; const Text, JsonText: string): TMcpHubResult;
begin
  Result.Ok := Ok;
  Result.Text := Text;
  Result.Json := JsonText;
end;

constructor TMCPServerEntry.Create;
begin
  inherited Create;
  Args := TStringList.Create;
  Env := TStringList.Create;
  Transport := 'stdio';
  Risk := 'read';
  TimeoutSec := 20;
  Enabled := True;
  Health := 'unknown';
  Source := 'manual';
end;

destructor TMCPServerEntry.Destroy;
begin
  Args.Free;
  Env.Free;
  inherited Destroy;
end;

function TMCPServerEntry.Clone: TMCPServerEntry;
begin
  Result := TMCPServerEntry.Create;
  Result.Id := Id;
  Result.Name := Name;
  Result.Description := Description;
  Result.Transport := Transport;
  Result.Command := Command;
  Result.Args.Assign(Args);
  Result.Cwd := Cwd;
  Result.Url := Url;
  Result.Env.Assign(Env);
  Result.Source := Source;
  Result.Risk := Risk;
  Result.TimeoutSec := TimeoutSec;
  Result.Enabled := Enabled;
  Result.Notes := Notes;
  Result.Health := Health;
  Result.HealthMs := HealthMs;
  Result.HealthError := HealthError;
  Result.ServerName := ServerName;
  Result.ServerVersion := ServerVersion;
  Result.ProtocolVersion := ProtocolVersion;
  Result.ToolCount := ToolCount;
  Result.LastChecked := LastChecked;
  Result.WiredClients := WiredClients;
end;

function TMCPServerEntry.CommandLine: string;
begin
  Result := BuildCmdLine(Command, Args);
end;

function TMCPServerEntry.CommandForDisplay: string;
begin
  Result := Command;
  if Args.Count > 0 then
    Result := Result + ' ' + StringReplace(Args.Text, #13#10, ' ', [rfReplaceAll]);
  if Length(Result) > 220 then
    Result := Copy(Result, 1, 217) + '...';
end;

function TMCPServerEntry.ArgsJSON: TJValue;
var
  i: Integer;
begin
  Result := NewJArray;
  for i := 0 to Args.Count - 1 do
    Result.Arr.Add(NewJStr(Args[i]));
end;

function TMCPServerEntry.ArgsAsArray: string;
begin
  Result := SerializeJSON(ArgsJSON);
end;

procedure TMCPServerEntry.SetArgsFromArray(v: TJValue);
var
  i: Integer;
begin
  Args.Clear;
  if (v = nil) or (v.Kind <> jkArray) then exit;
  for i := 0 to v.Arr.Count - 1 do
    if TJValue(v.Arr[i]).Kind = jkString then
      Args.Add(TJValue(v.Arr[i]).StrV)
    else if TJValue(v.Arr[i]).Kind = jkNumber then
      Args.Add(IntToStr(Round(TJValue(v.Arr[i]).NumV)));
end;

function TMCPServerEntry.ToJSON: TJValue;
var
  i: Integer;
  envObj: TJValue;
begin
  Result := NewJObject;
  Result.SetProp('id', NewJStr(Id));
  Result.SetProp('name', NewJStr(Name));
  Result.SetProp('description', NewJStr(Description));
  Result.SetProp('transport', NewJStr(Transport));
  Result.SetProp('command', NewJStr(Command));
  Result.SetProp('args', ArgsJSON);
  Result.SetProp('cwd', NewJStr(Cwd));
  Result.SetProp('url', NewJStr(Url));
  envObj := NewJObject;
  for i := 0 to Env.Count - 1 do
    if Pos('=', Env[i]) > 1 then
      envObj.SetProp(Copy(Env[i], 1, Pos('=', Env[i]) - 1),
        NewJStr(Copy(Env[i], Pos('=', Env[i]) + 1, MaxInt)));
  Result.SetProp('env', envObj);
  Result.SetProp('source', NewJStr(Source));
  Result.SetProp('risk', NewJStr(Risk));
  Result.SetProp('timeout_s', NewJInt(TimeoutSec));
  Result.SetProp('enabled', NewJBool(Enabled));
  Result.SetProp('notes', NewJStr(Notes));
end;

function TMCPServerEntry.ToDisplayRow(Index: Integer): string;
begin
  Result := Format('%s|%s|%s|%d', [Id, Name, Health, ToolCount]);
end;

constructor TMCPToolDef.Create;
begin
  inherited Create;
  InputSchema := '{}';
end;

end.