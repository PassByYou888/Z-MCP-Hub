# LICENSES — 第三方许可全文

本文件夹存放 `Z-MCP-Hub` 仓库随闭包带入的第三方组件的许可全文，与根目录 `THIRD_PARTY_NOTICES.md` 的逐项登记一一对应。

- `AGG-2.4.txt`：Anti-Grain Geometry 2.4 Public License。对应 `dep/Z.Agg.*`（AGG / AggPasMod 的 Pascal 移植）。
- `IJG.txt`：Independent JPEG Group License。对应 `dep/Z.MemoryRaster.JPEG.*.pas`。
- `BSD-3-Clause-libwebp.txt`：BSD 3-Clause（Google，libwebp 参考实现派生）。对应 `dep/Z.MemoryRaster.WEBP.pas` 与 `dep/Z.MemoryRaster.WEBP.*.inc`。
- `Apache-2.0.txt`：Apache License 2.0。对应 `dep/Z.Cipher.imp_TBlowfish.inc` 中的 mbed TLS Blowfish F 函数移植。CharLS 参考（BSD-3-Clause）的归属说明见 `THIRD_PARTY_NOTICES.md`。
- `MIT.txt`：MIT License。对应 `dep/Z.JLS.*`（pascal_jls，Copyright (c) 2018 zekiguven）与 `dep/Z.Delphi.JsonDataObjects.pas`（Copyright (c) 2015-2016 Andreas Hausladen）。

说明：

- 第三方许可不得被根 `LICENSE`（GPL-3.0-or-later）覆盖或重写；原文版权头保留在对应源文件中。
- `dep/` 中作者原创的 Z 系单元（Z.Core、Z.MemoryRaster、Z.PascalStrings、Z.FastGBK 等）随仓库按 GPL-3.0-or-later 分发，不需要单独的第三方许可文件。
- 本目录只放许可原文，不构成法律意见。