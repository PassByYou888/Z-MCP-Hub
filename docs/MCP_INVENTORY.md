# MCP 服务清单与发现来源（参考环境实测，2026-12-28）

本文档记录 Z-MCP Hub 1.0.1 的发现逻辑与在作者开发机（Windows 11 x64，ZToolBox + Z-AgentHub 已安装）上实测发现的 11 个 MCP 服务。不同机器上安装的 Z 系工具不同，`discover` 的输出会随之变化。

## 1. 发现来源与合并规则

1. **ZToolBox 已安装工具**：读取 `<suite>\data\installed.json`，对每个已安装工具探测其应用目录下的 MCP 可执行文件（约定名 `<app>-mcp.exe` 或 `bin\<app>-mcp.exe`），提取 `id`、名称、命令、工作目录、默认超时，来源标记为 `ztoolbox`。
2. **Z-AgentHub 配置**：读取 Z-AgentHub 配置中的 `sources.mcp_servers` 数组，逐项登记，来源标记为 `agenthub`。
3. **手工登记**：`zmcphub-cli add --spec-file=<path>` 写入 `<data>\registry.json`，来源标记为 `manual`；`remove --server=<id>` 移除。
4. **额外扫描目录**：环境变量 `ZMCPHUB_SCAN_DIRS` 指定的目录列表会作为补充来源参与扫描。
5. **去重与合并**：同一 `id` 或同一 stdio 命令只保留一条；ZToolBox 与 Z-AgentHub 重复时合并，Z-AgentHub 已接入的服务在 `wired_clients` 中记为 `z-agenthub`（通过可执行文件名 basename 匹配配置项判断）。

## 2. 实测发现的 11 个服务

**来自 ZToolBox `installed.json`（6 个）**

- `zsd-studio`：zSD Studio，`<suite>\apps\zsd-studio\zsd_mcp.exe`，stdio，超时 25s，默认风险 `write`。
- `z-imlang`：Z.ImLang Workbench，`<suite>\apps\z-imlang\imlang-mcp.exe --stdio`，已接入 Z-AgentHub（合并后 `wired_clients` 含 `z-agenthub`）。
- `z-fontstudio`：Z-FontStudio，`<suite>\apps\z-fontstudio\zfontstudio-mcp.exe`。
- `z-fontbuilder`：Z-FontBuilder，`<suite>\apps\z-fontbuilder\zfontbuilder-mcp.exe`。
- `z-iconstudio`：Z-IconStudio，`<suite>\apps\z-iconstudio\bin\ziconstudio-mcp.exe`。
- `z-updatecenter`：Z-UpdateCenter，`<suite>\apps\z-updatecenter\zupdate-mcp.exe`。

**来自 Z-AgentHub `sources.mcp_servers`（5 个独立条目）**

- `zsearch`、`zwiki`、`zsd`、`ztts`、`zasr`。

> 另有 `zfiletunnel` 需要口令交互，未纳入自动体检；如需登记可用 `add --spec-file` 手工加入。

## 3. 健康检查实测（`health --timeout=30`，2026-12-28）

结果：**11 ok / 0 failed**。

- `zsd-studio`：5703 ms，6 个工具
- `z-imlang`：468 ms，14 个工具
- `z-fontstudio`：563 ms，11 个工具
- `z-fontbuilder`：578 ms，4 个工具
- `z-iconstudio`：375 ms，19 个工具
- `z-updatecenter`：359 ms，8 个工具
- `zsearch`：657 ms，3 个工具
- `zwiki`：1281 ms，30 个工具
- `zsd`：19656 ms，6 个工具（首次加载模型目录较慢，超时需 ≥30s）
- `ztts`：2078 ms，4 个工具
- `zasr`：2969 ms，8 个工具

合计 113 个可调用工具。

## 4. 试调样例

```powershell
zmcphub-cli.exe tools z-iconstudio
zmcphub-cli.exe call z-iconstudio iconstudio_selfcheck --args={}
# -> {"ok":true, ...}
```

`tools z-iconstudio` 返回 19 个工具：`iconstudio_capabilities`、`iconstudio_integration_status`、`iconstudio_paintfe_edit`、`iconstudio_shotcut_edit`、`iconstudio_play_video`、`iconstudio_list_assets`、`iconstudio_search_assets`、`iconstudio_scan_library`、`iconstudio_inspect_asset`、`iconstudio_export_catalog`、`iconstudio_selfcheck`、`iconstudio_image_info`、`iconstudio_convert_image`、`iconstudio_resize_image`、`iconstudio_crop_image`、`iconstudio_compile_ico`、`iconstudio_extract_ico`、`iconstudio_batch_convert`、`iconstudio_generate_icon_set`。

## 5. Z-AgentHub 接入现状（参考机器）

- `sources.mcp_servers` 原有 6 项：`zsearch`、`zwiki`、`imlang`、`zsd`、`ztts`、`zasr`。
- Z-MCP Hub 在 1.0.1 交付时**只在临时副本配置上验证了端到端写入与回滚**，未改动真实 Z-AgentHub 配置；需要接入时在 UI 点「接入选中服务到 Z-AgentHub（备份 → 写入）」或执行 `config preview` + `config apply --confirm`，可随时 `config rollback`。