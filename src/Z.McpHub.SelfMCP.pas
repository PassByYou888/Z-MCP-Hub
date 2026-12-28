{ Z-MCP Hub - self MCP stdio server (exposes hub operations to agents) }

unit Z.McpHub.SelfMCP;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

procedure RunSelfMCPServer;

implementation

uses
  SysUtils, Classes, Z.McpHub.Json, Z.McpHub.Types, Z.McpHub.Service;

const
  SELF_TOOL_DEFS =
    '{"name":"mcphub_status","description":"Return Z-MCP Hub version, data/suite directories and registered server count.","inputSchema":{"type":"object","properties":{}}},' +
    '{"name":"mcphub_list_servers","description":"List discovered/registered MCP servers with health, tool count and wiring status.","inputSchema":{"type":"object","properties":{}}},' +
    '{"name":"mcphub_discover","description":"Re-scan ZToolBox installed tools, Z-AgentHub config and manual registry for MCP servers.","inputSchema":{"type":"object","properties":{}}},' +
    '{"name":"mcphub_health_check","description":"Run initialize + tools/list against one server (server_id) or every server when omitted.","inputSchema":{"type":"object","properties":{"server_id":{"type":"string"},"timeout_s":{"type":"integer","description":"per-server timeout in seconds"}}}},' +
    '{"name":"mcphub_list_tools","description":"List tools exposed by one MCP server (name, description, input schema).","inputSchema":{"type":"object","properties":{"server_id":{"type":"string"}},"required":["server_id"]}},' +
    '{"name":"mcphub_call_tool","description":"Call a tool on a registered MCP server over stdio.","inputSchema":{"type":"object","properties":{"server_id":{"type":"string"},"tool":{"type":"string"},"arguments":{"type":"object"},"timeout_s":{"type":"integer"}},"required":["server_id","tool"]}},' +
    '{"name":"mcphub_get_log","description":"Return the recent in-memory operation log lines.","inputSchema":{"type":"object","properties":{}}},' +
    '{"name":"mcphub_config_preview","description":"Preview how one server would be written into a client config (default client: z-agenthub).","inputSchema":{"type":"object","properties":{"server_id":{"type":"string"},"client":{"type":"string"},"config_path":{"type":"string"}},"required":["server_id"]}},' +
    '{"name":"mcphub_config_apply","description":"Write one server into a client config after a backup. Requires confirm=true.","inputSchema":{"type":"object","properties":{"server_id":{"type":"string"},"client":{"type":"string"},"config_path":{"type":"string"},"confirm":{"type":"boolean"}},"required":["server_id","confirm"]}},' +
    '{"name":"mcphub_config_rollback","description":"Restore the client config from the latest apply backup.","inputSchema":{"type":"object","properties":{"client":{"type":"string"},"config_path":{"type":"string"}}}},' +
    '{"name":"mcphub_export_snippet","description":"Export a standard mcpServers JSON snippet for one server under <data>/generated.","inputSchema":{"type":"object","properties":{"server_id":{"type":"string"}},"required":["server_id"]}}';

var
  Svc: TMcpHubService;

function ArgValue(const key: string): string;
var
  i: Integer;
  p: string;
begin
  Result := '';
  for i := 1 to ParamCount do
    begin
      p := ParamStr(i);
      if Copy(p, 1, Length(key)) = key then
        begin
          Result := Trim(Copy(p, Length(key) + 1, MaxInt));
          while (Result <> '') and (Result[1] = '=') do Delete(Result, 1, 1);
        end;
    end;
end;

function InitService: TMcpHubService;
begin
  Result := TMcpHubService.Create(ArgValue('--data-dir'), ArgValue('--suite'), ArgValue('--agenthub-config'));
end;

function ResultJSON(const res: TMcpHubResult): string;
var
  payload: string;
begin
  if Trim(res.Json) <> '' then payload := res.Json else payload := res.Text;
  Result := '{"content":[{"type":"text","text":' + JsonQuote(payload) + '}],"isError":' + LowerCase(BoolToStr(not res.Ok, True)) + '}';
end;

function HandleToolsCall(const paramsJSON: string): string;
var
  p, args: TJValue;
  perr, name, serverId, client, cfgPath, toolName, argsText, timeoutS: string;
  res: TMcpHubResult;
  timeoutMs: Integer;
  confirm: Boolean;
