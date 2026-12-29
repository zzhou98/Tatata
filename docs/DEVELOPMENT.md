[← Tatata](../README.md) &nbsp; · &nbsp; [Collection](COLLECTION.md) &nbsp; · &nbsp; [Changelog](../CHANGELOG.md)

# Working on Tatata

The Xcode project and the Swift Playground share one Swift source tree and one set of offline resources. Use the [repository](https://github.com/zzhou98/Tatata/tree/main/native) to build locally. For the built-in update and device tools, install the [Mac release](https://github.com/zzhou98/Tatata/releases/latest/download/Tatata-Mac-preview.zip).

## First run

1. On a Mac with Xcode, clone the repository. The photographs make the initial download large, even with a shallow clone.
2. Open `native/Tatata.xcodeproj`. Keep `Tatata.swiftpm` alongside it.
3. Select the **Tatata** scheme and an iPhone or iPad simulator running version 17 or later. For a Mac build, select **My Mac (Mac Catalyst)**. Press **Run**.
4. For a physical device, choose your team under **Signing & Capabilities** and a bundle identifier available to you. Use a separate identifier for development so a test run keeps its own data.

```sh
git clone --depth 1 https://github.com/zzhou98/Tatata.git
cd Tatata
open native/Tatata.xcodeproj
```

The app ships with its catalogue and photos. Running it requires no web server or image conversion. If Xcode tools resolve to Command Line Tools, set `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer` in the current shell using `export`.

## Where to make a change

| Area | Entry points |
| --- | --- |
| App, navigation and settings | [Tatata.swift](../native/Tatata.swiftpm/Tatata.swift) and [Studio.swift](../native/Tatata.swiftpm/Studio.swift) |
| Catalogue, leaf identity and arrangement logic | [Library.swift](../native/Tatata.swiftpm/Library.swift) and [catalog.json](../native/Tatata.swiftpm/Resources/catalog.json) |
| Carousel and photo transitions | [Flow.swift](../native/Tatata.swiftpm/Flow.swift) |
| Detail view, arrangements and poster export | [Detail.swift](../native/Tatata.swiftpm/Detail.swift) |
| Stitch studies and comparison | [Embroidery.swift](../native/Tatata.swiftpm/Embroidery.swift) and [Comparison.swift](../native/Tatata.swiftpm/Comparison.swift) |
| Cards, studio and release notes | [FlowerCard.swift](../native/Tatata.swiftpm/FlowerCard.swift), [Story.swift](../native/Tatata.swiftpm/Story.swift) and [About.swift](../native/Tatata.swiftpm/About.swift) |

### How a leaf travels through the app

An album entry such as [CAB01 / 02](../native/Tatata.swiftpm/Resources/foliage-CAB01-2.jpg) identifies a particular photograph. When an arrangement changes, keep the photo index with its design code. The three-leaf album uses left, centre, right. The editor stores left, right, centre so that a pair can gain a centre leaf.

For each artwork, the browser starts with a 660 × 880 or 1,440 × 1,920 preview. It reads visible 768-pixel JPEG tiles from a local `.tiles` file as the viewer zooms. The app includes 17 potted designs, 17 grouped views, 43 individual leaves and 94 botanical photographs. The [packing script](../native/photos.py) needs the original PNG masters and Pillow only when rebuilding the artwork. The repository contains the app-ready previews and tile sets.

## Check a change

Run from the repository root on macOS with Xcode and Python 3.9 or later.

```sh
python3 native/documentation.py --check
python3 native/checks/language-motion.py
work=$(mktemp -d)
xcrun swiftc -O native/Tatata.swiftpm/Library.swift native/checks/main.swift -o "$work/tatata-check"
"$work/tatata-check" native/Tatata.swiftpm/Resources
```

The Swift checks exercise catalogue data, motion, leaf selection, saved arrangements and photo decoding. For a UI change, also test the affected view with English, Chinese and Italian, including rapid switches and Reduce Motion. Check keyboard focus, both sides of a card and scroll position where applicable. For consistent previews, use an independent test identifier and the launch argument `-tatata.leafGradient NO`.

## Record every app iteration

1. Match the version and build in [Package.swift](../native/Tatata.swiftpm/Package.swift) and the [Xcode project](../native/Tatata.xcodeproj/project.pbxproj).
2. Prepend one entry to [releases.json](../native/Tatata.swiftpm/Resources/releases.json). Write the title and each change in English, Simplified Chinese and Italian. Use `new`, `improved` or `fixed` and preserve earlier entries.
3. Run `python3 native/documentation.py`, followed by `python3 native/documentation.py --check`. The generator updates the edition line in each README, the three changelogs and the illustrated catalogues. Edit the source data for generated content. The rest of each README stays hand-written.
4. Review the diff and commit the source data and generated files together. For documentation-only changes, keep the existing app version.

The [historical supplement](archived-releases.json) preserves the original notes for build 111 from an earlier Git snapshot of the app history. Its 110 preceding entries match the current archive. Build 112 has no verified entry. Keep new changes in the app’s `releases.json` so they also appear in **About Tatata**.

### Release packaging

> [!IMPORTANT]
> `python3 native/release.py` is a maintainer command. It builds and verifies the app, refreshes the documentation, installs the Mac app in `/Applications` and removes older matching Tatata IPAs, including copies in Downloads. Use Xcode for ordinary development.

The script prepares local deliverables. The Mac archive includes the signed device helper, the iOS installation resources and the public key for verifying updates. Keep the corresponding private key on the publishing Mac and back it up separately. A new key would prevent existing installations from accepting future updates.

1. Run `python3 native/checks/mac-update.py` on the publishing Mac. It checks the archive against the official publisher key, the release record and the signed manifest.
2. Push the tested source and its matching version tag. Create a draft GitHub Release for that tag. Upload only `Tatata-Mac-preview.zip` followed by `Tatata-Update.json` from `delivery/Tatata-Native`. Keep both filenames unchanged. The repository provides source downloads.
3. Run `python3 native/checks/mac-update.py --draft` with an authenticated GitHub CLI to compare the two uploaded SHA-256 digests and sizes. Publish the verified draft as the latest stable release.
4. Run `python3 native/checks/mac-update.py --online` to check the public feed through the packaged updater. Confirm that GitHub’s latest release, the tag and the app all refer to the tested build. An older installation can now download it through **Updates & devices**.

[Original engineering notes in Chinese](../native/README.md) · [Release history](../CHANGELOG.md)
