# Z-MCP Hub

**Z 系 MCP 服务接入与调试中心** —— 把本机 ZToolBox 已安装工具与 Z-AgentHub 配置里散布的 MCP 服务集中发现、统一健康检查、在线试调工具、一键接入客户端（自动备份 + 可回滚），并以自举 MCP 服务（`zmcphub-mcp.exe`）把整套能力反哺给任意 MCP 客户端。

- 形态：**Lazarus/LCL 桌面工作台（`zmcphub-ui.exe`）+ 命令行（`zmcphub-cli.exe`）+ 自举 MCP stdio 服务（`zmcphub-mcp.exe`）**，三者共用同一服务层 `src/Z.McpHub.Service.pas`。
- 版本：`1.0.0` ｜ MCP 协议：`2025-06-18` ｜ 平台：Windows x64（FPC + Lazarus/LCL，纯 Pascal，无 Delphi 依赖）
- 许可：GPL-3.0-or-later（第三方见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [LICENSES/](LICENSES/)）
- 主页：<https://zpascal.net/project.html?id=z-mcphub> ｜ 仓库：GitHub `PassByYou888/Z-MCP-Hub` ｜ Gitee `passbyyou888/Z-MCP-Hub`

![主界面 · 服务列表与详情](docs/screenshots/zmcphub-ui-main.png)

## 1. 它解决什么问题

Z 系工具已经有 10+ 个内置 MCP 服务（zsd-studio、z-imlang、z-fontstudio、z-fontbuilder、z-iconstudio、z-updatecenter、zsearch、zwiki、zsd、ztts、zasr 等），但它们分散在不同发现来源：有的登记在 ZToolBox 的 `data/installed.json`，有的写在 Z-AgentHub 的 `sources.mcp_servers`，有的需要手工登记。结果是：

- 不知道哪个服务能连、握手是否成功、暴露哪些工具；
- 想把某个服务接入 Z-AgentHub，要手改 JSON，改坏了没有备份、无法一键还原；
- 外部 MCP 客户端无法反向调用这套「发现 + 体检 + 试调 + 接入」能力。

Z-MCP Hub 用一个工作台把这条链路打通：**发现 → 健康检查 → 工具清单 → 试调 → 生成配置预览 → 备份写入 → 回滚**，UI、CLI、MCP 三端同构。

## 2. 功能特性

- **统一发现**：扫描 ZToolBox `installed.json`、Z-AgentHub `z_agenthub.json` 的 `sources.mcp_servers`、以及手工登记（`add --spec` / `--spec-file`），自动去重合并（同名 stdio 服务合并，并标记 `wired_clients`）。
- **健康检查**：对每个服务执行 MCP `initialize` + `tools/list` 握手，记录 `ok/fail`、耗时 ms、工具数、服务端名称/版本/协议；支持全部检查或单服务检查与超时设置。
- **工具清单与试调**：列出某服务的全部工具（名称 + 描述 + inputSchema），填 JSON 参数直接 `tools/call` 并查看结果。
- **Z-AgentHub 配置适配器**：`config preview` 只读生成前后差异与哈希；`config apply --confirm` 先备份原配置再写入 `mcpServers` 条目；`config rollback` 按备份逐字节还原；`config history` 查看备份历史。
- **配置片段导出**：`export-snippet --server=<id>` 输出可直接粘贴到任意 MCP 客户端配置的 `mcpServers` 片段。
- **自举 MCP 服务**：`zmcphub-mcp.exe` 以 stdio MCP 服务暴露 11 个 `mcphub_*` 工具（状态、列表、发现、体检、工具清单、试调、日志、配置预览/写入/回滚、片段导出），并附带 3 个提示模板（`wire_new_server` / `diagnose_server` / `inventory`）。
- **桌面工作台**：LCL 单窗口三栏布局（服务列表 / 详情 / 工具与试调 / 日志），浅色 + 深色主题切换；耗时操作走 zShell 子进程调用 CLI，不阻塞界面；界面与日志中的本机绝对路径统一脱敏为 `<ZToolBox>`、`<Z-AgentHub>`、`<data>`。
- **安全写入**：每次写入前自动备份到 `<data>\backups\`，写入为原子替换（临时文件 + 替换），回滚逐字节校验哈希。

## 3. 界面截图

浅色主界面（11 个 MCP 服务已发现，详情区显示来源、命令、CWD、服务端版本）：

![主界面](docs/screenshots/zmcphub-ui-main.png)

健康检查完成（11/11 正常，含各服务耗时与工具数）：

![健康检查](docs/screenshots/zmcphub-ui-health.png)

选中服务读取工具列表并显示工具描述：

![工具列表](docs/screenshots/zmcphub-ui-tools.png)

深色主题：

![深色主题](docs/screenshots/zmcphub-ui-dark.png)

## 4. 快速开始

### 4.1 直接运行（发布 ZIP 解压后）

发布包解压后目录为 `Z-MCP-Hub-1.0.0-win64\`，可执行文件在 `demos\lazarus\Binary\`，数据目录默认在其下 `data\`（首次运行自动创建 `backups\`、`generated\`、`selftest\`）。

```powershell
# 桌面工作台
.\demos\lazarus\Binary\zmcphub-ui.exe

