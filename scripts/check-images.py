#!/usr/bin/env python3
"""Read candidate formats without executing target software or writing flash."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import struct
import sys
import tarfile


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def manifest_check(path, selection, versions):
    packages = {}
    for line in path.read_text().splitlines():
        if line.strip():
            name, version = line.split(" - ", 1)
            require(name not in packages, f"Duplicate manifest entry: {name}")
            packages[name] = version
    for token in selection.read_text().splitlines():
        if not token or token.startswith("#"):
            continue
        if token.startswith("-"):
            require(token[1:] not in packages, f"Excluded package: {token[1:]}")
        else:
            require(token in packages, f"Missing required package: {token}")
    forbidden = re.compile(
        r"(^|[-_])(travelmate|openclash|mosdns|adguardhome|adguard-home|"
        r"frpc|frps|ddns|lucky|docker|dockerd|samba[0-9]*|"
        r"transmission|aria2|p910nd|mjpg-streamer|mpd)($|[-_])", re.I
    )
    require(not any(forbidden.search(name) for name in packages),
            "Manifest contains an excluded application")
    observed = {name: packages.get(name) for name in versions}
    print("Observed pinned packages: " + json.dumps(observed), file=sys.stderr)
    require(observed == versions, f"Resolved package versions differ from lock: expected {versions}")
    return packages


def extract_tar(image, board, report):
    with tarfile.open(image, "r:") as archive:
        paths = {}
        for item in archive:
            parts = item.name.rstrip("/").split("/")
            require(parts[0].startswith("sysupgrade-") and len(parts) <= 2
                    and (len(parts) == 1 and item.isdir()
                         or len(parts) == 2 and item.isfile()
                         and parts[1] in {"CONTROL", "kernel", "root", "dtb"}),
                    f"Unexpected tar entry: {item.name}")
            if item.isfile():
                require(parts[1] not in paths, f"Duplicate tar entry: {item.name}")
                paths[parts[1]] = item
        require({"kernel", "root", "CONTROL"} <= paths.keys(), "Incomplete sysupgrade tar")
        require(len({item.name.split("/")[0] for item in paths.values()}) == 1,
                "Multiple sysupgrade tar directories")
        control = archive.extractfile(paths["CONTROL"]).read().decode("ascii").strip()
        valid = {"BOARD=" + board, "BOARD=" + board.replace(",", "_")}
        require(control in valid, f"Unexpected sysupgrade CONTROL: {control}")
        for member, output, magic in [
            ("kernel", "kernel.itb", bytes.fromhex("d00dfeed")),
            ("root", "root.squashfs", b"hsqs"),
        ]:
            with archive.extractfile(paths[member]) as source, (report / output).open("wb") as dest:
                require(source.read(4) == magic, f"Wrong magic for {member}")
                source.seek(0)
                shutil.copyfileobj(source, dest)
        return paths["kernel"].size, paths["root"].size


def audit_ubi(image, peb_size, io_size, expected):
    """Check the first LEB header of each payload and both volume-table names."""
    size = image.stat().st_size
    require(size > 0 and size % peb_size == 0, "Factory UBI has invalid PEB alignment")
    first_leb = {}
    volume_tables = []
    with image.open("rb") as data:
        for _ in range(size // peb_size):
            block = data.read(peb_size)
            require(block[:4] == b"UBI#", "Invalid UBI EC header")
            vid, payload = struct.unpack_from(">II", block, 16)
            require(vid == io_size and payload == 2 * io_size, "Unexpected UBI NAND geometry")
            require(block[vid:vid + 4] == b"UBI!", "Invalid UBI VID header")
            volume, leb = struct.unpack_from(">II", block, vid + 8)
            if volume == 0x7fffefff:
                volume_tables.append(block[payload:payload + 172 * 3])
            elif leb == 0:
                first_leb[volume] = block[payload:payload + 4]
    require(len(volume_tables) == 2 and volume_tables[0] == volume_tables[1],
            "Missing or inconsistent UBI volume tables")
    for volume, name in enumerate(expected):
        record = volume_tables[0][172 * volume:172 * (volume + 1)]
        length = struct.unpack_from(">H", record, 14)[0]
        require(record[16:16 + length] == name.encode(), f"Wrong UBI volume {volume}")
    require(first_leb.get(0) == bytes.fromhex("d00dfeed") and first_leb.get(1) == b"hsqs",
            "Factory UBI data does not contain FIT kernel and SquashFS")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("firmware", type=Path)
    parser.add_argument("report", type=Path)
    parser.add_argument("packages", type=Path)
    parser.add_argument("--profile", required=True)
    parser.add_argument("--board", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--revision", required=True)
    parser.add_argument("--target", required=True)
    parser.add_argument("--arch", required=True)
    parser.add_argument("--nand", type=int, required=True)
    parser.add_argument("--leb", type=int, required=True)
    parser.add_argument("--old-lebs", type=int, required=True)
    parser.add_argument("--size-goal", type=int, required=True)
    parser.add_argument("--pin", action="append", default=[])
    args = parser.parse_args()
    profile = json.loads((args.firmware / "profiles.json").read_text())
    header = ("version_number", "version_code", "target", "arch_packages")
    require(tuple(profile[key] for key in header)
            == (args.version, args.revision, args.target, args.arch),
            "Candidate ImageBuilder metadata does not match locked release")
    board = profile["profiles"][args.profile]
    require(board["supported_devices"] == [args.board], "Wrong candidate board metadata")
    selected = {}
    for suffix in ("-squashfs-sysupgrade.bin", "-squashfs-factory.ubi"):
        entries = [entry for entry in board["images"]
                   if entry["name"].endswith(args.profile + suffix)]
        require(len(entries) == 1, f"Expected exactly one profile image ending in {suffix}")
        entry = entries[0]
        path = args.firmware / entry["name"]
        require(path.parent == args.firmware and path.is_file(), "Missing or invalid candidate filename")
        require(path.stat().st_size == entry["size"] <= args.nand, f"Invalid candidate size: {path}")
        with path.open("rb") as data:
            digest = hashlib.file_digest(data, "sha256").hexdigest()
        require(digest == entry["sha256"], f"Wrong candidate digest: {path}")
        print(f"Built {path.name}: {entry['size']} bytes", file=sys.stderr)
        selected[suffix] = path

    upgrade = selected["-squashfs-sysupgrade.bin"]
    manifests = list(args.firmware.glob(f"*{args.profile}.manifest"))
    require(len(manifests) == 1, "Expected one candidate package manifest")
    packages = manifest_check(manifests[0], args.packages, dict(pin.split("=", 1) for pin in args.pin))
    linux = profile["linux_kernel"]
    require(packages.get("kernel") == f'{linux["version"]}~{linux["vermagic"]}-r{linux["release"]}',
            "Installed kernel ABI differs from candidate metadata")
    args.report.mkdir(exist_ok=True)
    kernel_size, root_size = extract_tar(upgrade, args.board, args.report)
    lebs = sum((size + args.leb - 1) // args.leb for size in (kernel_size, root_size))
    require(lebs < args.old_lebs, "Kernel and rootfs would not leave a LEB in the reported UBI budget")
    factory = selected["-squashfs-factory.ubi"]
    audit_ubi(factory, 131072, 2048, ("kernel", "rootfs", "rootfs_data"))

    report = {
        "sysupgrade_bytes": upgrade.stat().st_size,
        "factory_bytes": factory.stat().st_size,
        "kernel_bytes": kernel_size,
        "rootfs_bytes": root_size,
        "within_size_goal": upgrade.stat().st_size <= args.size_goal,
        "projected_remaining_LEBs_excluding_rootfs_data_max": args.old_lebs - lebs,
        "packages": len(packages),
        "selected_package_versions": {
            name: packages[name] for name in (
                "luci-app-passwall2", "luci-i18n-passwall2-zh-cn", "sing-box", "xray-core",
                "zerotier", "luci-app-zerotier", "luci-theme-argon", "dnsmasq-full",
            )
        },
        "kernel_abi": packages["kernel"],
    }
    print(json.dumps(report, indent=2))


if __name__ == "__main__":
    main()
