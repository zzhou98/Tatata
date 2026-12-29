"""Read-only Mac release checks. Run after native/release.py, on the publishing Mac."""
import argparse
import hashlib
import json
from pathlib import Path
import plistlib
import subprocess
import tempfile
import zipfile


ROOT = Path(__file__).resolve().parents[2]
FILES = ROOT / "delivery/Tatata-Native"
APP = Path("/Applications/Tatata.app")
REPO = "zzhou98/Tatata"
ARCHIVE = "Tatata-Mac-preview.zip"
MANIFEST = "Tatata-Update.json"
FEED = f"https://github.com/{REPO}/releases/latest/download/{MANIFEST}"
# SHA-256 of the public verification key shipped in the first updater (build 239).
PUBLISHER = "9794d6d7efa821faffcd167f74df4198df68dd014c6946fe3b772a193f23b72f"
HISTORY = "native/Tatata.swiftpm/Resources/releases.json"


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def digest(path):
    with path.open("rb") as file:
        return hashlib.file_digest(file, "sha256").hexdigest()


def check_feed(online):
    request = dict(action="check", targets=[], source=FEED)
    if not online:
        request["folder"] = FILES.as_uri()
    with tempfile.TemporaryDirectory() as directory:
        job = Path(directory)
        (job / "request.json").write_text(json.dumps(request))
        subprocess.run([APP / "Contents/MacOS/TatataDesk", job], check=True, timeout=90)
        result = json.loads((job / "reply.json").read_bytes())
    require(result["status"] == "latest", f"Updater returned {result['status']}")
    return result["release"]


def check_bundle():
    # Use the verified local installation to read the feed. Never run downloaded code.
    contents = APP / "Contents"
    resources = contents / "Resources"
    subprocess.run(["codesign", "--verify", "--deep", "--strict", APP], check=True)
    require(digest(resources / "Tatata-Publisher.pub") == PUBLISHER, "Unexpected publisher key")
    history = resources / "releases.json"
    require(history.read_bytes() == (ROOT / HISTORY).read_bytes(), "Local release history differs")
    entry = json.loads(history.read_bytes())[0]
    info = plistlib.loads((contents / "Info.plist").read_bytes())
    require(info["CFBundleIdentifier"] == "com.tatatastudio.botanical.library", "Unexpected app")
    archive = FILES / ARCHIVE
    size = archive.stat().st_size
    require(0 < size < 2**31, "Archive outside the GitHub asset size limit")
    release = dict(version=entry["version"], build=entry["build"], bytes=size, sha256=digest(archive))
    require(check_feed(False) == release, "Signed manifest does not describe this archive")
    with zipfile.ZipFile(archive) as mac:
        for name in ("Info.plist", "MacOS/TatataDesk", "MacOS/Tatata", "Resources/DeviceKit.zip",
                     "Resources/Tatata-Publisher.pub", "Resources/releases.json", "_CodeSignature/CodeResources"):
            with mac.open("Tatata.app/Contents/" + name) as member:
                require(hashlib.file_digest(member, "sha256").hexdigest() == digest(contents / name),
                        f"Packaged file differs from installation: {name}")
    with zipfile.ZipFile(resources / "DeviceKit.zip") as kit:
        require(kit.testzip() is None, "Corrupt device resources")
        require(kit.getinfo("Payload/Tatata").external_attr >> 16 & 0o111, "Missing iOS executable")
        require(kit.getinfo("Tatata.xcodeproj/project.pbxproj").file_size > 0, "Missing signing project")
        shared = json.loads(kit.read("Shared.json"))
        require("releases.json" in shared and all((resources / name).is_file() for name in shared),
                "Missing shared resources")
        ios = plistlib.loads(kit.read("Info.plist"))
    for data in (info, ios):
        require((data["CFBundleShortVersionString"], int(data["CFBundleVersion"])) ==
                (entry["version"], entry["build"]), "Mac and iOS must match the release record")
    return release


def check_github(release, draft):
    tag = "v" + release["version"]
    args = ["gh", "release", "view"]
    if draft:
        args.append(tag)
    fields = "tagName,isDraft,isPrerelease,assets"
    remote = json.loads(subprocess.check_output(args + ["-R", REPO, "--json", fields]))
    require(remote["tagName"] == tag and remote["isDraft"] == draft and not remote["isPrerelease"],
            "Unexpected GitHub release or visibility")
    assets = {asset["name"]: asset for asset in remote["assets"]}
    require(set(assets) == {ARCHIVE, MANIFEST}, "Expected only the Mac ZIP and signed manifest")
    for name, asset in assets.items():
        path = FILES / name
        sha = release["sha256"] if name == ARCHIVE else digest(path)
        require(asset["state"] == "uploaded" and asset["size"] == path.stat().st_size
                and asset["digest"] == "sha256:" + sha, f"Upload mismatch: {name}")
    local = subprocess.check_output(["git", "rev-parse", f"refs/tags/{tag}^{{commit}}"], cwd=ROOT, text=True).strip()
    published = subprocess.check_output(["gh", "api", f"repos/{REPO}/commits/{tag}", "--jq", ".sha"],
                                        text=True).strip()
    require(local == published, "Local and remote source tags differ")
    record = subprocess.check_output(["git", "show", f"{local}:{HISTORY}"], cwd=ROOT)
    require(record == (ROOT / HISTORY).read_bytes(), "The source tag has different release notes")
    if not draft:
        require(check_feed(True) == release, "Public update feed differs from local release")
    print("Verified", tag, local, "draft" if draft else FEED)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--draft", action="store_true", help="Check the draft assets with GitHub CLI")
    mode.add_argument("--online", action="store_true", help="Check the latest release and public update URL")
    args = parser.parse_args()
    release = check_bundle()
    print("Verified signed Mac update and device kit", release)
    if args.draft or args.online:
        check_github(release, args.draft)
