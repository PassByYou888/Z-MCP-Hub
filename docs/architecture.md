# 架构说明（Z-MCP Hub 1.1.0）

## 1. 总览

Z-MCP Hub 是「一个服务层 + 三个宿主入口」的结构：

```
                 zmcphub-ui.exe (Lazarus/LCL 宿主 + Z.DrawEngine 画布)
                        │  直连统一服务层（在后台线程 HealthCheck，经 Synchronize 回主线程）
                        ▼
                 zmcphub-cli.exe (命令行，--json 可编程)
                        │
                        ▼
   ┌──────────── Z.McpHub.Service (服务层) ────────────┐
   │  Store(发现/登记)  Client(stdio MCP)  Config(适配) │
   │  Json(自写 JSON)   Types(模型)        Theme(UI)    │
   └────────────────────────────────────────────────────┘
                        ▲
                 zmcphub-mcp.exe (stdio MCP 自举服务)
                        ▲
             任意 MCP 客户端（Z-AgentHub 等）
```

- **UI → 服务层**：v1.1.0 的运行呈现中心由主窗体 `TZMcpHubDashboardForm` 直连 `TZMcpHubService`：后台线程 `TMonitorRoundThread` 逐服务调用 `HealthCheck(id, 0)`，通过 `Synchronize` 把结果写入 `TZMcpHubBoard` 快照并刷新画布；全局统计写入 `monitor\metrics.csv` 与 `monitor\events.log`。旧三栏「高级工作台」仍保留 `TZHubTask` + zShell 调用 `zmcphub-cli.exe --json` 的方式。
- **CLI → 服务层**：`Z.McpHub.Cli` 解析参数并调用 `Z.McpHub.Service`，输出文本或 JSON。
- **MCP → 服务层**：`Z.McpHub.SelfMCP` 实现 MCP stdio 循环（换行分隔 JSON-RPC 2.0），把 `tools/call` 映射到与 CLI 相同的服务方法。

### 1.1 架构与数据流图

![系统架构：一套服务层，三个入口](images/02-architecture.png)

![数据来源与数据目录](images/05-data-sources-and-storage.png)

安全接入时序（Mermaid，GitHub/Gitee 直接渲染）：

```mermaid
sequenceDiagram
    autonumber
    actor U as 用户
    participant UI as 高级工作台（Z.McpHub.Form）
    participant CLI as zmcphub-cli
    participant CFG as Config 适配器
    participant FS as 备份/配置文件
    U->>UI: 选中服务，点「接入选中服务」
    UI->>CLI: zShell 子进程 config preview --json
    CLI-->>UI: 前后差异 / 条目（只读）
    UI-->>U: 展示预览并请求确认
    U->>UI: 确认写入
    UI->>CLI: zShell 子进程 config apply --confirm --json
    CLI->>CFG: Apply(confirm=true)
    CFG->>FS: 备份 <client>-<stamp>.json
    CFG->>FS: 原子写入 sources.mcp_servers
    CFG-->>CLI: 结果 + backup 路径
    CLI-->>UI: 成功 JSON
    opt 需要撤销
        U->>UI: 点「回滚最近一次接入」
        UI->>CLI: config rollback --json
        CLI->>CFG: Rollback()
        CFG->>FS: 按最近备份逐字节还原
    end
```
## 2. 单元职责

