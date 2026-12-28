# 验证记录（Z-MCP Hub 1.0.0，2026-12-28）

环境：Windows 11 x64，Free Pascal / Lazarus（Release 模式），ZToolBox 已安装 17 个工具，Z-AgentHub 已配置 6 个 MCP 服务。以下为发布前在作者机器上的实测证据（路径以占位符表示）。

## 1. 构建

```
pmmake pmmake.pms --build
projects=3 dproj=0 lpi=3 failed=0 warnings=0
builds=3 buildfailed=0
```

产物（`demos\lazarus\Binary\`）：`zmcphub-cli.exe`、`zmcphub-mcp.exe`、`zmcphub-ui.exe`。

DPI 审计：`apply_lcl_dpi_fix.py --fix` 对 1 个工程补齐 manifest 绑定，之后 `ui_audit.py dpi` 输出“工程 1 个，未达标 0 个”。

## 2. CLI 证据

- `zmcphub-cli status` → 版本 1.0.0，协议 2025-06-18。
- `zmcphub-cli discover`（带 `--agenthub-config`）→ 发现 11 个服务（ZToolBox 6 + Z-AgentHub 5，`z-imlang` 合并）。
- `zmcphub-cli health --timeout=30` → **11 ok / 0 failed**：
  - zsd-studio 5703 ms / 6 工具；z-imlang 468 ms / 14；z-fontstudio 563 ms / 11；z-fontbuilder 578 ms / 4；z-iconstudio 375 ms / 19；z-updatecenter 359 ms / 8；zsearch 657 ms / 3；zwiki 1281 ms / 30；zsd 19656 ms / 6；ztts 2078 ms / 4；zasr 2969 ms / 8。
- `zmcphub-cli selftest` → ok：discover 11、health 4、tools/list zsd-studio 6、tools/call zsd_status 185 bytes、config-adapter apply+rollback。
- `zmcphub-cli tools z-iconstudio` → 19 个工具。
- `zmcphub-cli call z-iconstudio iconstudio_selfcheck` → `{"ok":true,...}`。

## 3. Z-AgentHub 真实端到端（`tests/agenthub_e2e.py`）

脚本使用 Z-AgentHub 自身代码（`HubConfig.load`、`ToolRegistry`、`hub_mcp.add_stdio_mcp_tools`）连接 `zmcphub-mcp.exe`，在**临时副本配置**（不改真实 `z_agenthub.json`）上执行：

1. `zmcphub-cli add --spec-file=<tmp spec>` 登记 z-mcphub；
2. `config preview` → before=6 / after=7；
3. `config apply --confirm` → 生成备份；
4. Z-AgentHub 识别 7 个 server，并注册 11 个 `mcp__z-mcphub__*` 工具；
5. `registry.call mcp__z-mcphub__mcphub_status` → version 1.0.0；
6. `registry.call mcp__z-mcphub__mcphub_list_servers` → 成功；
7. `config rollback` → 配置文件哈希逐字节还原；
8. 真实配置哈希前后不变。

结果：**10/10 PASS**。

## 4. UI 证据

- `scripts/ui_smoke.ps1`：启动 `zmcphub-ui.exe` → 截主界面 → 点击「健康检查全部服务」→ 轮询按钮可用状态等待完成（约 35.8 s）→ 截健康检查 → 点击「读取工具列表」→ 截工具列表 → 点击「主题」→ 截深色界面。
- 四张截图均为 1296×839 单窗口 `PrintWindow` 输出；目检确认：无盘符绝对路径（显示为 `<ZToolBox>\apps\...`）、无桌面/任务栏/豆包界面；详情元信息 3 行完整可见；健康检查 11 正常；工具 6 个；深色主题可读。

## 5. 门禁检查

- `check_submit_privacy.ps1`：文档与源码无机器盘符绝对路径。
- `check_md_layout.ps1`：Markdown 无超大表格。
- `audit_repo.py`：LCL 工程 1 个、pms 合规、纯代码工程 0 个。
- `ui_audit.py dpi`：未达标 0 个。

（门禁脚本在发布前逐项运行，结果回写知识库 WorkLog。）

## 6. 已知限制

- 真实 Z-AgentHub 配置未在验证中修改（仅临时副本）。
- `zsd` 服务首次加载约 20 秒，默认超时需设置 ≥30 秒。
- `zfiletunnel` 因需要口令未纳入自动体检。