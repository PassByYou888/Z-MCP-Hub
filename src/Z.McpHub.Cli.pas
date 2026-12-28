{ Z-MCP Hub - command line interface }

unit Z.McpHub.Cli;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

function RunCli: Integer;

implementation

uses
  SysUtils, Classes, Z.McpHub.Json, Z.McpHub.Types, Z.McpHub.Service;

type
  TCliOptions = record
    DataDir, SuiteDir, AgentHubConfig, ServerId, Client, ConfigPath, ToolName, ArgsJSON, SpecJSON, SpecFile: string;
    TimeoutSec: Integer;
    Confirm: Boolean;
    JsonOut: Boolean;
  end;

function OptValue(const args: TStringList; const key, def: string): string;
var
  i: Integer;
  p: string;
begin
  Result := def;
  for i := 0 to args.Count - 1 do
    begin
      p := args[i];
      if Copy(p, 1, Length(key) + 3) = '--' + key + '=' then
        Result := Copy(p, Length(key) + 4, MaxInt);
    end;
end;

function HasFlag(const args: TStringList; const key: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 0 to args.Count - 1 do
    if args[i] = '--' + key then exit(True);
end;

procedure PrintResult(const res: TMcpHubResult; jsonOnly: Boolean);
begin
  if jsonOnly then
    begin
      if Trim(res.Json) <> '' then WriteLn(Output, res.Json) else WriteLn(Output, res.Text);
    end
  else
    begin
      WriteLn(Output, res.Text);
      if Trim(res.Json) <> '' then
        WriteLn(Output, res.Json);
    end;
  Flush(Output);
end;

procedure PrintUsage;
begin
  WriteLn(Output, 'Z-MCP Hub CLI ' + MCPHUB_VERSION);
  WriteLn(Output, 'usage: zmcphub-cli <command> [options]');
  WriteLn(Output, '');
  WriteLn(Output, 'commands:');
  WriteLn(Output, '  status                               show hub status');
  WriteLn(Output, '  list                                 list discovered/registered servers');
  WriteLn(Output, '  discover                             re-scan ZToolBox/Z-AgentHub/manual registry');
  WriteLn(Output, '  health [--server=id] [--timeout=sec] run initialize + tools/list');
  WriteLn(Output, '  tools <server_id>                    list tools of one server');
  WriteLn(Output, '  call <server_id> <tool> [--args={}] [--timeout=sec]');
  WriteLn(Output, '  config preview --server=<id> [--client=z-agenthub] [--config=path]');
  WriteLn(Output, '  config apply   --server=<id> [--confirm] [--client=z-agenthub] [--config=path]');
  WriteLn(Output, '  config rollback [--client=z-agenthub] [--config=path]');
  WriteLn(Output, '  config history [--client=z-agenthub]');
  WriteLn(Output, '  export-snippet --server=<id>');
  WriteLn(Output, '  add --spec={"id":"...","command":"...","args":[]}');
  WriteLn(Output, '  remove --server=<id>');
  WriteLn(Output, '  selftest');
  WriteLn(Output, '');
  WriteLn(Output, 'global options: --data-dir=<dir> --suite=<ZToolBox dir> --agenthub-config=<path> --json');
  Flush(Output);
end;

function RunCli: Integer;
var
  args: TStringList;
  pos: TStringList;
  i: Integer;
  cmd, sub, opt: string;
  res: TMcpHubResult;
  svc: TMcpHubService;
  o: TCliOptions;
begin
  Result := 0;
  args := TStringList.Create;
  pos := TStringList.Create;
  svc := nil;
  try
    for i := 1 to ParamCount do
      begin
        opt := ParamStr(i);
        args.Add(opt);
        if Copy(opt, 1, 2) <> '--' then pos.Add(opt);
      end;
    if (pos.Count = 0) or HasFlag(args, 'help') or (pos[0] = '/?') then
      begin
        PrintUsage;
        exit(0);
      end;
    cmd := LowerCase(pos[0]);
    sub := '';
    if pos.Count > 1 then sub := LowerCase(pos[1]);
    o.JsonOut := HasFlag(args, 'json');
    o.DataDir := OptValue(args, 'data-dir', '');
    o.SuiteDir := OptValue(args, 'suite', '');
    o.AgentHubConfig := OptValue(args, 'agenthub-config', '');
    o.ServerId := OptValue(args, 'server', '');
    o.Client := OptValue(args, 'client', 'z-agenthub');
    o.ConfigPath := OptValue(args, 'config', '');
    o.TimeoutSec := StrToIntDef(OptValue(args, 'timeout', '0'), 0);
    o.Confirm := HasFlag(args, 'confirm');
    o.ArgsJSON := OptValue(args, 'args', '{}');
    o.SpecJSON := OptValue(args, 'spec', '');
    o.SpecFile := OptValue(args, 'spec-file', '');
    if o.ServerId = '' then
      begin
        if (cmd = 'tools') and (pos.Count > 1) then o.ServerId := pos[1];
        if (cmd = 'call') and (pos.Count > 1) then o.ServerId := pos[1];
      end;

    svc := TMcpHubService.Create(o.DataDir, o.SuiteDir, o.AgentHubConfig);

    if cmd = 'status' then
      PrintResult(svc.Status, o.JsonOut)
    else if cmd = 'list' then
      PrintResult(svc.ListServersJSON, o.JsonOut)
    else if cmd = 'discover' then
      PrintResult(svc.Reload, o.JsonOut)
    else if cmd = 'health' then
      PrintResult(svc.HealthCheck(o.ServerId, o.TimeoutSec * 1000), o.JsonOut)
    else if cmd = 'tools' then
      begin
        if o.ServerId = '' then begin WriteLn(Output, 'error: server id required'); exit(2); end;
        PrintResult(svc.ListToolsJSON(o.ServerId), o.JsonOut);
      end
    else if cmd = 'call' then
      begin
        if pos.Count < 3 then begin WriteLn(Output, 'error: call <server_id> <tool> [--args={}]'); exit(2); end;
        o.ServerId := pos[1];
        o.ToolName := pos[2];
        res := svc.CallTool(o.ServerId, o.ToolName, o.ArgsJSON, o.TimeoutSec * 1000);
        PrintResult(res, o.JsonOut);
        if not res.Ok then Result := 1;
      end
    else if cmd = 'config' then
      begin
        if sub = 'preview' then
          PrintResult(svc.ConfigPreview(o.Client, o.ConfigPath, o.ServerId), o.JsonOut)
        else if sub = 'apply' then
          begin
            res := svc.ConfigApply(o.Client, o.ConfigPath, o.ServerId, o.Confirm);
            PrintResult(res, o.JsonOut);
            if not res.Ok then Result := 1;
          end
        else if sub = 'rollback' then
          begin
            res := svc.ConfigRollback(o.Client, o.ConfigPath);
            PrintResult(res, o.JsonOut);
            if not res.Ok then Result := 1;
          end
        else if sub = 'history' then
          PrintResult(svc.ConfigHistory(o.Client), o.JsonOut)
        else
          begin
            WriteLn(Output, 'error: unknown config subcommand: ' + sub);
            Result := 2;
          end;
      end
    else if cmd = 'export-snippet' then
      begin
        if o.ServerId = '' then begin WriteLn(Output, 'error: --server=<id> required'); exit(2); end;
        res := svc.ExportSnippet(o.ServerId);
        PrintResult(res, o.JsonOut);
        if not res.Ok then Result := 1;
      end
    else if cmd = 'add' then
      begin
        if (o.SpecJSON = '') and (o.SpecFile <> '') and FileExists(o.SpecFile) then
          begin
            with TStringList.Create do
              try
                LoadFromFile(o.SpecFile, TEncoding.UTF8);
                o.SpecJSON := Trim(Text);
              finally
                Free;
              end;
          end;
        if o.SpecJSON = '' then begin WriteLn(Output, 'error: --spec=<json> or --spec-file=<path> required'); exit(2); end;
        res := svc.AddManual(o.SpecJSON);
        PrintResult(res, o.JsonOut);
        if not res.Ok then Result := 1;
      end
    else if cmd = 'remove' then
      begin
        if o.ServerId = '' then begin WriteLn(Output, 'error: --server=<id> required'); exit(2); end;
        res := svc.RemoveManual(o.ServerId);
        PrintResult(res, o.JsonOut);
        if not res.Ok then Result := 1;
      end
    else if cmd = 'selftest' then
      begin
        res := svc.Selftest;
        PrintResult(res, o.JsonOut);
        if not res.Ok then Result := 1;
      end
    else
      begin
        WriteLn(Output, 'error: unknown command: ' + cmd);
        PrintUsage;
        Result := 2;
      end;
  finally
    svc.Free;
    args.Free;
    pos.Free;
  end;
end;

end.