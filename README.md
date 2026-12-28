# Z-MCP Hub

**Z 系 MCP 服务运行呈现中心 + 接入调试中心** —— 主界面是一块可以长期挂在显示器上的「运行监视大屏」：集中发现本机 ZToolBox 与 Z-AgentHub 配置里散布的 MCP 服务，周期巡检并实时呈现 KPI、服务矩阵、健康分布、延迟趋势、选中服务详情和事件流；需要试调、接入或回滚时，再从「设置 → 高级工作台」进入原来的三栏调试台。全套能力同样提供命令行（`zmcphub-cli.exe`）与自举 MCP 服务（`zmcphub-mcp.exe`）。

- 形态：**Lazarus/LCL 宿主窗体 + Z.DrawEngine 自绘画布（`zmcphub-ui.exe`）+ 命令行（`zmcphub-cli.exe`）+ 自举 MCP stdio 服务（`zmcphub-mcp.exe`）**，三者共用同一服务层 `src/Z.McpHub.Service.pas`。
- 版本：`1.1.0` ｜ MCP 协议：`2025-06-18` ｜ 平台：Windows x64（FPC + Lazarus/LCL，纯 Pascal，无 Delphi 依赖）
- 许可：GPL-3.0-or-later（第三方见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [LICENSES/](LICENSES/)）
- 主页：<https://zpascal.net/project.html?id=z-mcphub> ｜ 仓库：GitHub `PassByYou888/Z-MCP-Hub` ｜ Gitee `passbyyou888/Z-MCP-Hub`

> **第一次接触它？** 先看 [docs/USER_GUIDE.md](docs/USER_GUIDE.md)——用大白话讲清楚它是干什么的、怎么点、怎么敲命令。

![运行呈现中心 · 大屏监视](docs/screenshots/zmcphub-ui-monitoring.png)

## 1. 它是干什么的（给人类的一句话）

Z 系工具各自带一个 **MCP 服务**（「插件小助手」）。**Z-AgentHub 是老板**，雇佣这些小助手让 AI 干活；**Z-MCP Hub 是总管 + 体检中心 + 接线员 + 运行监视屏**：

- **运行监视屏（v1.1.0 主界面）**：少量操作按钮（开始监测 / 停止监测 / 设置 / 大屏 / 关闭），重点是持续呈现运行状态——KPI、服务矩阵、健康分布、延迟趋势、选中服务详情、事件流；适合专门拿一块显示器长期跑着看；

- **总管**：把散落在 ZToolBox、Z-AgentHub 配置、手工登记里的服务名单汇总去重（发现）；
- **体检中心**：挨个握手点名，看谁在线、耗时多少、暴露几个工具；还能列出工具并在线试调一次；
- **接线员**：要把某服务接进 Z-AgentHub 时，先给交接单（预览），你确认才写、写前自动备份、写错可撤销（回滚）；
- **翻译官**：导出标准 `mcpServers` 片段，给 LM Studio、Claude Desktop、VS Code 等任意标准 MCP 客户端用。

### 为什么主界面是「运行状态呈现中心」而不是操作台

![需求重定位：从接入调试台到运行状态呈现中心](docs/images/09-requirement-shift-to-presentation-center.png)

用户会把它开在专门显示器上长期看运行状态，而不是频繁点按钮。于是 v1.1.0 把主界面重排为「运行状态呈现中心」（5 个常驻按钮），试调、安全接入、回滚、导出仍完整保留在「设置 → 高级工作台」；旧能力不删，只调整主次。

### 它和 Z-AgentHub 的关系（不替代、不重复）

![Z-MCP Hub 和 Z-AgentHub 的关系](docs/images/01-positioning-vs-agenthub.png)

| 你关心的问题 | 用哪个 |
| --- | --- |
| 让 AI 聊天、调工具、跑任务 | Z-AgentHub（宿主） |
| 本机有几个 MCP 服务、谁还活着 | Z-MCP Hub（体检） |
| 某服务暴露哪些工具、现在能用吗 | Z-MCP Hub（清单 + 试调） |
| 安全接入 Z-AgentHub、怕改坏配置 | Z-MCP Hub（预览/备份/回滚） |
| 接到其他 MCP 客户端 | Z-MCP Hub（导出片段） |

