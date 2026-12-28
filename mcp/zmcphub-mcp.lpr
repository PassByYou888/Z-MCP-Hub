{ Z-MCP Hub - self MCP stdio server entry point }

program zmcphub_mcp;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

uses
  SysUtils, Z.McpHub.SelfMCP;

begin
  SetMultiByteConversionCodePage(CP_UTF8);
  RunSelfMCPServer;
end.