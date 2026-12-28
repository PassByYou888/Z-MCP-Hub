{ Z-MCP Hub - design tokens for the Flux Workbench LCL UI }

unit Z.McpHub.Theme;

{$MODE DELPHI}
{$H+}
{$CODEPAGE UTF8}

interface

uses
  Graphics;

type
  TMHTheme = record
    Dark: Boolean;
    PageBg, Surface, SurfaceAlt, SurfaceHover, Border, BorderStrong: TColor;
    TopBar, StatusBg: TColor;
    TextPrimary, TextSecondary, TextMuted: TColor;
    Accent, AccentSoft: TColor;
    Success, SuccessSoft, Warning, WarningSoft, Danger, DangerSoft: TColor;
    OnAccent: TColor;
  end;

var
  CurrentTheme: TMHTheme;
  CurrentUIThemeDark: Boolean = False;

function ThemeLight: TMHTheme;
function ThemeDark: TMHTheme;
function ThemeFor(Dark: Boolean): TMHTheme;
procedure SetCurrentTheme(Dark: Boolean);
function ThemeUiFont: string;
function ThemeMonoFont: string;

implementation

function C(R, G, B: Byte): TColor;
begin
  Result := RGBToColor(R, G, B);
end;

function ThemeLight: TMHTheme;
begin
  Result.Dark := False;
  Result.PageBg := C(243, 245, 251);
  Result.Surface := C(255, 255, 255);
  Result.SurfaceAlt := C(248, 250, 252);
  Result.SurfaceHover := C(238, 242, 255);
  Result.Border := C(221, 228, 240);
  Result.BorderStrong := C(199, 210, 229);
  Result.TopBar := C(255, 255, 255);
  Result.StatusBg := C(236, 240, 247);
  Result.TextPrimary := C(15, 23, 42);
  Result.TextSecondary := C(71, 85, 105);
  Result.TextMuted := C(114, 129, 153);
  Result.Accent := C(67, 56, 202);
  Result.AccentSoft := C(224, 231, 255);
  Result.Success := C(21, 128, 61);
  Result.SuccessSoft := C(220, 252, 231);
  Result.Warning := C(180, 83, 9);
  Result.WarningSoft := C(254, 243, 199);
  Result.Danger := C(190, 18, 60);
  Result.DangerSoft := C(255, 228, 230);
  Result.OnAccent := C(255, 255, 255);
end;

function ThemeDark: TMHTheme;
begin
  Result.Dark := True;
  Result.PageBg := C(11, 17, 32);
  Result.Surface := C(17, 26, 46);
  Result.SurfaceAlt := C(23, 35, 60);
  Result.SurfaceHover := C(30, 45, 77);
  Result.Border := C(38, 54, 84);
  Result.BorderStrong := C(51, 71, 107);
  Result.TopBar := C(15, 23, 42);
  Result.StatusBg := C(13, 22, 41);
  Result.TextPrimary := C(230, 238, 249);
  Result.TextSecondary := C(168, 184, 208);
  Result.TextMuted := C(127, 147, 176);
  Result.Accent := C(129, 140, 248);
  Result.AccentSoft := C(30, 42, 82);
  Result.Success := C(74, 222, 128);
  Result.SuccessSoft := C(18, 58, 36);
  Result.Warning := C(251, 191, 36);
  Result.WarningSoft := C(61, 46, 11);
  Result.Danger := C(251, 113, 133);
  Result.DangerSoft := C(67, 21, 38);
  Result.OnAccent := C(11, 17, 32);
end;

function ThemeFor(Dark: Boolean): TMHTheme;
begin
  if Dark then Result := ThemeDark else Result := ThemeLight;
end;

procedure SetCurrentTheme(Dark: Boolean);
begin
  CurrentUIThemeDark := Dark;
  CurrentTheme := ThemeFor(Dark);
end;

function ThemeUiFont: string;
begin
  Result := 'Microsoft YaHei UI';
end;

function ThemeMonoFont: string;
begin
  Result := 'Consolas';
end;

initialization
  SetCurrentTheme(False);
end.