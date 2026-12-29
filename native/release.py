"""Build the native Tatata deliverables locally. Only publish a verified IPA."""
import base64
import ctypes
import fcntl
import hashlib
import json
import os
from pathlib import Path
import plistlib
import subprocess
import struct
import tempfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]
NATIVE = ROOT / "native"
OUTPUT = ROOT / "delivery"
IPA = OUTPUT / "Tatata-Unsigned.ipa"
BUNDLE = "com.tatatastudio.botanical.library"
APP = "Payload/Tatata.app/"
BUILD = Path(tempfile.gettempdir()) / "tatata/native"
STAGE_ONLY = os.environ.get("TATATA_STAGE_ONLY") == "1"
COMPACT = os.environ.get("TATATA_COMPACT_RELEASE") == "1"
os.environ.setdefault("DEVELOPER_DIR", "/Applications/Xcode.app/Contents/Developer")


def check(ok, why):
    if not ok:
        raise ValueError(why)


def run(*args, cwd=NATIVE):
    subprocess.run(args, cwd=cwd, check=True)


def source_zip(path, include_project, workspace):
    prefix = "Tatata/" if include_project else ""
    files = list((NATIVE / "Tatata.swiftpm").rglob("*"))
    if include_project:
        files += [NATIVE / "ExhibitDesk" / name for name in
                  ("main.swift", "Publish.swift", "Update.swift", "project.pbxproj")]
        files += [NATIVE / "checks/desk.swift"]
        files += list((NATIVE / "MacMark.icon").rglob("*"))
        files += list((NATIVE / "Tatata.xcodeproj").rglob("*"))
        files += [NATIVE / "README.md", NATIVE / "checks/main.swift",
                  NATIVE / "checks/language-motion.py", NATIVE / "checks/switch-layout.swift", NATIVE / "checks/menu-motion.py", NATIVE / "checks/menu-timing.py",
                  NATIVE / "checks/handoff-timing.py", NATIVE / "checks/flight-timing.py",
                  NATIVE / "checks/card-input-timing.py", NATIVE / "checks/thread-light.swift",
                  NATIVE / "gradients.swift", NATIVE / "paper-leaves.swift", NATIVE / "arrangement-masks.swift", NATIVE / "photos.py", NATIVE / "comparisons.py", NATIVE / "prepare.cjs", NATIVE / "botanical.py", NATIVE / "botanical.json", NATIVE / "leaf-counts.json"]
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for item in sorted(files):
            rel = item.relative_to(NATIVE)
            if item.is_file() and not any(
                n.startswith(".") or n in ("xcuserdata", "project.xcworkspace") for n in rel.parts
            ):
                z.write(item, prefix + str(rel), compress_type=zipfile.ZIP_STORED if item.suffix == ".tiles" else zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(path) as z:
        check(z.testzip() is None, "Source archive corrupted")
        if workspace is None:
            return
        # Staging outside the synced project keeps SwiftPM from probing its
        # Git metadata. APFS can share the immutable photo pyramids across
        # the two staging trees. Check every clone against the archived bytes.
        root = workspace / path.stem
        clone = getattr(ctypes.CDLL(None), "clonefile", None)
        for entry in z.infolist():
            target = root / entry.filename
            if clone and (target.suffix == ".tiles" or COMPACT):
                original = NATIVE / entry.filename.removeprefix(prefix)
                target.parent.mkdir(parents=True, exist_ok=True)
                if clone(os.fsencode(original), os.fsencode(target), 0) == 0:
                    with target.open("rb") as copy, z.open(entry) as archived:
                        check(hashlib.file_digest(copy, "sha256").digest() ==
                              hashlib.file_digest(archived, "sha256").digest(),
                              f"Staging mismatch for {entry.filename}")
                    continue
            z.extract(entry, root)
    return root


def build(folder, derived, destination, product):
    run("xcodebuild", "-quiet", "-scheme", "Tatata", "-configuration", "Release",
        "-destination", destination, "-derivedDataPath", derived,
        "CODE_SIGNING_ALLOWED=NO", "build", cwd=folder)
    return derived / "Build/Products" / product / "Tatata.app"


def check_history(package):
    history = json.loads((package / "Resources/releases.json").read_text())
    check(history, "Missing release notes")
    builds = [item["build"] for item in history]
    check(builds == sorted(set(builds), reverse=True), "Duplicate or unordered release notes")
    for item in history:
        check(item["version"] and item["changes"], "Empty release notes")
        for change in item["changes"]:
            check(change["kind"] in ("new", "improved", "fixed"), "Invalid change type")
        for text in [item["title"]] + [change["text"] for change in item["changes"]]:
            check(all(text.get(lang, "").strip() for lang in ("zh", "en", "it")),
                  f'Incomplete release notes for {item["version"]}')
    return history


def check_current(info, latest):
    check(info["CFBundleShortVersionString"] == latest["version"]
          and info["CFBundleVersion"] == str(latest["build"]),
          "Update Resources/releases.json to match the release version and build")


def check_comparisons(resources, package):
    source = package / "Resources"
    catalog = json.loads((resources / "catalog.json").read_text())
    photos = json.loads((NATIVE / "botanical.json").read_text())
    expected = set()
    for plant in catalog["plants"]:
        sku = plant["sku"]
        key = "comparison-" + sku
        check(plant["comparisonImage"] == key + ".jpg", "Wrong plate " + sku)
        expected.update(key + ext for ext in (".jpg", "-small.jpg", ".tiles"))
        paths = [item["path"] for item in photos if item["sku"] == sku]
        check(plant.get("source") and paths == plant["realPlantImages"] ==
              [p["path"] for p in plant["botanicalPhotos"]], "Changed botanical references " + sku)
    check(len(photos) == 94 and len(expected) == 51 and
          {p.name for p in resources.glob("comparison-*")} == expected,
          "Incomplete or obsolete comparison files")
    for name in expected | {"catalog.json"}:
        check((source / name).read_bytes() == (resources / name).read_bytes(), "Stale file " + name)


def check_assets(app, package):
    catalog = json.loads((package / "Resources/catalog.json").read_text())
    assets = json.loads(subprocess.check_output(["xcrun", "assetutil", "--info", app / "Assets.car"]))
    names = {asset.get("Name") for asset in assets}
    for plant in catalog["plants"]:
        sku = plant["sku"]
        mask = package / "Assets.xcassets" / f"paper-{sku}.dataset" / "mask.json"
        leaf = json.loads(mask.read_text())
        areas = leaf["areas"]
        check(len(areas) in (2, 3) and min(areas) > 0, "Invalid area measurements " + sku)
        if sku == "ANA17":
            areas[0] /= 0.818 ** 2
        index = leaf["index"]
        check(index == areas.index(max(areas)) + 1 and
              (package / "Resources" / f"foliage-{sku}-{index}.jpg").is_file(),
              "Incorrect paper leaf " + sku)
        raw = base64.b64decode(leaf["mask"], validate=True)
        x, y, w, h = leaf["bounds"]
        check(raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[16:24] == struct.pack(">II", 1440, 1920)
              and 0 <= x < x + w <= 1440 and 0 <= y < y + h <= 1920, "Invalid paper mask " + sku)
        for i, area in enumerate(areas, 1):
            key = f"mix-{sku}-{i}"
            entry = json.loads((package / "Assets.xcassets" / (key + ".dataset") / "mask.json").read_text())
            x, y, w, h = entry["bounds"]
            raw = base64.b64decode(entry["mask"], validate=True)
            check(key in names and entry["index"] == i and entry["area"] > 0
                  and (package / "Resources" / f"foliage-{sku}-{i}.jpg").is_file()
                  and raw[:8] == b"\x89PNG\r\n\x1a\n" and raw[16:24] == struct.pack(">II", 1440, 1920)
                  and 0 <= x < x + w <= 1440 and 0 <= y < y + h <= 1920, "Invalid single leaf " + key)
        for key in [f"field-{sku}-{v}" for v in range(4)] + [
            f"paper-{sku}", f"mask-{sku}-leaf", f"mask-{sku}-pot", f"shadow-{sku}", f"shadow-{sku}-leaf"
        ]:
            check(key in names, "Missing compiled asset " + key)


def write_ipa(app, path):
    with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
        for file in sorted(app.rglob("*")):
            if file.is_file() and not file.name.startswith("."):
                z.write(file, APP + str(file.relative_to(app)))
    with zipfile.ZipFile(path) as z:
        check(z.testzip() is None, "IPA CRC failed")
        info = plistlib.loads(z.read(APP + "Info.plist"))
        check(info["CFBundleIdentifier"] == BUNDLE and info["UIDeviceFamily"] == [1, 2], "Wrong target")
        check(info["CFBundleSupportedPlatforms"] == ["iPhoneOS"], "Wrong platform")
        check(z.getinfo(APP + "Tatata").external_attr >> 16 & 0o111, "Missing executable")
        check(not any("mobileprovision" in k or "_CodeSignature" in k for k in z.namelist()), "Expected unsigned IPA")
        for file in (NATIVE / "Tatata.swiftpm/Resources").iterdir():
            if file.is_file() and not file.name.startswith("."):
                expected = app / file.name if file.suffix == ".png" else file
                check(z.read(APP + file.name) == expected.read_bytes(), "Stale resource " + file.name)
        print("Verified", info["CFBundleShortVersionString"], "build", info["CFBundleVersion"],
              hashlib.sha256(path.read_bytes()).hexdigest())


def old_packages(roots):
    # Check the embedded identifier, not just filenames. Leave unrelated apps untouched.
    for root in roots:
        if not root.is_dir():
            continue
        for path in root.rglob("*.[iI][pP][aA]"):
            if path == IPA or path.is_symlink() or not path.is_file():
                continue
            try:
                with zipfile.ZipFile(path) as z:
                    info = plistlib.loads(z.read(APP + "Info.plist"))
                    if info.get("CFBundleIdentifier") == BUNDLE:
                        yield path
            except (OSError, KeyError, ValueError, zipfile.BadZipFile, plistlib.InvalidFileException):
                continue


def install_mac(app, destination=Path("/Applications/Tatata.app")):
    def identity(bundle):
        info = plistlib.loads((bundle / "Contents/Info.plist").read_bytes())
        check(info["CFBundleIdentifier"] == BUNDLE and info["CFBundleExecutable"] == "Tatata",
              f"Unexpected application at {bundle}")
        return info["CFBundleShortVersionString"], info["CFBundleVersion"]

    version = identity(app)
    with tempfile.TemporaryDirectory(prefix=".Tatata-", dir=destination.parent) as temp:
        staged = Path(temp) / destination.name
        if COMPACT:
            # The extracted, already verified bundle is on the internal
            # APFS volume. Clone it for the same atomic installation check.
            run("/bin/cp", "-cR", app, staged)
        else:
            run("ditto", "--noextattr", "--norsrc", app, staged)
        run("codesign", "--verify", "--strict", staged)
        check(identity(staged) == version, "Incorrect Mac version")
        check(not destination.is_symlink(), f"Refusing to replace symlink at {destination}")
        replacing = destination.exists()
        if replacing:
            identity(destination)
        # macOS renamex_np swaps bundles atomically on the same volume.
        # Keep the existing app in staging until verification succeeds.
        rename = ctypes.CDLL(None, use_errno=True).renamex_np
        rename.argtypes = [ctypes.c_char_p, ctypes.c_char_p, ctypes.c_uint]
        swap, exclusive = 0x02, 0x04
        def move(src, dst):
            if rename(os.fsencode(src), os.fsencode(dst), swap if replacing else exclusive):
                error = ctypes.get_errno()
                raise OSError(error, os.strerror(error), str(dst))
        move(staged, destination)
        try:
            run("codesign", "--verify", "--strict", destination)
            check(identity(destination) == version, "Mac installation version mismatch")
        except Exception:
            move(destination, staged)
            raise
    print("Installed Mac", *version, destination)


def embed_desk(native, mac, ipa, workspace):
    """Reuse the verified iOS executable and all byte-identical Mac media. No signing material."""
    folder = native / "ExhibitDesk"
    res = mac / "Contents/Resources"
    kit = res / "DeviceKit.zip"
    shared = []
    with zipfile.ZipFile(ipa) as source, zipfile.ZipFile(kit, "w", zipfile.ZIP_DEFLATED) as z:
        z.write(folder / "project.pbxproj", "Tatata.xcodeproj/project.pbxproj")
        for entry in source.infolist():
            name = entry.filename.removeprefix(APP)
            check(name == Path(name).name and entry.filename.startswith(APP), "Unexpected iOS payload")
            if name == "PkgInfo":
                continue
            if name == "Info.plist":
                info = plistlib.loads(source.read(entry))
                info["CFBundleIdentifier"] = "$(PRODUCT_BUNDLE_IDENTIFIER)"
                info.pop("UIDeviceFamily")
                z.writestr(name, plistlib.dumps(info))
                continue
            other = res / name
            if other.is_file() and other.stat().st_size == entry.file_size:
                with source.open(entry) as src, other.open("rb") as copy:
                    if hashlib.file_digest(src, "sha256").digest() == hashlib.file_digest(copy, "sha256").digest():
                        shared.append(name)
                        continue
            out = zipfile.ZipInfo("Payload/" + name)
            out.compress_type = zipfile.ZIP_DEFLATED
            out.external_attr = entry.external_attr
            z.writestr(out, source.read(entry))
        z.writestr("Shared.json", json.dumps(shared))
    with zipfile.ZipFile(kit) as z:
        check(z.testzip() is None and z.getinfo("Payload/Tatata").external_attr >> 16 & 0o111,
              "Invalid device kit")
    print("Device kit", len(shared), "shared files,", kit.stat().st_size, "bytes")
    publisher = workspace / "publisher"
    run("xcrun", "swiftc", "-parse-as-library", folder / "Publish.swift", "-o", publisher)
    run(publisher, res / "Tatata-Publisher.pub")
    helper = mac / "Contents/MacOS/TatataDesk"
    slices = []
    for arch in ["arm64", "x86_64"]:
        binary = workspace / ("desk-" + arch)
        run("xcrun", "swiftc", "-O", "-swift-version", "5", "-D", "TATATA_DESK",
            "-target", arch + "-apple-macos14.0", native / "Tatata.swiftpm/ExhibitDesk.swift",
            folder / "main.swift", folder / "Update.swift", "-o", binary)
        slices.append(binary)
    run("xcrun", "lipo", "-create", *slices, "-output", helper)
    run("codesign", "--force", "--sign", "-", helper)
    run("codesign", "--verify", "--strict", helper)


def sign_update(workspace, mac, preview, latest, feed):
    with preview.open("rb") as f:
        digest = hashlib.file_digest(f, "sha256").hexdigest()
    manifest = workspace / "mac.json"
    manifest.write_text(json.dumps(dict(version=latest["version"], build=latest["build"],
                                        bytes=preview.stat().st_size, sha256=digest), sort_keys=True))
    run(workspace / "publisher", feed, manifest, mac / "Contents/Resources/Tatata-Publisher.pub")
    print("Verified signed update", latest["version"], latest["build"], digest)


def release(out, workspace):
    xcode = out / "Tatata-Xcode.zip"
    playground = out / "Tatata-Playground.zip"
    # Keep both verified source trees for the independent builds. On a
    # small volume the two ZIPs can be reproduced later, provided their
    # entire byte streams match the original build inputs.
    digests = {}
    def remember(path):
        if COMPACT:
            with path.open("rb") as f:
                digests[path] = hashlib.file_digest(f, "sha256").digest()
            path.unlink()

    native = source_zip(xcode, True, workspace) / "Tatata"
    remember(xcode)
    package = source_zip(playground, False, workspace) / "Tatata.swiftpm"
    remember(playground)
    latest = check_history(package)[0]
    run("python3", native / "checks/language-motion.py")
    run("xcrun", "swiftc", "-D", "TATATA_DESK", package / "ExhibitDesk.swift", native / "checks/desk.swift",
        "-o", out / "check-desk")
    run(out / "check-desk")
    if STAGE_ONLY:
        with tempfile.TemporaryDirectory(dir=workspace) as derived:
            subprocess.run(["python3", native / "checks/menu-motion.py", "--switch-layout"],
                           env=dict(os.environ, TATATA_MENU_DERIVED_DATA=derived), check=True)
    else:
        run("python3", native / "checks/menu-motion.py", "--switch-layout")
    run("xcrun", "swiftc", "-O", package / "Library.swift", native / "checks/main.swift", "-o", out / "check")
    run("xcrun", "swiftc", "-O", package / "Library.swift", package / "ThreadLight.swift",
        native / "checks/thread-light.swift", "-o", out / "check-thread-light")
    run(out / "check-thread-light", package)
    # Build independently from each verified source archive. Keep the
    # four comparison files, not two entire installed iOS products.
    def verify_ios(folder, derived):
        result = build(folder, derived, "generic/platform=iOS", "Release-iphoneos")
        info = plistlib.loads((result / "Info.plist").read_bytes())
        check_current(info, latest)
        check(info["UIDeviceFamily"] == [1, 2], "Expected iPhone and iPad")
        check(info.get("CADisableMinimumFrameDurationOnPhone") is True, "Missing high refresh opt-in")
        for family in ("iphone", "ipad"):
            orientations = info.get("UISupportedInterfaceOrientations~" + family,
                                    info.get("UISupportedInterfaceOrientations", []))
            check(all("UIInterfaceOrientation" + axis in orientations
                      for axis in ("Portrait", "LandscapeLeft", "LandscapeRight")), "Missing orientations " + family)
        run(out / "check", result, package / "Resources")
        check_assets(result, package)
        check_comparisons(result, package)
        return result

    names = ("AppIcon60x60@2x.png", "AppIcon76x76@2x~ipad.png", "catalog.json", "releases.json")
    with tempfile.TemporaryDirectory(dir=workspace) as derived:
        other = verify_ios(package, Path(derived))
        expected = {name: (other / name).read_bytes() for name in names}
    candidate = out / "Tatata.ipa.tmp"
    with tempfile.TemporaryDirectory(dir=workspace) as derived:
        app = verify_ios(native, Path(derived))
        for name, data in expected.items():
            check((app / name).read_bytes() == data, "Project mismatch " + name)
        run("xcrun", "lipo", "-verify_arch", "arm64", app / "Tatata")
        write_ipa(app, candidate)
    # Free the Catalyst build products before checking the packaged copy.
    # The app we install is the exact signed bundle taken from the ZIP.
    preview = out / "Tatata-Mac-preview.zip"
    with tempfile.TemporaryDirectory(dir=workspace) as derived:
        mac = build(native, Path(derived), "platform=macOS,variant=Mac Catalyst", "Release-maccatalyst")
        mac_info = plistlib.loads((mac / "Contents/Info.plist").read_bytes())
        check_current(mac_info, latest)
        check_comparisons(mac / "Contents/Resources", package)
        check((mac / "Contents/Resources/releases.json").read_bytes() == expected["releases.json"],
              "Mac release notes differ from iOS")
        check(mac_info.get("CFBundleIconName") == "MacMark", "Missing native Mac icon")
        check((mac / "Contents/Resources/MacMark.icns").read_bytes()[:4] == b"icns", "Invalid Mac icon")
        embed_desk(native, mac, candidate, workspace)
        run("codesign", "--force", "--sign", "-", mac)
        run("codesign", "--verify", "--strict", mac)
        run("ditto", "--noextattr", "--norsrc", "-c", "-k", "--keepParent", mac, preview)
    # macOS Finder may attach metadata to bundles in a synced Documents folder.
    with tempfile.TemporaryDirectory(dir=BUILD) as folder:
        run("ditto", "--noextattr", "--norsrc", "-x", "-k", preview, folder)
        packaged = Path(folder) / "Tatata.app"
        run("codesign", "--verify", "--strict", "--deep", packaged)
        check_current(plistlib.loads((packaged / "Contents/Info.plist").read_bytes()), latest)
        run("python3", NATIVE / "documentation.py")
        feed = out / "Tatata-Update.json"
        sign_update(workspace, packaged, preview, latest, feed)
        if STAGE_ONLY:
            install_mac(packaged, OUTPUT / "Tatata.app")
        else:
            install_mac(packaged)
    (OUTPUT / "Tatata-Native").mkdir(exist_ok=True)
    for src, dst in [(preview, OUTPUT / "Tatata-Native"), (feed, OUTPUT / "Tatata-Native"), (xcode, OUTPUT), (playground, OUTPUT)]:
        if src in digests:
            source_zip(src, src == xcode, None)
            with src.open("rb") as f:
                check(hashlib.file_digest(f, "sha256").digest() == digests[src],
                      f"Source archive changed during build: {src.name}")
            print("Reverified", src.name)
        os.replace(src, dst / src.name)
    # Same filesystem so the current IPA stays intact until the new one is ready.
    os.replace(candidate, IPA)
    if STAGE_ONLY:
        print("Staged without installing", IPA)
        return
    for path in old_packages([ROOT, BUILD, Path("/private/tmp/tatata/native"), Path.home() / "Downloads"]):
        path.unlink()
        print("Removed previous Tatata IPA", path)
    print("Published", IPA)


if __name__ == "__main__":
    OUTPUT.mkdir(exist_ok=True)
    BUILD.mkdir(parents=True, exist_ok=True)
    with (BUILD / "release.lock").open("a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        with tempfile.TemporaryDirectory(prefix=".release-", dir=OUTPUT) as folder:
            with tempfile.TemporaryDirectory(prefix="staging-", dir=BUILD) as workspace:
                release(Path(folder), Path(workspace))
