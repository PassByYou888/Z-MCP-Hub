# 验证记录（Z-MCP Hub 1.1.0，2026-12-28）

环境：Windows 11 x64，Free Pascal / Lazarus（Release 模式），ZToolBox 已安装 17 个工具，Z-AgentHub 已配置 6 个 MCP 服务。以下为发布前实测证据（路径以占位符表示；测试均使用临时数据目录或临时配置副本）。

## 1. 构建

```
在仓库根目录执行：
pmmake pmmake.pms --build
build ok (lpi, mode Release): ZMcpHubCli
build ok (lpi, mode Release): ZMcpHubMcp
build ok (lpi, mode Release): ZMcpHubUI
```

产物（`demos\lazarus\Binary\`）：`zmcphub-cli.exe`、`zmcphub-mcp.exe`、`zmcphub-ui.exe`（约 14.5 MB UI，Release）。

## 2. CLI 证据

- `zmcphub-cli status --json` → `version: 1.1.0`、`protocol: 2025-06-18`。
- `scripts/smoke_test.ps1`：`status` / `discover`（6 个 ZToolBox 服务）/ `selftest`（discover 6、health 4、tools/list zsd-studio 6、tools/call zsd_status 185 bytes、config-adapter apply+rollback 逐字节还原）→ **SMOKE OK**。
- 参考机器带 Z-AgentHub 配置的体检（v1.0.1 基线与 v1.1.0 两轮 UI 实测一致）：**11 ok / 0 failed**，合计 113 个工具（zsd-studio 6、z-imlang 14、z-fontstudio 11、z-fontbuilder 4、z-iconstudio 19、z-updatecenter 8、zsearch 3、zwiki 30、zsd 6、ztts 4、zasr 8）。

## 3. Z-AgentHub 真实端到端（`tests/agenthub_e2e.py`）

脚本使用 Z-AgentHub 自身代码（`HubConfig.load`、`ToolRegistry`、`hub_mcp.add_stdio_mcp_tools`）连接 `zmcphub-mcp.exe`，在**临时副本配置**（不改真实 `z_agenthub.json`）上执行：
add → preview（before=6 / after=7）→ apply（含备份）→ 识别 7 个 server、注册 11 个 `mcp__z-mcphub__*` 工具 → `registry.call mcphub_status` 返回 `version 1.1.0` → `mcphub_list_servers` 成功 → rollback 哈希逐字节还原 → 原配置哈希不变。

结果：**10/10 PASS**。

## 4. UI 证据（v1.1.0 运行呈现中心）

- 构建产物重新编译后运行 `scripts/ui_smoke.ps1 -Suite <ZToolBox 目录> -AgentHubConfig <Z-AgentHub 配置> -DataDir <临时目录>`：
  1. 启动浅色待机 → 截 `zmcphub-ui-main.png`；
  2. 发 F5 开始监测 → 轮询 `data\monitor\metrics.csv` 到 **2 条数据行**（耗时 80.7 s）→ 发 RIGHT 选中下一服务 → 截 `zmcphub-ui-monitoring.png`（11/11 正常、0 异常、113 工具、平均 3153 ms、最大 19672 ms、成功率 100%、2 轮）；
  3. 发 F8 打开设置弹窗 → 截 `zmcphub-ui-settings.png` → 点「深色监控大屏」→ 点「保存设置」→ 弹窗关闭，`ui.ini` 含 `Dark=1` → 发 RIGHT → 截 `zmcphub-ui-dark.png`；
  4. F11 全屏：窗口宽 1456 → 1920 → Esc 恢复 1446（`fullscreen toggle OK`）；
  5. F6 停止 → `events.log` 存在（28 行）→ WM_CLOSE 退出；脚本输出 `metrics.csv rows=2; events=28 lines; UI_SMOKE_OK`。
- 4 张单窗口 `PrintWindow` 截图（3 张 1456×939 + 设置弹窗 596×495）逐张目检：无文字重叠/裁切，中文清晰，深浅主题对比度达标；修复记录见 `docs/UI_DESIGN.md` §9（U-01～U-11）。
- 真实路径：`ui.ini`、`monitor\metrics.csv`、`monitor\events.log` 均位于 `--data-dir` 指定的临时目录，未污染仓库默认 data 或真实 Z-AgentHub 配置。

## 5. 门禁检查

- `check_submit_privacy.ps1 <仓库目录>`：**0 privacy violations**（约 370 text files）。
- `check_md_layout.ps1 <仓库目录>`：**0 layout violations**（16 Markdown files）。
- `audit_repo.py <仓库目录>`：PMMMAKE ok（target=3）；LCL ui_projects 1 `{designer+code: 1}`；DELPHI 0；纯代码工程 0。
- `ui_audit.py dpi <仓库目录>`：LCL DPI/ClearType 审计工程 1 个，**未达标 0 个**（manifest + XPManifest 已写入 `.lpi`，新 `.lfm` 已补 Font.Quality）。

## 6. 已知限制

- 真实 Z-AgentHub 配置未在验证中修改（仅临时副本；UI 巡检只做只读健康检查）。
- `zsd` 服务首次加载约 20 秒，默认超时需设置 ≥30 秒；整轮 11 个服务约 35–38 秒。
- 设置弹窗固定浅色 Flux Workbench（原生控件深色文字对比度限制）；主界面支持浅/深双主题。
- 125%/150% 与多屏混合 DPI 未在本次实机覆盖，建议目标机目检。
- `zfiletunnel` 因需要口令未纳入自动体检。
- v1.0.1 的三栏调试台保留为「高级工作台」，工具清单/试调/接入/回滚可用；旧截图 `zmcphub-ui-health.png`、`zmcphub-ui-tools.png` 已移除。