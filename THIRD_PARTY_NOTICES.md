# THIRD_PARTY_NOTICES — 第三方来源、版权与许可说明

本文档记录 `Z-MCP-Hub` 仓库中不属于作者（老张 / PassByYou888）完全原创的代码与二进制，以及它们各自的版权和许可。**本文档与 `LICENSES/` 一起构成仓库的第三方许可合规材料；不是法律意见。**

## 0. 总体结论

- 本仓库以 **GPL-3.0-or-later** 分发；根目录 [`LICENSE`](LICENSE) 为带项目归属头的完整 GPLv3 全文。
- 第三方组件（AGG 2.4 / MIT / Apache-2.0 / IJG / BSD-3-Clause / LGPL-3.0-or-later）均与 GPL-3.0-or-later 兼容，许可全文在 [`LICENSES/`](LICENSES/)。
- `dep/` 是 Z 系母体单元的编译闭包（约 300 个文件），**不是全部作者原创**：其中既有 Z 系底座（`Z.Core`、`Z.PascalStrings`、`Z.UnicodeMixedLib`、`Z.Json`、`Z.Status` 等），也有随闭包带入的第三方派生（AGG / pascal_jls / IJG / libwebp / JsonDataObjects / Blowfish 片段等）。
- Z-MCP Hub 自身的业务代码为 `src/Z.McpHub.*.pas`（Json / Types / Store / Client / Config / Service / SelfMCP / Cli / Theme）、`app/Z.McpHub.Form.pas`、`cli/zmcphub-cli.lpr`、`mcp/zmcphub-mcp.lpr`、`scripts/`、`docs/`、`tests/`，全部由作者编写，GPL-3.0-or-later。

## 1. 逐项归属与许可

### 1.1 Z-MCP Hub 本体

- **文件**: `src/Z.McpHub.*.pas`、`app/Z.McpHub.Form.pas/.lfm`、`app/zmcphub-ui.lpr`、`cli/zmcphub-cli.lpr`、`mcp/zmcphub-mcp.lpr`、`scripts/`、`docs/`、`tests/agenthub_e2e.py`、根文档。
- **版权**: Copyright (C) 2026 老张 (PassByYou888)。
- **许可**: GPL-3.0-or-later。
- **说明**: Z-MCP Hub 是纯 Free Pascal（FPC）+ Lazarus/LCL 的 Windows 工具，不依赖 Delphi/VCL/FMX/Embarcadero 组件；三端（UI / CLI / 自举 MCP 服务）共用同一服务层。

### 1.2 Z 系底座闭包（`dep/Z.*`）

- **作者原创单元**: `Z.Core`（含 `Z.Core.*.inc`）、`Z.PascalStrings`、`Z.UPascalStrings`、`Z.UnicodeMixedLib`、`Z.FastGBK`、`Z.Status`、`Z.Json`、`Z.ZDB2`、`Z.MemoryStream`、`Z.Geometry2D`、`Z.Cadencer`、`Z.Compress`、`Z.LZ4_Pas`、`Z.Snappy_Pas`、`Z.Parsing`、`Z.TextDataEngine`、`Z.ListEngine`、`Z.ShellRunner`（zShell 子进程执行器）等 —— 老张（PassByYou888）编写，GPL-3.0-or-later。
- **JsonDataObjects**: `dep/Z.Delphi.JsonDataObjects.pas`。Copyright (c) 2015-2016 Andreas Hausladen，MIT，见 [`LICENSES/MIT.txt`](LICENSES/MIT.txt)。本仓库的 `Z.McpHub.Json` 是作者自写的轻量 JSON 值类型，不依赖该单元。
- **mbed TLS Blowfish**: `dep/Z.Cipher.imp_TBlowfish.inc` F 函数移植自 mbed TLS（ARM Limited），Apache-2.0，见 [`LICENSES/Apache-2.0.txt`](LICENSES/Apache-2.0.txt)。
- **FastMD5 / MD5_Transform**: `dep/Z.MD5.pas`、`dep/Z.MD5_32.obj`、`dep/Z.MD5_64.obj`。32 位算法 Peter Sawatzki；64 位与 Rtlabs 版本 Copyright (C) 2018-2020 Ritlabs, SRL；Copyright (C) 2020-2025 Maxim Masiutin，LGPL-3.0-or-later（与 MPL-2.0 双许可）。
- **Z.Cipher / Z.AES / Z.Int128**: 随闭包带入（`Z.Core` 的压缩/哈希引用），除 Blowfish 片段外为作者整理，GPL-3.0-or-later。