Z-AgentHub 自己也能改 MCP 配置、注册工具，但它不负责跨客户端盘点服务健康状况、列工具清单试调、写前备份回滚和导出片段——这些就是 Z-MCP Hub 的立足点。如果只想装一个「看得见、点得动」的 MCP 管理台，装它就够了。

## 2. 它解决什么问题（之前有多麻烦）

Z 系工具已经有 10+ 个内置 MCP 服务（zsd-studio、z-imlang、z-fontstudio、z-fontbuilder、z-iconstudio、z-updatecenter、zsearch、zwiki、zsd、ztts、zasr 等），但它们分散在不同发现来源：有的登记在 ZToolBox 的 `data/installed.json`，有的写在 Z-AgentHub 的 `sources.mcp_servers`，有的需要手工登记。结果是：

- 不知道哪个服务能连、握手是否成功、暴露哪些工具；
- 想把某个服务接入 Z-AgentHub，要手改 JSON，改坏了没有备份、无法一键还原；
- 外部 MCP 客户端无法反向调用这套「发现 + 体检 + 试调 + 接入」能力。

Z-MCP Hub 用一个工作台把这条链路打通：**发现 → 健康检查 → 工具清单 → 试调 → 生成配置预览 → 备份写入 → 回滚**，UI、CLI、MCP 三端同构。

## 3. 三个入口，挑一个顺手的

![三个入口怎么选](docs/images/06-choose-entry.png)

- **桌面运行呈现中心 `zmcphub-ui.exe`**：打开就是大屏监视。浅色 Flux Workbench 适合白天桌面，深色监控大屏适合长时间挂屏；设置里可调巡检间隔、主题、自动开始、启动全屏；「高级工作台」保留原三栏调试台（工具清单、试调、接入、回滚、导出）。
- **命令行 `zmcphub-cli.exe`**：写脚本、批量操作、接自动化；14 条子命令，全部支持 `--json`。
- **自举 MCP `zmcphub-mcp.exe`**：让 AI 在会话里自助体检/接入；11 个 `mcphub_*` 工具 + 3 个提示模板。

## 4. 典型用法

### 4.1 运行监视：把它放在一块显示器上

![运行呈现中心：巡检数据怎么流到大屏](docs/images/07-runtime-presentation-center.png)

![运行呈现中心：主界面信息架构](docs/images/08-presentation-center-architecture.png)

![运行状态机：从待机到长跑监测](docs/images/10-runtime-state-machine.png)

1. 打开 `zmcphub-ui.exe`，自动发现服务，主界面显示 KPI、服务矩阵、健康分布、延迟趋势与事件流；
2. 点 **「开始监测」（F5）**：后台线程按服务逐个执行 `initialize + tools/list`，不阻塞界面；每轮结束写入 `monitor\metrics.csv` 与 `monitor\events.log`；
3. 点服务卡片（或按左右键）切换右侧「选中服务详情」；顶部显示运行状态、轮次、上次耗时、下次巡检倒计时；
4. 点 **「设置」（F8）** 切换浅色 Flux Workbench / 深色监控大屏、巡检间隔（5–3600 秒）、启动自动开始、启动全屏；点 **「大屏」（F11）** 进入全屏长跑监视，Esc 退出；
5. 点 **「停止监测」（F6）** 停止周期巡检；点 **「关闭」** 退出。需要试调/接入/回滚时，进「设置 → 高级工作台…」。

### 4.2 安全接入 Z-AgentHub：预览 → 备份 → 写入 → 可回滚

![安全接入流程](docs/images/04-workflow-safe-wiring.png)