- `src/Z.McpHub.Json.pas`：轻量 JSON 值类型（对象用有序键数组保存；键查找为手写 ASCII 小写比较，避免 GUI 进程中 LCL 的 UTF8 比较回调）。
- `src/Z.McpHub.Types.pas`：常量（`MCPHUB_VERSION='1.1.0'`、`MCPHUB_PROTOCOL='2025-06-18'`）、`TMCPServerEntry`、`TMCPToolDef`、`TMcpHubResult`、Win32 命令行参数转义 `BuildCmdLine`。
- `src/Z.McpHub.Store.pas`：发现与登记。负责套件目录探测（命令行 → 可执行文件相对路径 → `ZTOOLBOX_ROOT` → 本机盘符扫描的 `ZToolBox\data\installed.json`）、读取 `installed.json` 与 Z-AgentHub 配置 `sources.mcp_servers`、加载/保存手工登记 `registry.json`、合并去重、计算 `wired_clients`、维护 `backups\history.json`。
- `src/Z.McpHub.Client.pas`：stdio MCP 客户端。启动服务子进程（`CreateProcess` + 管道），发送 `initialize` → `notifications/initialized` → `tools/list` / `tools/call`，按超时等待响应（读取线程 + 事件），返回结果或超时/错误文本。
- `src/Z.McpHub.Config.pas`：客户端配置适配器（目前 `z-agenthub`）。`Preview` 只读计算 before/after；`Apply` 需 `confirm=true`，先生成 `backups\<client>-<stamp>.json` 备份，再写临时文件并替换，最后追加 `history.json` 记录；`Rollback` 取最近可用备份还原并记录；`History` 列出记录；`ResolvePath` 解析路径（参数 → `Z_AGENTHUB_CONFIG` → 套件内约定位置）。
- `src/Z.McpHub.Service.pas`：统一服务接口：`Status`、`ListServersJSON`、`Reload`、`HealthCheck`、`ListToolsJSON`、`CallTool`、`ConfigPreview`、`ConfigApply`、`ConfigRollback`、`ConfigHistory`、`ExportSnippet`、`AddManual`、`RemoveManual`、`SelfTest`、`GetLog`。持有内存日志供 `mcphub_get_log` / UI 使用。
- `src/Z.McpHub.SelfMCP.pas`：自举 MCP 服务（11 个 `mcphub_*` 工具、3 个 prompts、`resources/list` 空）。
- `src/Z.McpHub.Cli.pas`：命令行解析与文本输出。
- `src/Z.McpHub.Theme.pas`：浅色/深色主题调色板与控件应用。
- `app/Z.McpHub.DashboardForm.pas/.lfm`：v1.1.0 主窗体（运行呈现中心宿主）。`.lfm` 声明 `imgBoard: TImage`、`tmrTick: TTimer`；代码创建 `TZMcpHubBoard`、`TUIButton`、`TMonitorRoundThread`；设置持久化在 `data\ui.ini`。
- `app/Z.McpHub.Board.pas`：`TZMcpHubBoard = class(TUIView)` 自绘运行大屏（KPI、服务矩阵、健康环图、延迟趋势、选中服务详情、事件流），`DoMouseDown` 命中卡片切换选中；持有 `TMHServerSnap` 历史延迟、`TMHMonSample` 样本、`TMHEvent` 事件。
- `app/Z.McpHub.SettingsForm.pas/.lfm`：原生 LCL 设置弹窗（主题、间隔、自动开始、启动全屏、只读路径、高级工作台入口）。
- `app/Z.McpHub.Form.pas/.lfm`：v1.0.1 三栏调试台，v1.1.0 保留为「高级工作台」（从设置弹窗打开）；后台任务线程 `TZHubTask` 调 CLI；界面路径经 `MaskPaths` 脱敏。

## 3. 关键流程

![运行状态机与数据落盘](images/10-runtime-state-machine.png)

### 3.1 发现

`Store.Reload` 依次读取 ZToolBox `installed.json`（按工具应用目录探测 `*-mcp.exe`）、Z-AgentHub 配置 `sources.mcp_servers`、`ZMCPHUB_SCAN_DIRS` 与手工 `registry.json`，按 id/命令行去重合并；每个条目记录 `source`、`wired_clients`、默认超时与风险等级。

### 3.2 健康检查

`Service.HealthCheck` 对每个服务（或指定 `server_id`）调用 `TMcpHubClient` 完成 `initialize` + `tools/list`，记录 `health`（`ok`/`fail`）、`health_ms`、`health_error`、`server_name`、`server_version`、`protocol`、`tool_count`、`last_checked`；结果写回服务列表并返回汇总（`checked / ok_count / fail_count / results[]`）。

### 3.3 工具试调