### 1.3 光栅、渲染与 UI 控件的编译闭包（`dep/Z.Agg.*`、`dep/Z.MemoryRaster.*`、`dep/Z.JLS.*`、`dep/Z.DrawEngine.pas`、`dep/Z.DrawEngine.LCL.Image.pas`、`dep/Z.DrawEngine.UI.*.pas`）

- **AGG / AggPasMod**: `dep/Z.Agg.*`，Copyright (C) 2002-2005 Maxim Shemanarev；Pascal port Copyright (c) 2005-2006 Milan Marusinec；AggPasMod fork Copyright (c) 2012-2017 Christian-W. Budde。Anti-Grain Geometry 2.4 Public License，全文 [`LICENSES/AGG-2.4.txt`](LICENSES/AGG-2.4.txt)。
- **pascal_jls**: `dep/Z.JLS.*`，Copyright (c) 2018 zekiguven，MIT，见 [`LICENSES/MIT.txt`](LICENSES/MIT.txt)。CharLS 参考逻辑（BSD-3-Clause，Copyright (c) 2007, Jan de Vaan and Victor Derks）的归属说明保留。
- **IJG**: `dep/Z.MemoryRaster.JPEG.*.pas`，Copyright (C) 1991-1998, Thomas G. Lane；IJG License，全文 [`LICENSES/IJG.txt`](LICENSES/IJG.txt)。
- **libwebp 参考实现派生**: `dep/Z.MemoryRaster.WEBP.pas` 与 `Z.MemoryRaster.WEBP.*.inc`，Copyright (c) 2010, Google Inc.，BSD-3-Clause，全文 [`LICENSES/BSD-3-Clause-libwebp.txt`](LICENSES/BSD-3-Clause-libwebp.txt)。不得使用 Google 名称背书。
- **Z.MemoryRaster / Z.DrawEngine / Z.DrawEngine.LCL.Image / Z.DrawEngine.UI.***: 作者编写的纯 Pascal 光栅、渲染与 UI 控件代码（`Z.DrawEngine.LCL.Image.pas` 与 12 个 `Z.DrawEngine.UI.*.pas` 于 v1.1.0 从同作者的 Z-Chart 仓库同步到 `dep/`，供运行呈现中心画布与 `TUIButton` 使用），GPL-3.0-or-later。
- **说明**: Z-MCP Hub 的 LCL 宿主窗体与 Z.DrawEngine 画布均以源码形式包含在仓库中并随 GPL-3.0-or-later 分发；其余光栅/压缩/哈希单元是 Z 底座闭包里随 `Z.UnicodeMixedLib` / `Z.Core` 传递依赖带入的编译闭包，由 pmmake.pms 的 `unitpath = 'src', 'dep'` 解析。

### 1.4 开发与测试工具（不随仓库分发）

- **Free Pascal / Lazarus (LCL)**：LGPL-3.0-or-later（含静态链接例外），本仓库只依赖用户本机安装的编译器与组件库，不复制其源码。
- **Python 3（仅 `tests/agenthub_e2e.py` 与门禁脚本使用）**：PSF License，不随发行 ZIP 运行所需。
- **PascalMake (pmmake)**：作者自研构建脚本驱动。

## 2. 合规要点

- 保留 `dep/` 源文件中原有版权头，不删除、不改写。
- `LICENSES/` 仅放第三方许可原文；根 `LICENSE`（GPL-3.0-or-later）不覆盖第三方许可。
- 对外分发二进制时，同时提供本仓库源码链接与 `LICENSES/`、本文件。