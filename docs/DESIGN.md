# 设计说明（Z-MCP Hub 1.0.0）

## 1. 设计原则

1. **一套服务层，三端同构**：发现、体检、试调、配置、自检逻辑只写在 `src/Z.McpHub.*`，UI/CLI/MCP 都是薄宿主，避免三套行为漂移。
2. **默认安全，写入可回滚**：任何磁盘写入都必须显式确认，先备份再原子替换；回滚按备份逐字节还原。
3. **不硬编码机器路径**：套件目录、Z-AgentHub 配置、数据目录按「参数 → 环境变量 → 相对位置 → 盘符扫描」解析；UI 与日志对路径做脱敏。
4. **UI 不阻塞**：耗时操作走 zShell 子进程 + 后台线程，主线程只做渲染；UI 与 CLI 共享数据目录以复用体检结果。
5. **可脚本化、可被 AI 调用**：CLI 全部支持 `--json`；自举 MCP 服务暴露同一套操作，便于 Z-AgentHub 里的模型自助体检/接入。

## 2. 关键决策与理由

- **UI 调 CLI 而不是进程内直调**：与 Z 系 UI 规范一致（主进程带子进程 zShell）；天然隔离 stdio 子进程读取线程与 LCL 主线程的异常；CLI 崩溃不影响 UI。
- **自写 JSON（`Z.McpHub.Json`）**：只依赖 FPC RTL，键查找用手写 ASCII 比较，规避 GUI 进程里 LCL 接管 `AnsiCompareText` 后 `TStringList.IndexOf` / `SameText` 触发 `WideCompareText` 导致的 `EOSError (OS Code 6)` 句柄无效崩溃。
- **手写字节级 `SameTextBytes` / `ASCIIKeyEqual`**：同上原因，`Z.McpHub.Store.ScanDir` 等热路径不使用 `TStringList.IndexOf`。
- **配置写入采用 `sources.mcp_servers` 数组**：Z-AgentHub 实际配置结构；`Apply` 修改数组元素（已存在则更新、不存在则追加），并对整个配置文件先备份。
- **`--spec-file` 而非只支持 `--spec`**：Windows 命令行传带引号的 JSON 会被外层剥引号导致解析失败，文件传入更可靠；`--spec` 保留兼容。
- **设置 `log` 仅内存**：`mcphub_get_log` 提供当前会话操作日志，不额外落盘，避免隐私路径残留；磁盘只保留 `history.json`（审计必需的备份记录）。
- **发现顺序**：ZToolBox 的 `installed.json` 被视为权威安装清单，Z-AgentHub 配置用于补全 `wired_clients` 与补齐未安装为 ZToolBox 工具的服务。

## 3. MCP 客户端会话（`Z.McpHub.Client`）

- 用 `CreateProcess` 启动 `command + args`（`BuildCmdLine` 按 Windows `CommandLineToArgvW` 规则转义），为 stdin/stdout/stderr 建管道，工作目录取条目 `cwd`。
- 发送换行分隔的 JSON-RPC：`initialize` → 等待响应 → `notifications/initialized` → `tools/list` 或 `tools/call`。
- 等待采用带超时的循环，超时后终止子进程并返回 `timeout` 错误；`initialize` 结果中提取 `serverInfo.name/version` 与 `protocolVersion`。
- 每次调用独立会话（启动 → 请求 → 结束进程），避免长驻子进程泄漏；对 `zsd` 这类首次加载耗时较长的服务，默认超时 25–30 秒。

## 4. 配置适配器（`Z.McpHub.Config`）

- `ResolvePath(client, explicitPath, suiteDir)`：显式路径 → `Z_AGENTHUB_CONFIG` → `<suite>\apps\z-agenthub\z_agenthub.json` → `<suite>\z-agenthub\z_agenthub.json`。
- `Preview`：只读；返回 `before_count/after_count/entry/action`。
- `Apply`：`confirm` 必须为真，否则报错 `apply requires confirm=true`；读取原文本 → 备份 `backups\<client>-<stamp>.json` → 写入修改后的 JSON（保留其他字段）→ 记录 `history.json`。
- `Rollback`：从 `history.json` 逆序找最近可用备份 → 还原 → 追加 rollback 记录。
- `History`：列出 `history.json` 中的记录（含时间、动作、备份文件、服务 id）。

## 5. 错误处理

- 服务层所有操作返回 `TMcpHubResult`（`Ok`、`Text`、`Json`），错误文本可读且不抛出到宿主。
- CLI 失败返回非零退出码并打印错误；MCP 工具失败以 `isError: true` 的 content 返回。
- UI 任务失败显示状态栏红色提示 + 日志，不弹模态框阻塞批量操作（除配置预览失败提示外）。

## 6. 测试策略

- `selftest`（CLI / MCP 自检）：不依赖真实客户端配置，覆盖发现、体检、工具清单、试调、配置适配器 apply+rollback。
- `tests/agenthub_e2e.py`：调用 Z-AgentHub 自身模块（`HubConfig.load`、`ToolRegistry`、`hub_mcp.add_stdio_mcp_tools`）在**临时副本配置**上完成端到端：add → preview → apply（备份）→ Z-AgentHub 识别 7 个 server、注册 11 个 `mcp__z-mcphub__*` 工具 → `registry.call` 两个工具 → rollback → 哈希逐字节还原；真实配置只读不改。
- `scripts/ui_smoke.ps1`：真实窗口、真实点击按钮、按控件可用状态等待完成后 `PrintWindow` 截单窗口四张图。