`ListToolsJSON(server_id)` 新建一次客户端会话取 `tools/list`；`CallTool(server_id, tool, argsJSON, timeout)` 调 `tools/call`，返回原始 JSON 文本与是否成功。

### 3.4 配置接入与回滚

- `Preview(client, path, server_id)`：读配置 → 找 `sources.mcp_servers`（不存在则提示）→ 构造新增/更新后的数组 → 输出 `before_count / after_count / entry`。
- `Apply(... confirm=true)`：备份 → 修改 → 原子替换 → 写历史。
- `Rollback(client, path)`：读 `history.json`，取最近一条可用 `apply` 备份 → 还原 → 记录 `rollback`。

### 3.5 运行呈现中心线程模型

- 主线程：`tmrTick` 每 500 ms 刷新时钟/倒计时、调用 `AdvanceRoundIfDue` 回收已完成线程并在到期时启动下一轮；`RenderBoard` 触发 `Scene.Paint` + `TDrawEngineLCLImage` 渲染。
- 巡检线程：`TMonitorRoundThread.Execute` 逐个调用 `FService.HealthCheck(CurrentId, 0)`；每个服务返回后 `Synchronize(SyncBefore/SyncAfter)` 更新状态条、Board 快照、历史延迟、累计统计与事件；一轮结束 `Synchronize(SyncDone)` 生成汇总样本、追加 `metrics.csv`、写轮总结事件、计算 `NextRoundAt`。
- 停止/退出：`StopMonitor` 置 `FMonitorOn := False` 并 `Terminate` 当前线程；线程在 `SyncDone` 检测到中止则记录「本轮巡检已中止，未写入统计样本」且不写样本；窗体销毁前等待线程结束。
- 回放：`InitUi` 先读 `ui.ini` → `LoadHistory`（最近 24 轮样本恢复趋势/KPI）→ `LoadEvents`（最近 30 条事件）→ `Reload` 发现服务 → 写启动事件。

### 3.6 高级工作台任务模型（保留）

按钮点击 → 禁用界面并显示忙碌提示 → 线程启动 `zmcphub-cli.exe --json ...`（`TZHubTask` 捕获 stdout）→ 完成后 `Queue` 回主线程 `TaskDone`：刷新表格/详情、显示结果 JSON、写操作日志。整个过程不阻塞 LCL 消息循环。

## 4. 数据与文件

- `<data-dir>\registry.json`：手工登记服务。
- `<data-dir>\backups\<client>-<stamp>.json`：配置备份；`history.json` 记录每次 apply/rollback。
- `<data-dir>\generated\`：`export-snippet` 生成的片段文件。
- `<data-dir>\selftest\`：自检临时配置副本。
- `<data-dir>\ui.ini`：运行呈现中心设置（`Dark`、`IntervalSec`、`AutoStart`、`StartFullScreen`）。
- `<data-dir>\monitor\metrics.csv`：每轮巡检一行统计（时间、总数、正常/异常、平均/最大延迟、工具数、轮耗时、成功标记）；启动时回放最近 24 轮。
- `<data-dir>\monitor\events.log`：逐服务与每轮事件，制表符分隔；启动时回放最近 30 条。
- 默认数据目录：`<三端可执行文件所在目录>\data`（即 `demos\lazarus\Binary\data`），三端共享，因此 CLI 体检结果 UI 可直接读到。

## 5. 隐私与安全

- 代码与脚本不含硬编码盘符路径；套件目录按多级回退解析。
- UI 详情、结果预览与日志经 `MaskPaths` 把套件/客户端/数据目录替换为 `<ZToolBox>`、`<Z-AgentHub>`、`<data>`。
- 配置写入必须 `--confirm` / `confirm=true`，且始终先备份；回滚可逐字节还原。
- 自检与端到端测试只操作临时副本配置，不改真实 Z-AgentHub 配置。

## 6. 已知边界

- 配置适配器只实现 `z-agenthub`。
- MCP 传输只实现 stdio；`http` 传输字段预留在模型中，未实现客户端会话。
- `zmcphub-mcp` 仅依赖服务层，不依赖 LCL，可被无桌面环境的客户端拉起。