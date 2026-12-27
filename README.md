<p align="center">
  <strong>English</strong> &nbsp; · &nbsp; <a href="docs/zh-CN/README.md">简体中文</a> &nbsp; · &nbsp; <a href="docs/it/README.md">Italiano</a>
</p>

<picture>
  <source media="(max-width: 600px)" srcset="docs/images/portrait.jpg">
  <img src="docs/images/cover.jpg" width="100%" alt="Tatata Botanical Library — A garden in thread. Three embroidered Armor Caladium leaves with red veins on ivory.">
</picture>

<p align="center">
  <a href="https://github.com/zzhou98/Tatata/releases/latest"><strong>Download</strong></a> &nbsp; · &nbsp; <a href="docs/COLLECTION.md">Collection</a> &nbsp; · &nbsp; <a href="CHANGELOG.md">Changelog</a>
</p>

# Tatata · Botanical&nbsp;Library

Tatata is an offline guide to **17 embroidered plants** for iPhone, iPad and Mac. Turn a potted miniature into a study of individual leaves. Follow a vein to the last stitch, compare it with a living plant, then use the same leaf in a design of your own.

<!-- edition:start -->
**1.7.148** · Build 191 &nbsp; Writing a card, returning to the collection and exporting posters &nbsp; [All updates →](CHANGELOG.md)
<!-- edition:end -->

## From the pot to the last stitch

![Three views of Tatata in English — Anthurium Clarinervium in the library, a stitch study of Begonia Matcha Chocolat and the Armor Caladium arrangement editor.](docs/images/screens.jpg)

**01 &nbsp; Browse the collection**<br>
Start with the dark green hearts of *Anthurium Clarinervium*. Switch between **Potted** and **Leaves** to see how they overlap. Open **All plants** to filter by collection or leaf count, save favourites, or compare two or three designs side by side.

**02 &nbsp; Look closer**<br>
On *Begonia Matcha Chocolat*, open **Explore the embroidery** and tap a gold dot. Follow the short stitches where lime green meets cocoa brown. Switch from **Pattern** to **Edge** to see how the thread turns at the rim. In **Compare**, slide between the embroidery on the left and its interpretation as living leaves on the right. All **17 designs** zoom and pan in sync with their illustrations. Choose a thumbnail to see one of the **94 botanical photographs**.

**03 &nbsp; Arrange your own**<br>
Open **Create your Tatata**. Pick a white or black pot and two or three leaves from **43 individual photographs**. Drag to swap positions. Pin a favourite, then try **Match** or **Contrast** to change its neighbours. Name the result, save it locally or share a poster of two or three arrangements.

[Browse all 17 designs and their individual leaves →](docs/COLLECTION.md)

## A card for someone

![A miniature on a windowsill beside both sides of the Serenity card. The reverse reads “Livia, For the windowsill in your new home.”](docs/images/paper.jpg)

> However full the day gets, may there be a quiet corner just big enough for you.
>
> *Serenity · Anthurium Clarinervium · ANA09*

Each plant carries a message. Choose **Create a flower card**, pick a paper, textile or flat design, then turn it over to add a name and a note. Preview the card before sharing it as an image.

### For a studio or exhibition

Choose a collection, your favourites or a hand-picked sequence in **Display settings**. Set the time each piece stays on screen, use a saved arrangement as the opening cover, or rotate languages between rounds. The library opens in English and also supports Simplified Chinese and Italian.

The photographs, plant notes and embroidery details travel with the app. You can browse, design and present offline. External studio and reference links need a connection.

## Get Tatata

Download **one** package from the [latest release](https://github.com/zzhou98/Tatata/releases/latest). Each is about 1.4 GB because it includes the artwork and zoomable detail.

| Device or workflow | Package | How to start |
| --- | --- | --- |
| iPhone or iPad · iOS / iPadOS 17+ | [Unsigned IPA](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Unsigned.ipa) | Sign it for your device before installation. If you have Xcode, you can build directly instead. |
| Mac · macOS 14+ | [Mac preview](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Mac-preview.zip) | Unzip to find Tatata.app. This Mac Catalyst preview is ad hoc signed and has not been notarized. macOS may block it. |
| iPad · Swift Playground | [Playground project](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Playground.zip) | Unzip in Files, open the intact `Tatata.swiftpm` package in Swift Playground and tap Run. |
| Mac · Xcode | [Xcode project](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Xcode.zip) | Keep both projects together. Open `Tatata.xcodeproj`, select the Tatata scheme and choose a destination. |

<details>
<summary><strong>Verify a download</strong></summary>

Download [SHA256SUMS.txt](https://github.com/zzhou98/Tatata/releases/latest/download/SHA256SUMS.txt) from the same release. In Terminal, open the folder containing both files and run the following command for the IPA. Substitute the exact ZIP filename for another package.

```sh
grep '  Tatata-Unsigned\.ipa$' SHA256SUMS.txt | shasum -a 256 -c -
```

Look for `Tatata-Unsigned.ipa: OK`. If it fails, check that the versions match and download the file again before opening it.

</details>

## Inside the project

SwiftUI lays out the library and editors. UIKit and Core Animation handle the moving deck and photo transitions. A small preview appears first. When you zoom in, Tatata reads the visible parts of the photograph from local tiles. The largest potted and grouped views reach **9,000 × 12,000 pixels**.

- [Build and test locally](docs/DEVELOPMENT.md) · Xcode setup, source map and release workflow
- [Read the full changelog](CHANGELOG.md) · every documented app iteration from the first edition
- [Report an issue](https://github.com/zzhou98/Tatata/issues/new) · include the app build, device, system version, language and steps to reproduce

<p align="center"><a href="docs/COLLECTION.md"><em>Explore the collection</em></a> &nbsp; · &nbsp; <a href="https://github.com/zzhou98/Tatata/releases/latest"><strong>Download Tatata</strong></a></p>
