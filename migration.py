"""Read-only account migration audit. Only the host opens the report file."""
import grp
import json
import os
from pathlib import Path
import pwd
import re
import stat
import subprocess
import sys


def acl(path):
    result = subprocess.run(
        ["/usr/bin/getfacl", "-cpnE", "--", path], capture_output=True, check=True
    )
    return result.stdout.decode("ascii").strip().splitlines()


def snapshot(home, workspace, codex):
    uid, gid = os.getuid(), os.getgid()
    result = dict(version=1, agent=pwd.getpwuid(uid).pw_name, uid=uid, gid=gid,
                  paths={}, codex=os.path.isfile(codex) and os.access(codex, os.X_OK))
    for label, path in (("home", home), ("workspace", workspace),
                        ("local", home / ".local"), ("codex", home / ".codex"),
                        ("auth", home / ".codex/auth.json")):
        try:
            info = path.lstat()
        except FileNotFoundError:
            continue
        if stat.S_ISLNK(info.st_mode):
            raise ValueError(f"Inspect symlink at {label} before migration")
        if not (stat.S_ISREG if label == "auth" else stat.S_ISDIR)(info.st_mode):
            raise ValueError(f"Unexpected file type at {label}")
        result["paths"][label] = dict(uid=info.st_uid, gid=info.st_gid,
                                     mode=stat.S_IMODE(info.st_mode), acl=acl(path))
    return result


def scan(home, old_uid, old_gid):
    # Never follow directory symlinks. Count findings without recording filenames.
    counts = dict(old_uid=0, old_gid=0, old_acl=0, broken_links=0, unreadable=0)

    def error(_):
        counts["unreadable"] += 1

    for root, dirs, files in os.walk(home, onerror=error):
        for name in dirs + files:
            path = os.path.join(root, name)
            try:
                info = os.lstat(path)
                counts["old_uid"] += info.st_uid == old_uid
                counts["old_gid"] += info.st_gid == old_gid
                if stat.S_ISLNK(info.st_mode) and not os.path.exists(path):
                    counts["broken_links"] += 1
            except OSError as exc:
                error(exc)
    if old_uid >= 0 or old_gid >= 0:
        pattern = re.compile(rb"^(?:default:)?(?:user:%d|group:%d):" % (old_uid, old_gid))
        with subprocess.Popen(["/usr/bin/getfacl", "-RcpnP", "--", home],
                              stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as proc:
            for line in proc.stdout:
                if pattern.match(line):
                    counts["old_acl"] += 1
            if proc.wait():
                counts["unreadable"] += 1
    return counts


def load_report(path):
    with open(path, "rb") as stream:
        raw = stream.read(65537)
    if len(raw) > 65536:
        raise ValueError("Oversized report")
    data = json.loads(raw)
    if not isinstance(data, dict) or data.get("version") != 1 or not isinstance(data.get("paths"), dict):
        raise ValueError("Invalid report format")
    for key in ("uid", "gid"):
        if type(data.get(key)) is not int or not 0 <= data[key] < 2**32 - 1:
            raise ValueError(f"Invalid {key}")
    if not isinstance(data.get("agent"), str) or not data["uid"]:
        raise ValueError("Invalid agent")
    for key in ("home", "workspace"):
        if key not in data["paths"]:
            raise ValueError(f"Missing {key}")
    for item in data["paths"].values():
        if not isinstance(item, dict) or not isinstance(item.get("acl"), list):
            raise ValueError("Invalid path metadata")
        if any(type(item.get(k)) is not int for k in ("uid", "gid", "mode")):
            raise ValueError("Invalid ownership metadata")
    return data


def compare(current, previous, counts, host_uid):
    failures = []

    def fail(message):
        failures.append(message)
        print("[FAIL]", message)

    for key, lookup in (("uid", pwd.getpwuid), ("gid", grp.getgrgid)):
        print("[INFO]", key, current[key])
        if previous and previous[key] != current[key]:
            print("[WARN]", key, "changed from", previous[key])
            try:
                owner = lookup(previous[key])[0]
            except KeyError:
                continue
            print("[WARN] Previous", key, "now belongs to", ascii(owner))
    if previous and previous["agent"] != current["agent"]:
        print("[WARN] Agent name changed")
    for label in ("home", "workspace", "local", "codex", "auth"):
        item = current["paths"].get(label)
        before = previous["paths"].get(label) if previous else None
        if not item:
            if before or label in ("home", "workspace"):
                fail(f"Missing {label}")
            continue
        print(f"[INFO] {label} uid={item['uid']} gid={item['gid']} mode={item['mode']:04o}")
        if item["uid"] != current["uid"] and not (label == "workspace" and item["uid"] == host_uid):
            fail(f"Unexpected owner of {label}")
        if label == "auth" and item["mode"] & 0o077:
            fail("Credentials accessible to group or others")
        if before:
            for field in ("uid", "gid", "mode", "acl"):
                if before[field] != item[field]:
                    print(f"[WARN] {label} {field} changed")
    if not current["codex"]:
        print("[WARN] Codex missing or not executable")
    for key, value in counts.items():
        if value:
            if key == "broken_links":
                print("[WARN] Broken or inaccessible symlinks", value)
            else:
                fail(f"{key}={value}")
    return int(bool(failures))


def main(mode, filename, agent, home, workspace, codex):
    previous = load_report(filename) if mode == "--migration" and filename else None
    account = pwd.getpwnam(agent)
    old_uid = previous["uid"] if previous and previous["uid"] != account.pw_uid else -1
    old_gid = previous["gid"] if previous and previous["gid"] != account.pw_gid else -1
    # Agent cannot open the trusted helper under the host home. Pipe code only.
    command = ["/usr/bin/sudo", "-n", "-u", agent, "-H", "--", "/usr/bin/env", "-i",
               "PATH=/usr/bin:/bin", "/usr/bin/python3", "-I", "-S", "-", "probe",
               home, workspace, codex, str(old_uid), str(old_gid), mode]
    output = subprocess.check_output(command, input=Path(__file__).read_bytes())
    current, counts = json.loads(output)
    if (current["uid"], current["gid"]) != (account.pw_uid, account.pw_gid):
        raise ValueError("Unexpected probe identity")
    if mode == "--export":
        with open(filename, "x", encoding="utf-8") as stream:
            json.dump(current, stream, indent=2)
            stream.write("\n")
        print("Saved account metadata", ascii(filename))
        return 0
    return compare(current, previous, counts, os.getuid())


if __name__ == "__main__":
    try:
        if sys.argv[1] == "probe":
            home, workspace, codex = map(Path, sys.argv[2:5])
            current = snapshot(home, workspace, codex)
            counts = scan(home, *map(int, sys.argv[5:7])) if sys.argv[7] == "--migration" else {}
            print(json.dumps([current, counts]))
        else:
            sys.exit(main(*sys.argv[1:]))
    except (OSError, ValueError, RecursionError, subprocess.SubprocessError) as exc:
        sys.exit(f"Migration check failed: {ascii(str(exc))}")
