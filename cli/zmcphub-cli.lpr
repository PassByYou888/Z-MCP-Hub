{ Z-MCP Hub - CLI entry point (console) }

program zmcphub_cli;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

uses
  SysUtils
  {$IFDEF MSWINDOWS}, Windows{$ENDIF}
  , Z.McpHub.Cli;

begin
  SetMultiByteConversionCodePage(CP_UTF8);
  {$IFDEF MSWINDOWS}
  SetConsoleOutputCP(65001);
  {$ENDIF}
  ExitCode := RunCli;
end.