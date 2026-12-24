<p align="center">
  <a href="../../README.md">English</a> &nbsp; · &nbsp; <strong>简体中文</strong> &nbsp; · &nbsp; <a href="../it/README.md">Italiano</a>
</p>

<picture>
  <source media="(max-width: 600px)" srcset="../images/portrait.jpg">
  <img src="../images/cover.jpg" width="100%" alt="Tatata 刺绣植物图鉴。铠甲·彩叶芋的三片叶子交叠在一起，红色叶脉从奶白绣面上向四周舒展。">
</picture>

<p align="center">
  <a href="https://github.com/zzhou98/Tatata/releases/latest"><strong>下载应用</strong></a> &nbsp; · &nbsp; <a href="COLLECTION.md">作品目录</a> &nbsp; · &nbsp; <a href="CHANGELOG.md">迭代记录</a> &nbsp; · &nbsp; <a href="../DEVELOPMENT.md">开发指南</a>
</p>

# Tatata · 刺绣植物图鉴

Tatata 把 **17 款刺绣植物**收进一本离线图鉴，在 iPhone、iPad 和 Mac 上都能翻阅。从一盆小小的花烛开始，拆开看每片叶，沿着叶脉追到最后一针。看过真实植物的样子，还能把喜欢的叶片重新搭成一盆。

<!-- edition:start -->
**1.7.130** · 构建 173 &nbsp; 实拍单叶搭配 &nbsp; [全部记录 →](CHANGELOG.md)
<!-- edition:end -->

## 从一盆植物到一根绣线

![英文界面，从左到右分别为克莱恩·花烛、抹茶巧克力·秋海棠的刺绣观察页和铠甲·彩叶芋的搭配编辑器。](../images/screens.jpg)

**01 &nbsp; 看作品**<br>
先看「克莱恩·花烛」的两颗墨绿色爱心。切换盆栽与叶片，看看它们怎样交叠。打开「全部植物」，可以按系列或叶数筛选，收藏喜欢的作品，或挑两三款并排对比。

**02 &nbsp; 看针脚**<br>
打开「抹茶巧克力·秋海棠」的「探索刺绣」，轻点金色标记，看看青绿与可可棕交界处长短不一的针脚。从「纹样」切换到「叶缘」，沿着包边观察绣线怎样转弯。拖动「植物对照」里的分隔线，就能比较绣叶与植物。图鉴收录 **94 张植物实拍**，使用拟真叶片时另有标注。

**03 &nbsp; 自由搭配**<br>
进入「搭配你的植物」，选白石盆或黑石盆，从 **43 张单叶实拍**中挑两片或三片。拖动换位，固定喜欢的一片，再试试「同色搭配」和「撞色搭配」。可以给搭配起名、保存在本机，也可以选两三组搭配导出对比海报。

[翻阅 17 款作品及全部单叶 →](COLLECTION.md)

## 送出一张花语卡片

![窗台上的刺绣盆栽和「宁静」花语卡的正反面。正面是一片心形叶，背面写着送给朋友乔迁的赠言。](../images/paper.jpg)

> 外面再忙，也愿你有一小片安静，刚好放得下自己。
>
> *宁静 · 克莱恩·花烛 · ANA09*

每款作品都有一句花语。在「制作花语卡片」里选择纸卡、织物或平面样式，翻到背面，写下收件人和想说的话。预览后就能把卡片作为图片分享。

### 在工作室或展会上播放

在「展示设置」里选择一个系列、自己的收藏或自定义顺序，调整每款作品的停留时间。可以用保存的搭配做开场封面，也可以每轮切换一种语言。首次打开默认使用英语，点顶部的 ZH、EN、IT 即可切换简体中文、英语和意大利语。

照片、植物资料和刺绣细节都随应用保存。浏览、创作和展览可以离线进行，访问工作室网站和外部资料需要联网。

## 下载与安装

在[最新版本](https://github.com/zzhou98/Tatata/releases/latest)中按需要**选一个包**即可。每个包约 1.4 GB，包含作品照片和放大时用到的高清分块。

| 设备或用途 | 下载 | 使用方式 |
| --- | --- | --- |
| iPhone 或 iPad · iOS / iPadOS 17 及以上 | [未签名 IPA](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Unsigned.ipa) | 安装前需自行签名。有 Mac 的话也可用 Xcode 直接构建。 |
| Mac · macOS 14 及以上 | [Mac 预览版](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Mac-preview.zip) | 解压得到 Tatata.app。此 Mac Catalyst 预览版仅有临时签名，未经 Apple 公证，系统可能阻止打开。 |
| 只用 iPad | [Playground 工程](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Playground.zip) | 在「文件」里解压，用 Swift Playground 打开完整的 `Tatata.swiftpm` 并运行。 |
| 在 Mac 开发 | [Xcode 工程](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Xcode.zip) | 保持两个工程相邻，打开 `Tatata.xcodeproj`，选择 Tatata 方案和目标设备。 |

<details>
<summary><strong>校验下载文件</strong></summary>

下载同一版本的 [SHA256SUMS.txt](https://github.com/zzhou98/Tatata/releases/latest/download/SHA256SUMS.txt)，在终端进入两个文件所在的目录。以 IPA 为例，校验其他包时换成对应的文件名。

```sh
grep '  Tatata-Unsigned\.ipa$' SHA256SUMS.txt | shasum -a 256 -c -
```

显示 `Tatata-Unsigned.ipa: OK` 即通过。若失败，请先确认版本一致并重新下载。

</details>

## 工程与反馈

SwiftUI 负责图鉴和编辑器的布局，UIKit 与 Core Animation 处理卡片滑动和照片转场。图鉴先显示轻量预览，放大后才从本机读取视野内的高清分块。盆栽和组合图的最高分辨率可达 **9,000 × 12,000 像素**。

- [开发指南（英文）](../DEVELOPMENT.md) · 工程结构、运行和检查步骤
- [完整迭代记录](CHANGELOG.md) · 从初版起有据可查的每一次更新
- [反馈问题](https://github.com/zzhou98/Tatata/issues/new) · 请附上构建号、设备、系统版本、界面语言和复现步骤