begin
  Result := '';
  if not ParseJSON(paramsJSON, p, perr) then
    exit(ResultJSON(NewResult(False, 'bad params: ' + perr, '')));
  try
    name := p.GetStr('name', '');
    args := p.Prop('arguments');
    if args = nil then args := NewJObject;
    try
      serverId := args.GetStr('server_id', '');
      client := args.GetStr('client', '');
      cfgPath := args.GetStr('config_path', '');
      timeoutMs := args.GetInt('timeout_s', 0) * 1000;
      if name = 'mcphub_status' then res := Svc.Status
      else if name = 'mcphub_list_servers' then res := Svc.ListServersJSON
      else if name = 'mcphub_discover' then res := Svc.Reload
      else if name = 'mcphub_health_check' then res := Svc.HealthCheck(serverId, timeoutMs)
      else if name = 'mcphub_list_tools' then res := Svc.ListToolsJSON(serverId)
      else if name = 'mcphub_call_tool' then
        begin
          toolName := args.GetStr('tool', '');
          argsText := '{}';
          if args.Has('arguments') and (args.Prop('arguments') <> nil) then
            argsText := SerializeJSON(args.Prop('arguments'));
          res := Svc.CallTool(serverId, toolName, argsText, timeoutMs);
        end
      else if name = 'mcphub_get_log' then res := Svc.GetLog
      else if name = 'mcphub_config_preview' then res := Svc.ConfigPreview(client, cfgPath, serverId)
      else if name = 'mcphub_config_apply' then
        begin
          confirm := args.GetBool('confirm', False);
          res := Svc.ConfigApply(client, cfgPath, serverId, confirm);
        end
      else if name = 'mcphub_config_rollback' then res := Svc.ConfigRollback(client, cfgPath)
      else if name = 'mcphub_export_snippet' then res := Svc.ExportSnippet(serverId)
      else res := NewResult(False, 'unknown tool: ' + name, '');
      Result := ResultJSON(res);
    finally
      if p.Prop('arguments') = nil then args.Free;
    end;
  finally
    p.Free;
  end;
end;

function HandleRequest(const line: string): string;
var
  v, idv: TJValue;
  perr, method, idText, paramsText: string;
  hasId: Boolean;
  params: TJValue;
  resp: string;
begin
  Result := '';
  if not ParseJSON(line, v, perr) then exit;
  try
    method := v.GetStr('method', '');
    idv := v.Prop('id');
    hasId := (idv <> nil) and (idv.Kind <> jkNull);
    idText := JsonIDText(idv);
    if not hasId then exit(''); { notification: no response }
    if method = 'initialize' then
      begin
        resp := '{"protocolVersion":"' + MCPHUB_PROTOCOL + '","capabilities":{"tools":{"listChanged":false}},' +
          '"serverInfo":{"name":"z-mcphub-mcp","version":"' + MCPHUB_VERSION + '"}}';
      end
    else if method = 'ping' then resp := '{}'
    else if method = 'tools/list' then resp := '{"tools":[' + SELF_TOOL_DEFS + ']}'
    else if method = 'tools/call' then
      begin
        params := v.Prop('params');
        if params <> nil then paramsText := SerializeJSON(params) else paramsText := '{}';
        resp := HandleToolsCall(paramsText);
      end
    else if method = 'resources/list' then resp := '{"resources":[]}'
    else if method = 'prompts/list' then
      resp := '{"prompts":[{"name":"wire_new_server","description":"How to wire a new Z MCP server into Z-AgentHub with preview, apply, verify and rollback."},' +
        '{"name":"diagnose_server","description":"How to diagnose a failing MCP server using health check, tools list and stderr log."},' +
        '{"name":"inventory","description":"How to compare ZToolBox discovery with the wired Z-AgentHub server list."}]}'
    else
      begin
        Result := '{"jsonrpc":"2.0","id":' + idText + ',"error":{"code":-32601,"message":' +
          JsonQuote('method not found: ' + method) + '}}';
        exit;
      end;
    Result := '{"jsonrpc":"2.0","id":' + idText + ',"result":' + resp + '}';
  finally
    v.Free;
  end;
end;

procedure RunSelfMCPServer;
var
  line, resp: string;
begin
  Svc := InitService;
  try
    SetTextLineEnding(Output, #10);
    while not Eof(Input) do
      begin
        ReadLn(Input, line);
        while (line <> '') and (line[1] <> '{') and (line[1] <> '[') do
          Delete(line, 1, 1);
        line := TrimRight(line);
        if line = '' then continue;
        resp := HandleRequest(line);
        if resp <> '' then
          begin
            WriteLn(Output, resp);
            Flush(Output);
          end;
      end;
  finally
    Svc.Free;
  end;
end;

end.