# 命令行：查看状态 / 发现 / 体检
.\demos\lazarus\Binary\zmcphub-cli.exe status
.\demos\lazarus\Binary\zmcphub-cli.exe discover
.\demos\lazarus\Binary\zmcphub-cli.exe health --timeout=30

# 把 z-iconstudio 接入 Z-AgentHub（先预览，再确认写入，可回滚）
.\demos\lazarus\Binary\zmcphub-cli.exe config preview --server=z-iconstudio
.\demos\lazarus\Binary\zmcphub-cli.exe config apply --server=z-iconstudio --confirm
.\demos\lazarus\Binary\zmcphub-cli.exe config rollback
```

套件根目录与 Z-AgentHub 配置路径按以下顺序解析（无需硬编码）：

1. 命令行参数 `--suite=<dir>` / `--agenthub-config=<file>`；
2. 环境变量 `ZTOOLBOX_ROOT` / `Z_AGENTHUB_CONFIG`；
3. 默认探测常见安装位置（由 `src/Z.McpHub.Store.pas` 的解析器处理）。

### 4.2 从源码构建

依赖：Free Pascal 3.2.2+、Lazarus 3.x（含 LCL 组件与 `windres`）、PascalMake（`pmmake.exe`）。

```powershell
# 仓库根目录执行
pmmake pmmake.pms --build
# 输出：demos\lazarus\Binary\zmcphub-cli.exe / zmcphub-mcp.exe / zmcphub-ui.exe（Release 模式）
```

也可以直接用仓库脚本：

```powershell
.\scripts\build.ps1          # 调 pmmake 编译三工程 + 可选 DPI 审计修复
.\scripts\smoke_test.ps1     # CLI 冒烟：status / discover / selftest（不触碰真实客户端配置）
```

### 4.3 作为 MCP 服务接入任意客户端

```json
{
  "mcpServers": {
    "z-mcphub": {
      "command": "<解压目录>/demos/lazarus/Binary/zmcphub-mcp.exe",
      "args": ["--suite=<ZToolBox 目录>", "--agenthub-config=<Z-AgentHub 配置文件>"]
    }
  }
}
```

接入 Z-AgentHub 后，工具以 `mcp__z-mcphub__mcphub_status` 等名称注册（命名规则 `mcp__<server_id>__<tool>`）。

## 5. 命令速览

CLI 完整说明见 [docs/CLI.md](docs/CLI.md)；自举 MCP 工具见 [docs/MCP_API.md](docs/MCP_API.md)；发现来源与 11 个服务清单见 [docs/MCP_INVENTORY.md](docs/MCP_INVENTORY.md)。

| 命令 | 作用 |
| --- | --- |
| `status` | Hub 状态（版本、协议、数据目录、服务数） |
| `list` | 列出已发现/已登记服务 |
| `discover` | 重新扫描 ZToolBox / Z-AgentHub / 手工登记 |
| `health [--server=id] [--timeout=sec]` | 握手体检（initialize + tools/list） |
| `tools <server_id>` | 列出某服务工具 |
| `call <server_id> <tool> [--args={}]` | 试调工具（可加 `--timeout=sec`） |
| `config preview --server=<id>` | 只读预览 Z-AgentHub 配置变更 |
| `config apply --server=<id> --confirm` | 备份后写入配置 |
| `config rollback` | 回滚最近一次接入（`config history` 看历史） |
| `export-snippet --server=<id>` | 导出 mcpServers 片段 |
| `add --spec-file=<path>` | 手工登记服务（`remove --server=<id>` 移除） |
| `selftest` | 内置自检（发现、体检、tools/list、tools/call、配置闭环） |

> 上表为速览；每条命令的参数与输出格式见 [docs/CLI.md](docs/CLI.md)。

## 6. 目录结构

- `src/`：核心单元（`Z.McpHub.Json` / `Types` / `Store` / `Client` / `Config` / `Service` / `SelfMCP` / `Cli` / `Theme`）
- `app/`：LCL 工作台窗体（`Z.McpHub.Form.pas/.lfm`）、`zmcphub-ui.lpr/.lpi/.manifest/.rc/.res`
- `cli/`：命令行入口（`zmcphub-cli.lpr/.lpi`）
- `mcp/`：自举 MCP stdio 服务入口（`zmcphub-mcp.lpr/.lpi`）
- `dep/`：Z 系编译闭包（见 `THIRD_PARTY_NOTICES.md`）
- `docs/`：产品/设计/架构/API/CLI/验证文档与 `screenshots/`
- `scripts/`：`build.ps1`、`smoke_test.ps1`、`package.ps1`、`capture_window.ps1`、`ui_smoke.ps1`
- `installer/`：安装与 Z-UpdateCenter 登记脚本
- `tests/`：`agenthub_e2e.py`（真实 Z-AgentHub 配置副本端到端验证）
- `pmmake.pms`：PascalMake 工程定义（三工程：ZMcpHubCli / ZMcpHubMcp / ZMcpHubUI）

## 7. 验证摘要

- 构建：`projects=3 failed=0 warnings=0`，Release 输出 `zmcphub-cli.exe` / `zmcphub-mcp.exe` / `zmcphub-ui.exe`。
- CLI 体检：`health --timeout=30` 结果 **11 ok / 0 failed**（zsd-studio、z-imlang、z-fontstudio、z-fontbuilder、z-iconstudio、z-updatecenter、zsearch、zwiki、zsd、ztts、zasr）。
- 自检：`selftest` 通过（discover 11、health、tools/list、tools/call、config apply+rollback 闭环）。
- 端到端：`tests/agenthub_e2e.py` 使用 Z-AgentHub 自身的 `HubConfig` + `ToolRegistry` 连接 `zmcphub-mcp.exe`，临时配置副本上完成 add → preview → apply → 识别 7 个 server 并注册 11 个 `mcp__z-mcphub__*` 工具 → `registry.call` 成功 → rollback 后哈希逐字节还原，**10/10 PASS**；真实 Z-AgentHub 配置未被修改。
- UI：四张单窗口截图均由自动化点击真实控件后 `PrintWindow` 截取；`ui_audit.py dpi` 未达标 0 个。

详见 [docs/verification.md](docs/verification.md)。

## 8. 兼容性与更新

- 平台：Windows 10/11 x64（已实测 Windows 11 环境）；高 DPI 感知（按 `ui-dpi-fix` 规范写入 manifest）；仅依赖系统自带 `zShell` 子进程机制与 Win32。
- 不支持的平台：Linux/macOS 不在 1.0.0 范围（依赖 Windows 进程与注册表/路径约定）。
- 更新：可登记进 Z-UpdateCenter（工具 id `z-mcphub`），安装脚本见 [installer/README.md](installer/README.md)。

## 9. 许可与致谢

GPL-3.0-or-later © 2026 老张（PassByYou888）。`dep/` 闭包内的第三方来源与许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [LICENSES/](LICENSES/)。