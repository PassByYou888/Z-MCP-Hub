# Z-MCP Hub

**Z-series MCP service discovery, health-check, trial-call and client-wiring center** — one place to discover every MCP server scattered across ZToolBox installs, Z-AgentHub config and manual registrations; run MCP handshakes; inspect and trial-call tools; wire a server into Z-AgentHub with automatic backup and one-command rollback; and expose all of this back to any MCP client through a self-hosted stdio MCP server.

- Form: **Lazarus/LCL desktop workbench (`zmcphub-ui.exe`) + CLI (`zmcphub-cli.exe`) + self-hosted MCP stdio server (`zmcphub-mcp.exe`)** sharing one service layer (`src/Z.McpHub.Service.pas`).
- Version `1.0.0` ｜ MCP protocol `2025-06-18` ｜ Platform: Windows x64 (FPC + Lazarus/LCL, pure Pascal, no Delphi dependency)
- License: GPL-3.0-or-later (third-party: see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [LICENSES/](LICENSES/))
- Homepage: <https://zpascal.net/project.html?id=z-mcphub> ｜ Repos: GitHub `PassByYou888/Z-MCP-Hub`, Gitee `passbyyou888/Z-MCP-Hub`

![Main window](docs/screenshots/zmcphub-ui-main.png)

## Features

- **Unified discovery** from ZToolBox `data/installed.json`, Z-AgentHub `sources.mcp_servers`, manual registry (`add --spec-file`) and `ZMCPHUB_SCAN_DIRS`; merged and de-duplicated, with `wired_clients` marked.
- **Health check** per server: MCP `initialize` + `tools/list`, recording `ok/fail`, latency ms, server name/version/protocol, tool count.
- **Tool inventory and trial calls**: list tools with descriptions/schemas; call any tool with JSON arguments.
- **Z-AgentHub config adapter**: `config preview` → `config apply --confirm` (backup to `<data>\backups\`, atomic replace, history) → `config rollback` (restore backup) → `config history`.
- **Snippet export**: `export-snippet --server=<id>` writes a ready-to-paste `mcpServers` snippet under `<data>/generated`.
- **Self-hosted MCP server**: `zmcphub-mcp.exe` exposes 11 `mcphub_*` tools and 3 prompts (`wire_new_server`, `diagnose_server`, `inventory`).
- **Desktop workbench**: single-window LCL layout, light/dark themes, long operations run via zShell child process (non-blocking UI), local absolute paths masked as `<ZToolBox>`, `<Z-AgentHub>`, `<data>`.
- **Safe writes**: every write is backed up first, applied atomically, and can be rolled back byte-for-byte.

## Quick start

```powershell
# Desktop workbench
.\demos\lazarus\Binary\zmcphub-ui.exe

# CLI
.\demos\lazarus\Binary\zmcphub-cli.exe status
.\demos\lazarus\Binary\zmcphub-cli.exe discover
.\demos\lazarus\Binary\zmcphub-cli.exe health --timeout=30
.\demos\lazarus\Binary\zmcphub-cli.exe tools z-iconstudio
.\demos\lazarus\Binary\zmcphub-cli.exe call z-iconstudio iconstudio_selfcheck --args={}
.\demos\lazarus\Binary\zmcphub-cli.exe config preview --server=z-iconstudio
.\demos\lazarus\Binary\zmcphub-cli.exe config apply --server=z-iconstudio --confirm
.\demos\lazarus\Binary\zmcphub-cli.exe config rollback
```

Path resolution order: `--suite` / `--agenthub-config` / `--data-dir` → env `ZTOOLBOX_ROOT` / `Z_AGENTHUB_CONFIG` → relative to executable → scan local drives for `ZToolBox\data\installed.json`. No hardcoded drive letters.

Build from source (FPC 3.2.2+, Lazarus LCL, PascalMake):

```powershell
pmmake pmmake.pms --build
.\scripts\build.ps1
.\scripts\smoke_test.ps1
```

Use as an MCP server from any client:

```json
{
  "mcpServers": {
    "z-mcphub": {
      "command": "<extracted dir>/demos/lazarus/Binary/zmcphub-mcp.exe",
      "args": ["--suite=<ZToolBox dir>", "--agenthub-config=<Z-AgentHub config>"]
    }
  }
}
```

## Screenshots

- Main window: `docs/screenshots/zmcphub-ui-main.png`
- Health check finished (11/11 ok): `docs/screenshots/zmcphub-ui-health.png`
- Tool list of zsd-studio: `docs/screenshots/zmcphub-ui-tools.png`
- Dark theme: `docs/screenshots/zmcphub-ui-dark.png`

## Docs

`docs/CLI.md`, `docs/MCP_API.md`, `docs/MCP_INVENTORY.md`, `docs/PRODUCT.md`, `docs/DESIGN.md`, `docs/UI_DESIGN.md`, `docs/architecture.md`, `docs/verification.md`, `PLATFORM_COMPATIBILITY.md`, `CHANGELOG.md`.

## Verification summary

- Build: `projects=3 failed=0 warnings=0` (Release: cli / mcp / ui).
- `health --timeout=30`: **11 ok / 0 failed** on the reference machine (zsd-studio, z-imlang, z-fontstudio, z-fontbuilder, z-iconstudio, z-updatecenter, zsearch, zwiki, zsd, ztts, zasr).
- `selftest`: ok (discover, health, tools/list, tools/call, config apply+rollback round trip).
- `tests/agenthub_e2e.py`: real Z-AgentHub `HubConfig` + `ToolRegistry` + `hub_mcp.add_stdio_mcp_tools` against `zmcphub-mcp.exe` on a temp config copy — 7 servers recognized, 11 `mcp__z-mcphub__*` tools registered, `registry.call` succeeded, rollback restored byte-for-byte, real config untouched — **10/10 PASS**.
- UI: four single-window screenshots taken after real control clicks; DPI audit passes; no drive-letter paths visible.

## License

GPL-3.0-or-later © 2026 老张 (PassByYou888). Third-party components bundled in `dep/` are documented in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [LICENSES/](LICENSES/).