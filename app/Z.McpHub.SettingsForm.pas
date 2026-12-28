{ Z-MCP Hub - settings dialog for the runtime presentation center }

unit Z.McpHub.SettingsForm;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  SysUtils, Classes, Controls, Forms, StdCtrls, ExtCtrls, Dialogs, Graphics,
  Z.McpHub.Theme;

type
  TZMcpHubSettingsForm = class(TForm)
    pnlHead: TPanel;
    lblTitle: TLabel;
    lblSub: TLabel;
    pnlBody: TPanel;
    lblTheme: TLabel;
    rbLight: TRadioButton;
    rbDark: TRadioButton;
    lblInterval: TLabel;
    edInterval: TEdit;
    lblIntervalHint: TLabel;
    cbAutoStart: TCheckBox;
    cbFullScreen: TCheckBox;
    lblPathsTitle: TLabel;
    lblPaths: TLabel;
    pnlFoot: TPanel;
    btnAdvanced: TButton;
    btnCancel: TButton;
    btnOk: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormShow(Sender: TObject);
    procedure rbThemeClick(Sender: TObject);
    procedure btnAdvancedClick(Sender: TObject);
    procedure btnCancelClick(Sender: TObject);
    procedure btnOkClick(Sender: TObject);
  private
    procedure ApplyDialogTheme;
  public
    InitDark: Boolean;
    InitInterval: Integer;
    InitAutoStart: Boolean;
    InitFullScreen: Boolean;
    DataDirText: string;
    SuiteText: string;
    AgentHubText: string;
    SelectedDark: Boolean;
    IntervalSec: Integer;
    AutoStart: Boolean;
    StartFull: Boolean;
    OpenAdvanced: Boolean;
  end;

implementation

{$R *.lfm}

procedure TZMcpHubSettingsForm.FormCreate(Sender: TObject);
begin
  OpenAdvanced := False;
  SelectedDark := False;
  IntervalSec := 30;
  AutoStart := True;
  StartFull := False;
end;

procedure TZMcpHubSettingsForm.ApplyDialogTheme;
var
  T: TMHTheme;
begin
  { Native Windows radio/checkbox text does not follow Font.Color under dark
    window colors; keep the dialog in the light Flux Workbench palette so every
    option stays readable. Theme preview applies after Save. }
  T := ThemeFor(False);
  Color := T.PageBg;
  pnlBody.Color := T.PageBg;
  pnlHead.Color := T.TopBar;
  pnlFoot.Color := T.TopBar;
  lblTitle.Font.Color := T.TextPrimary;
  lblSub.Font.Color := T.TextSecondary;
  lblTheme.Font.Color := T.TextPrimary;
  lblInterval.Font.Color := T.TextPrimary;
  lblPathsTitle.Font.Color := T.TextPrimary;
  lblPaths.Font.Color := T.TextSecondary;
  lblIntervalHint.Font.Color := T.TextSecondary;
  rbLight.Font.Color := T.TextPrimary;
  rbDark.Font.Color := T.TextPrimary;
  cbAutoStart.Font.Color := T.TextPrimary;
  cbFullScreen.Font.Color := T.TextPrimary;
  edInterval.Color := T.Surface;
  edInterval.Font.Color := T.TextPrimary;
  btnAdvanced.Font.Color := T.TextPrimary;
end;

procedure TZMcpHubSettingsForm.FormShow(Sender: TObject);
begin
  rbDark.Checked := InitDark;
  rbLight.Checked := not InitDark;
  edInterval.Text := IntToStr(InitInterval);
  cbAutoStart.Checked := InitAutoStart;
  cbFullScreen.Checked := InitFullScreen;
  lblPaths.Caption := '数据目录：' + DataDirText + LineEnding +
    '工具套件：' + SuiteText + LineEnding +
    'Z-AgentHub 配置：' + AgentHubText;
  ApplyDialogTheme;
end;

procedure TZMcpHubSettingsForm.rbThemeClick(Sender: TObject);
begin
  ApplyDialogTheme;
end;

procedure TZMcpHubSettingsForm.btnAdvancedClick(Sender: TObject);
begin
  OpenAdvanced := True;
  ModalResult := mrYes;
end;

procedure TZMcpHubSettingsForm.btnCancelClick(Sender: TObject);
begin
  ModalResult := mrCancel;
end;

procedure TZMcpHubSettingsForm.btnOkClick(Sender: TObject);
var
  v: Integer;
begin
  v := StrToIntDef(Trim(edInterval.Text), -1);
  if (v < 5) or (v > 3600) then
    begin
      MessageDlg('巡检间隔必须是 5–3600 之间的整数秒。', mtWarning, [mbOK], 0);
      edInterval.SetFocus;
      Exit;
    end;
  SelectedDark := rbDark.Checked;
  IntervalSec := v;
  AutoStart := cbAutoStart.Checked;
  StartFull := cbFullScreen.Checked;
  ModalResult := mrOK;
end;

end.