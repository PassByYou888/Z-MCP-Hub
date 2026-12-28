# Z-MCP Hub

**Z-series MCP runtime presentation center + wiring and debugging center** — the main window is a long-running monitoring board: it discovers every MCP server across ZToolBox installs and Z-AgentHub config, periodically health-checks them and presents KPIs, a service matrix, health distribution, latency trends, selected-service details and an event stream. Trial calls, safe wiring and rollback remain available under Settings → Advanced Workbench, with CLI and self-hosted MCP entry points sharing one service layer.

- Form: **Lazarus/LCL host form + Z.DrawEngine canvas (`zmcphub-ui.exe`) + CLI (`zmcphub-cli.exe`) + self-hosted MCP stdio server (`zmcphub-mcp.exe`)** sharing one service layer (`src/Z.McpHub.Service.pas`).
- Version `1.1.0` ｜ MCP protocol `2025-06-18` ｜ Platform: Windows x64 (FPC + Lazarus/LCL, pure Pascal, no Delphi dependency)
- License: GPL-3.0-or-later (third-party: see [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [LICENSES/](LICENSES/))
- Homepage: <https://zpascal.net/project.html?id=z-mcphub> ｜ Repos: GitHub `PassByYou888/Z-MCP-Hub`, Gitee `passbyyou888/Z-MCP-Hub`

> **New here?** Diagrams below use Chinese labels; see [docs/USER_GUIDE.md](docs/USER_GUIDE.md) (Chinese plain-language guide) for a click-by-click walkthrough.

![Main window](docs/screenshots/zmcphub-ui-main.png)

## What it is (plain words)

Think of each Z-series tool as shipping a small **MCP server** (a "helper plug-in"). **Z-AgentHub is the boss** that hires those helpers so an AI can get work done. **Z-MCP Hub is the HR office + clinic + switchboard operator**:

- **HR office**: collects every server name scattered across ZToolBox, Z-AgentHub config and manual registrations, merges and de-duplicates them (**discover**);
- **Clinic**: shakes hands with every server one by one to see who is alive, how slow it is and how many tools it exposes; lists tools and lets you trial-call one (**health check**, **tool inventory**, **trial call**);
- **Switchboard operator**: before wiring a server into Z-AgentHub it shows you a read-only preview, writes only after you confirm, backs up the original first and lets you roll back byte-for-byte;
- **Translator**: exports a standard `mcpServers` snippet for LM Studio, Claude Desktop, VS Code or any other MCP client.

### How it relates to Z-AgentHub (complement, not a replacement)

![Z-MCP Hub vs Z-AgentHub](docs/images/01-positioning-vs-agenthub.png)

| Question you have | Use |
| --- | --- |
| Chat with AI, call tools, run tasks | Z-AgentHub (host) |
| How many MCP servers exist and who is alive | Z-MCP Hub (health) |
| Which tools a server exposes, does it work | Z-MCP Hub (inventory + trial) |
| Wire into Z-AgentHub without breaking JSON | Z-MCP Hub (preview/backup/rollback) |
| Use the same servers from other clients | Z-MCP Hub (export snippet) |

## Choose an entry point

![Which entry point](docs/images/06-choose-entry.png)

- **Desktop workbench `zmcphub-ui.exe`** — first-time users who prefer clicking buttons.
- **CLI `zmcphub-cli.exe`** — scripts, batch runs and automation (14 subcommands, all support `--json`).
- **Self-hosted MCP `zmcphub-mcp.exe`** — let an AI inspect and wire servers during a chat (11 `mcphub_*` tools, 3 prompts).

## Typical workflows

**Inspect and troubleshoot in 5 steps:**

![Inspect and troubleshoot](docs/images/03-workflow-inspect-troubleshoot.png)

**Wire a server into Z-AgentHub safely (preview → backup → write → rollback):**

![Safe wiring](docs/images/04-workflow-safe-wiring.png)

**Where data comes from and where it is stored:**

![Data sources](docs/images/05-data-sources-and-storage.png)

**Architecture: one service layer, three entry points:**

![Architecture](docs/images/02-architecture.png)

## Features

- **Unified discovery** from ZToolBox `data/installed.json`, Z-AgentHub `sources.mcp_servers`, manual registry (`add --spec-file`) and `ZMCPHUB_SCAN_DIRS`; merged and de-duplicated, with `wired_clients` marked.
- **Health check** per server: MCP `initialize` + `tools/list`, recording `ok/fail`, latency ms, server name/version/protocol, tool count.
- **Tool inventory and trial calls**: list tools with descriptions/schemas; call any tool with JSON arguments.
- **Z-AgentHub config adapter**: `config preview` → `config apply --confirm` (backup to `<data>\backups\`, atomic replace, history) → `config rollback` (restore backup) → `config history`.
- **Snippet export**: `export-snippet --server=<id>` writes a ready-to-paste `mcpServers` snippet under `<data>/generated`.
- **Self-hosted MCP server**: `zmcphub-mcp.exe` exposes 11 `mcphub_*` tools and 3 prompts (`wire_new_server`, `diagnose_server`, `inventory`).
- **Runtime presentation board (v1.1.0 main window)**: few controls (Start monitoring / Stop / Settings / Fullscreen / Close) and rich live state: 6 KPIs, service matrix with latency sparklines, health donut, average/max latency trend, selected-service detail and event stream. Light Flux Workbench and dark monitoring themes, F5/F6/F8/F11/Esc shortcuts, fullscreen long-run mode, `ui.ini` persistence plus `monitor\metrics.csv` and `monitor\events.log` replay at startup.
- **Advanced workbench (retained)**: previous LCL three-column debugging UI (service list / detail / tool list & trial call / log), opened from Settings → Advanced Workbench.
- **Desktop workbench**: light/dark themes, local absolute paths masked as `<ZToolBox>`, `<Z-AgentHub>`, `<data>`.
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

- Start / idle: `docs/screenshots/zmcphub-ui-main.png`
- Monitoring two real rounds (11/11 ok, 113 tools, latency trend + event stream): `docs/screenshots/zmcphub-ui-monitoring.png`
- Dark monitoring board: `docs/screenshots/zmcphub-ui-dark.png`
- Settings dialog: `docs/screenshots/zmcphub-ui-settings.png`

## Docs

`docs/USER_GUIDE.md` (plain-language Chinese guide), `docs/CLI.md`, `docs/MCP_API.md`, `docs/MCP_INVENTORY.md`, `docs/PRODUCT.md`, `docs/DESIGN.md`, `docs/UI_DESIGN.md`, `docs/architecture.md`, `docs/verification.md`, `docs/images/` (11 diagrams: 01-07 generated by `scripts/make_diagrams.py`; 08-11 generated with Z.ImLang image description language from `docs/diagrams/*.ims` via `scripts/render_imlang_diagrams.ps1`), `docs/diagrams/`, `docs/screenshots/`, `PLATFORM_COMPATIBILITY.md`, `CHANGELOG.md`.

## Verification summary

- Build: `projects=3 failed=0 warnings=0` (Release: cli / mcp / ui).
- `health --timeout=30`: **11 ok / 0 failed** on the reference machine (zsd-studio, z-imlang, z-fontstudio, z-fontbuilder, z-iconstudio, z-updatecenter, zsearch, zwiki, zsd, ztts, zasr).
- `selftest`: ok (discover, health, tools/list, tools/call, config apply+rollback round trip).
- `tests/agenthub_e2e.py`: real Z-AgentHub `HubConfig` + `ToolRegistry` + `hub_mcp.add_stdio_mcp_tools` against `zmcphub-mcp.exe` on a temp config copy — 7 servers recognized, 11 `mcp__z-mcphub__*` tools registered, `registry.call` succeeded, rollback restored byte-for-byte, real config untouched — **10/10 PASS**.
- UI (v1.1.0): `scripts/ui_smoke.ps1` drives the real UI (F5 two real rounds → RIGHT select → F8 settings/dark/save → F11 1456→1920→1446 restore → F6 stop → close), captures four single-window screenshots and prints `UI_SMOKE_OK`; `ui.ini` persists `Dark=1`, `metrics.csv` has 2 round rows, no text overlap after visual review.

## License

GPL-3.0-or-later © 2026 老张 (PassByYou888). Third-party components bundled in `dep/` are documented in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) and [LICENSES/](LICENSES/).