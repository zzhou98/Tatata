# Tatata · Botanical Library

Tatata 是一款适用于 iPhone、iPad 和 Mac 的离线刺绣植物图鉴，支持中文、English 和 Italiano。浏览 17 款刺绣作品，放大查看 43 张单叶的绣线细节，或自由组合叶片、制作花语卡片并导出海报。

[下载最新版本](https://github.com/zzhou98/Tatata/releases/latest) · [原生工程说明与版本记录](native/README.md)

## 选择下载文件

| 文件 | 用途 |
| --- | --- |
| Tatata-Unsigned.ipa | iPhone 和 iPad 未签名应用，安装前需要自行签名 |
| Tatata-Mac-preview.zip | Mac Catalyst 预览版，使用本地临时签名，未经 Apple 公证 |
| Tatata-Xcode.zip | Xcode 工程及配套素材 |
| Tatata-Playground.zip | Swift Playgrounds 工程 |

每个包约 1.3 GB，按需下载其中一个即可。用终端执行 `shasum -a 256 文件名`，可与发布页的 SHA256SUMS.txt 对照。

## 从源码运行

在 Xcode 中打开 [native/Tatata.xcodeproj](native/Tatata.xcodeproj)，选择 Tatata 和目标模拟器运行。真机调试时选择自己的开发团队并设置可用的 Bundle Identifier。Swift 应用代码与随附资源位于 [native/Tatata.swiftpm](native/Tatata.swiftpm)。

在仓库根目录执行 `python3 native/checks/language-motion.py` 检查三语切换相关代码。发布脚本会覆盖本机应用并清理旧安装包，普通调试无需运行。

Tatata is an offline collection of 17 embroidered botanical designs. Explore individual leaves, arrange your own planter and create greeting cards in Chinese, English or Italian. The iOS package requires signing. The Mac preview is ad hoc signed and has not been notarized.
