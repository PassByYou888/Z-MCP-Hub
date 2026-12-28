{ Z-MCP Hub - desktop UI entry point (Lazarus LCL) }

program zmcphub_ui;

{$MODE DELPHI}
{$H+}

uses
  SysUtils, Interfaces, Forms, Classes, Dialogs,
  Z.McpHub.DashboardForm;
{$R *.res}

procedure LogUiError(E: Exception);
var
  tf: TextFile;
  hdr, logPath: string;
begin
  try
    logPath := ExtractFilePath(ParamStr(0)) + 'data\ui_error.log';
    ForceDirectories(ExtractFileDir(logPath));
    hdr := FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + ' ' + E.ClassName + ': ' + E.Message;
    if not FileExists(logPath) then
      begin
        AssignFile(tf, logPath);
        Rewrite(tf);
      end
    else
      begin
        AssignFile(tf, logPath);
        Append(tf);
      end;
    try
      WriteLn(tf, hdr);
      Flush(tf);
      DumpExceptionBackTrace(tf);
      Flush(tf);
    finally
      CloseFile(tf);
    end;
  except
  end;
end;

begin
  Application.Scaled := True;
  RequireDerivedFormResource := True;
  Application.Initialize;
  Application.Title := 'Z-MCP Hub';
  try
    Application.CreateForm(TZMcpHubDashboardForm, ZMcpHubDashboard);
  except
    on E: Exception do
      begin
        LogUiError(E);
        MessageDlg('启动失败：' + E.Message, mtError, [mbOK], 0);
        Halt(1);
      end;
  end;
  Application.OnException := ZMcpHubDashboard.DoException;
  Application.Run;
end.