<p align="center">
  <a href="../../README.md">English</a> &nbsp; · &nbsp; <strong>简体中文</strong> &nbsp; · &nbsp; <a href="../it/README.md">Italiano</a>
</p>

<picture>
  <source media="(max-width: 600px)" srcset="../images/portrait.jpg">
  <img src="../images/cover.jpg" width="100%" alt="Tatata 刺绣植物图鉴。铠甲·彩叶芋的三片叶子交叠在一起，红色叶脉从奶白绣面上向四周舒展。">
</picture>

<p align="center">
  <a href="https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Mac-preview.zip"><strong>下载 Mac 版</strong></a> &nbsp; · &nbsp; <a href="https://github.com/zzhou98/Tatata/tree/main/native">仓库源码</a> &nbsp; · &nbsp; <a href="COLLECTION.md">作品目录</a> &nbsp; · &nbsp; <a href="CHANGELOG.md">迭代记录</a>
</p>

# Tatata · 刺绣植物图鉴

Tatata 把 **17 款刺绣植物**收进一本离线图鉴，在 iPhone、iPad 和 Mac 上都能翻阅。从一盆小小的花烛开始，拆开看每片叶，沿着叶脉追到最后一针。看过真实植物的样子，还能把喜欢的叶片重新搭成一盆。

<!-- edition:start -->
**1.7.196** · 构建 239 &nbsp; Mac 更新与设备管理 &nbsp; [全部记录 →](CHANGELOG.md)
<!-- edition:end -->

## 从一盆植物到一根绣线

![英文界面，从左到右分别为克莱恩·花烛、抹茶巧克力·秋海棠的刺绣观察页和铠甲·彩叶芋的搭配编辑器。](../images/screens.jpg)

**01 &nbsp; 看作品**<br>
先看「克莱恩·花烛」的两颗墨绿色爱心。切换盆栽与叶片，看看它们怎样交叠。打开「全部植物」，可以按系列或叶数筛选，收藏喜欢的作品，或挑两三款并排对比。

**02 &nbsp; 看针脚**<br>
打开「抹茶巧克力·秋海棠」的「探索刺绣」，轻点金色标记，看看青绿与可可棕交界处长短不一的针脚。从「纹样」切换到「叶缘」，沿着包边观察绣线怎样转弯。在「植物对照」里拖动分隔线，左侧是刺绣，右侧是绣叶生长成鲜叶的拟真演绎。**17 款作品**都能同步放大和平移。点下方缩略图还可切换到 **94 张植物实拍**。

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

**[下载 Tatata Mac 版](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Mac-preview.zip)** · [仓库源码](https://github.com/zzhou98/Tatata/tree/main/native) · [版本说明与 SHA-256](https://github.com/zzhou98/Tatata/releases/latest)

**首次安装或从旧版本升级**<br>
在 macOS 14 或更高版本上，解压后将 Tatata.app 放入「应用程序」。Mac 包已包含离线作品和设备安装工具。此版本采用本地签名，未经 Apple 公证，macOS 可能阻止打开。

**在 Tatata 中更新**<br>
从 1.7.196 起，打开「展示设置 → 关于 Tatata → 更新与设备」，点「检查更新」。如需离线更新，请把同一版本的原始 Mac ZIP 和[签名清单](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Update.json)放入同一文件夹，在 Tatata 中选择该文件夹。

**iPhone 和 iPad**<br>
在 Mac 上完成 Xcode 首次设置并配对本人的测试设备后，可直接在 Tatata 中签名、安装并查看各自的描述文件到期时间。Xcode 重新签名时可能沿用原日期。详见 [Apple 账号说明](https://developer.apple.com/help/account/basics/about-your-developer-account)和[源码构建指南](../DEVELOPMENT.md)。

## 工程与反馈

SwiftUI 负责图鉴和编辑器的布局，UIKit 与 Core Animation 处理卡片滑动和照片转场。图鉴先显示轻量预览，放大后才从本机读取视野内的高清分块。盆栽和组合图的最高分辨率可达 **9,000 × 12,000 像素**。

- [开发指南（英文）](../DEVELOPMENT.md) · 工程结构、运行和检查步骤
- [完整迭代记录](CHANGELOG.md) · 从初版起有据可查的每一次更新
- [反馈问题](https://github.com/zzhou98/Tatata/issues/new) · 请附上构建号、设备、系统版本、界面语言和复现步骤
