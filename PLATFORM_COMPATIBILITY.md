# 平台兼容性（PLATFORM_COMPATIBILITY）

## 1. 支持矩阵

| 项目 | 状态 | 说明 |
| --- | --- | --- |
| Windows 10 x64 | 支持（未单独实测） | 仅用 Win32 进程/管道/PrintWindow 等稳定 API |
| Windows 11 x64 | 支持（已实测） | 开发与验证环境；高 DPI 感知符合 Z 系 DPI 审计 |
| Windows ARM64 | 未验证 | 需 FPC ARM64 Windows 交叉/本机编译，未在 1.0.1 范围 |
| Linux x86_64 | 不支持（1.0.1） | 配置适配器与进程管理按 Windows 约定实现 |
| macOS | 不支持（1.0.1） | 同上 |

## 2. 编译环境

- Free Pascal 3.2.2+（x86_64-win64）
- Lazarus 3.x（LCL、LazUtils、`windres`）
- PascalMake（`pmmake.exe`）用于按 `pmmake.pms` 生成 `.lpi` 并编译
- 无 Delphi/VCL/FMX/Embarcadero 依赖；不依赖任何第三方 DLL

## 3. 运行依赖

- 系统自带 `cmd`/Win32 子进程能力（zShell 通过 `Z.ShellRunner` 调 `zmcphub-cli.exe`）。
- 无 .NET / Python 运行时依赖（`tests/` 与 `scripts/` 的开发辅助脚本除外）。
- 数据目录默认在可执行文件旁 `data\`，便携可写；若目录只读，可用 `--data-dir=<dir>` 指定。

## 4. DPI 与多屏

- `.lpi` 已启用 manifest（`UseSPIManifest`、`XPManifest`），`ui_audit.py dpi` 审计通过。
- UI 使用 LCL 自动缩放与 `Anchors` 布局；125%/150% 及多屏混合 DPI 建议在目标机器上做一次目检（1.0.1 实测为 100% 缩放单屏）。

## 5. 与被集成方的版本兼容

- MCP 协议：`2025-06-18`（stdio，换行分隔 JSON-RPC 2.0）；与 Z 系工具当前内置 MCP 服务版本对齐。
- ZToolBox：读取 `<suite>\data\installed.json` 的已安装工具列表与 `apps\<tool>\...` 布局。
- Z-AgentHub：读写配置的 `sources.mcp_servers` 数组；`ToolRegistry` 命名规则 `mcp__<server_id>__<tool>`。
- Z-UpdateCenter：索引 id `z-mcphub`，发布资产 `Z-MCP-Hub-1.0.1-win64.zip`。

## 6. 已知边界

- 仅实现 stdio 传输会话；`http` 字段保留在数据模型中未实现。
- `zsd` 类首次加载较慢的服务需要把超时调到 ≥30 秒。
- 配置适配器目前只有 `z-agenthub`。