- 工作台（以及「设置 → 高级工作台」）上的三个按钮：**接入选中服务（备份 → 写入）** / **回滚最近一次接入** / **导出 mcpServers 片段**；
- 命令行必须带 `--confirm` 才会写；写前自动备份到数据目录 `backups\`，写后任何时刻可 `config rollback` 逐字节还原；
- 已用真实 Z-AgentHub 端到端验证 10/10 通过（见 §10 验证摘要）。

### 4.3 数据从哪来、写到哪去

![数据来源与数据目录](docs/images/05-data-sources-and-storage.png)

### 4.4 系统架构：一套服务层，三个入口

![系统架构](docs/images/02-architecture.png)

## 5. 功能特性

- **统一发现**：扫描 ZToolBox `installed.json`、Z-AgentHub `z_agenthub.json` 的 `sources.mcp_servers`、手工登记（`add --spec` / `--spec-file`）和 `ZMCPHUB_SCAN_DIRS`，自动去重合并（同名 stdio 服务合并，并标记 `wired_clients`）。
- **健康检查**：对每个服务执行 MCP `initialize` + `tools/list` 握手，记录 `ok/fail`、耗时 ms、工具数、服务端名称/版本/协议；支持全部检查或单服务检查与超时设置。
- **工具清单与试调**：列出某服务的全部工具（名称 + 描述 + inputSchema），填 JSON 参数直接 `tools/call` 并查看结果。
- **Z-AgentHub 配置适配器**：`config preview` 只读生成前后差异与哈希；`config apply --confirm` 先备份原配置再写入 `sources.mcp_servers` 条目；`config rollback` 按备份逐字节还原；`config history` 查看备份历史。
- **配置片段导出**：`export-snippet --server=<id>` 输出可直接粘贴到任意 MCP 客户端配置的 `mcpServers` 片段。
- **自举 MCP 服务**：`zmcphub-mcp.exe` 以 stdio MCP 服务暴露 11 个 `mcphub_*` 工具（状态、列表、发现、体检、工具清单、试调、日志、配置预览/写入/回滚、片段导出），并附带 3 个提示模板（`wire_new_server` / `diagnose_server` / `inventory`）。
- **运行呈现中心（v1.1.0 新主界面）**：LCL 宿主窗体（`.lfm + .pas`）+ Z.DrawEngine 自绘画布（混合路线）。大屏包含：顶部品牌/实时时钟/状态胶囊/运行元信息；6 张 KPI（在线服务、异常服务、平均延迟、工具总数、巡检成功率、运行时长）；服务运行矩阵（状态点、延迟、传输/来源/工具数、延迟 sparkline、点击选中）；健康分布环图；延迟趋势折线图（平均/最大）；选中服务详情；运行事件流。只保留 5 个操作按钮：开始监测 / 停止监测 / 设置 / 大屏 / 关闭。支持 F5/F6/F8/F11/Esc/左右键、深浅双主题、`ui.ini` 配置持久化、`monitor\metrics.csv` 与 `monitor\events.log` 启动回放。
- **高级工作台（保留）**：原 LCL 三栏调试台（服务列表 / 详情 / 工具与试调 / 日志），从「设置 → 高级工作台…」进入；耗时操作走 zShell 子进程调用 CLI，不阻塞界面；界面与日志中的本机绝对路径统一脱敏为 `<ZToolBox>`、`<Z-AgentHub>`、`<data>`。
- **安全写入**：每次写入前自动备份到 `<data>\backups\`，写入为原子替换（临时文件 + 替换），回滚逐字节校验哈希。

## 6. 界面截图

浅色运行大屏（启动待机态：11 个 MCP 服务已发现，等待开始监测）：

![运行大屏 · 启动待机](docs/screenshots/zmcphub-ui-main.png)

开始监测并完成两轮真实巡检（11/11 正常、113 个工具、延迟趋势与事件流已呈现，选中 Z.ImLang Workbench）：

![运行大屏 · 监测中](docs/screenshots/zmcphub-ui-monitoring.png)

深色监控大屏（适合专门显示器长跑监视，选中 Z-FontStudio）：

![运行大屏 · 深色主题](docs/screenshots/zmcphub-ui-dark.png)

设置弹窗（主题、巡检间隔、启动自动开始、启动全屏、只读数据路径、进入高级工作台）：

![设置弹窗](docs/screenshots/zmcphub-ui-settings.png)

## 7. 快速开始

### 7.1 直接运行（发布 ZIP 解压后）

发布包解压后目录为 `Z-MCP-Hub-1.1.0-win64\`，可执行文件在 `demos\lazarus\Binary\`，数据目录默认在其下 `data\`（首次运行自动创建 `backups\`、`generated\`、`selftest\`）。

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

### 7.2 从源码构建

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

### 7.3 作为 MCP 服务接入任意客户端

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

## 8. 命令速览

CLI 完整说明见 [docs/CLI.md](docs/CLI.md)；自举 MCP 工具见 [docs/MCP_API.md](docs/MCP_API.md)；发现来源与 11 个服务清单见 [docs/MCP_INVENTORY.md](docs/MCP_INVENTORY.md)。

| 命令 | 作用 |
| --- | --- |
| `status` | Hub 状态（版本、协议、数据目录、服务数） |
| `list` | 列出已发现/已登记服务 |
| `discover` | 重新扫描 ZToolBox / Z-AgentHub / 手工登记 |
| `health [--server=id] [--timeout=sec]` | 握手体检（initialize + tools/list） |
| `tools <server_id>` | 列出某服务工具 |
| `call <server_id> <tool> --args={}` | 试调工具（可加 `--timeout=sec`） |
| `config preview --server=<id>` | 只读预览 Z-AgentHub 配置变更 |
| `config apply --server=<id> --confirm` | 备份后写入配置 |
| `config rollback` | 回滚最近一次接入（`history` 看历史） |
| `export-snippet --server=<id>` | 导出 mcpServers 片段 |
| `add --spec-file=<path>` | 手工登记服务（`remove` 移除） |
| `selftest` | 内置自检（发现、体检、试调、配置闭环） |

> 上表为速览；每条命令的参数与输出格式见 [docs/CLI.md](docs/CLI.md)。

## 9. 目录结构

- `src/`：核心单元（`Z.McpHub.Json` / `Types` / `Store` / `Client` / `Config` / `Service` / `SelfMCP` / `Cli` / `Theme`）
- `app/`：运行呈现主窗体 `Z.McpHub.DashboardForm.pas/.lfm`＋自绘大屏 `Z.McpHub.Board.pas`＋设置弹窗 `Z.McpHub.SettingsForm.pas/.lfm`＋高级工作台 `Z.McpHub.Form.pas/.lfm`＋`zmcphub-ui.lpr/.lpi/.manifest/.rc/.res`
- `cli/`：命令行入口（`zmcphub-cli.lpr/.lpi`）
- `mcp/`：自举 MCP stdio 服务入口（`zmcphub-mcp.lpr/.lpi`）
- `dep/`：Z 系编译闭包（含 Z.DrawEngine.LCL.Image 与 Z.DrawEngine.UI.* 单元；见 `THIRD_PARTY_NOTICES.md`）
- `docs/`：产品/设计/架构/API/CLI/验证/使用指南文档，`docs/images/`（流程图/架构图），`docs/diagrams/`（Z.ImLang `.ims` 图示源码），`docs/screenshots/`（界面截图）
- `scripts/`：`build.ps1`、`smoke_test.ps1`、`package.ps1`、`capture_window.ps1`、`ui_smoke.ps1`、`make_diagrams.py`（01–07 流程图）、`render_imlang_diagrams.ps1`（08–11 Z.ImLang 图示）
- `installer/`：安装与 Z-UpdateCenter 登记脚本
- `tests/`：`agenthub_e2e.py`（真实 Z-AgentHub 配置副本端到端验证）
- `pmmake.pms`：PascalMake 工程定义（三工程：ZMcpHubCli / ZMcpHubMcp / ZMcpHubUI）

## 10. 验证摘要

- 构建：`projects=3 failed=0 warnings=0`，Release 输出 `zmcphub-cli.exe` / `zmcphub-mcp.exe` / `zmcphub-ui.exe`。
- CLI 体检：`health --timeout=30` 结果 **11 ok / 0 failed**（zsd-studio、z-imlang、z-fontstudio、z-fontbuilder、z-iconstudio、z-updatecenter、zsearch、zwiki、zsd、ztts、zasr）。
- 自检：`selftest` 通过（discover 11、health、tools/list、tools/call、config apply+rollback 闭环）。
- 端到端：`tests/agenthub_e2e.py` 使用 Z-AgentHub 自身的 `HubConfig` + `ToolRegistry` 连接 `zmcphub-mcp.exe`，临时配置副本上完成 add → preview → apply → 识别 7 个 server 并注册 11 个 `mcp__z-mcphub__*` 工具 → `registry.call` 成功 → rollback 后哈希逐字节还原，**10/10 PASS**；真实 Z-AgentHub 配置未被修改。
- UI（v1.1.0）：四张 1456×939（设置弹窗 596×495）单窗口截图由 `scripts/ui_smoke.ps1` 自动化键盘/控件操作后 `PrintWindow` 截取：启动待机 → F5 开始监测并真实完成 2 轮（11/11 正常、113 个工具、metrics.csv 2 行）→ 右键切换服务 → F8 设置切深色并保存（ui.ini `Dark=1`）→ F11 全屏 1456→1920→1446 恢复 → F6 停止 → WM_CLOSE 退出，输出 `UI_SMOKE_OK`。逐张目检无文字重叠/裁切、中文清晰，深浅主题对比度达标（详见 `docs/UI_DESIGN.md`）。

详见 [docs/verification.md](docs/verification.md)。

## 11. 兼容性与更新

- 平台：Windows 10/11 x64（已实测 Windows 11 环境）；高 DPI 感知（按 `ui-dpi-fix` 规范写入 manifest）；仅依赖系统自带 `zShell` 子进程机制与 Win32。
- 不支持的平台：Linux/macOS 不在 1.x 范围（依赖 Windows 进程与路径约定）。
- 更新：可登记进 Z-UpdateCenter（工具 id `z-mcphub`），安装脚本见 [installer/README.md](installer/README.md)。

## 12. 文档地图

- [docs/USER_GUIDE.md](docs/USER_GUIDE.md)：给第一次使用的人——它是干什么的、怎么点、怎么敲命令、常见问题
- [docs/PRODUCT.md](docs/PRODUCT.md)：产品定义、目标用户、与 Z-AgentHub 的分工
- [docs/DESIGN.md](docs/DESIGN.md)：设计原则与关键决策
- [docs/UI_DESIGN.md](docs/UI_DESIGN.md)：v1.1.0 混合路线、色板/字号、状态机、快捷键、点击路径、截图清单、评审记录
- [docs/architecture.md](docs/architecture.md)：进程/模块架构与流程时序
- [docs/MCP_API.md](docs/MCP_API.md)：自举 MCP 的 11 个工具与 3 个提示模板
- [docs/MCP_INVENTORY.md](docs/MCP_INVENTORY.md)：发现来源与 11 个 Z 系服务清单
- [docs/CLI.md](docs/CLI.md)：14 条子命令参数与输出
- [docs/verification.md](docs/verification.md)：构建、体检、端到端与门禁实测记录
- [docs/images/](docs/images/)：11 张面向人类的图——`01–07` 由 `scripts/make_diagrams.py` 生成，`08–11` 由 **Z.ImLang 图片描述语言**脚本生成（源码在 [docs/diagrams/](docs/diagrams/)，渲染脚本 `scripts/render_imlang_diagrams.ps1`）
  - `08-presentation-center-architecture.png`：主界面六区块信息架构与 5 个操作按钮
  - `09-requirement-shift-to-presentation-center.png`：从接入调试台到运行状态呈现中心的需求重定位
  - `10-runtime-state-machine.png`：运行状态机、首轮单点与数据文件落盘
  - `11-center-tool-design-checklist.png`：中心性工具设计 10 问检查单（可复用）

## 13. 许可与致谢

GPL-3.0-or-later © 2026 老张（PassByYou888）。`dep/` 闭包内的第三方来源与许可见 [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) 与 [LICENSES/](LICENSES/)。