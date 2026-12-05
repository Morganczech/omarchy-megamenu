#!/usr/bin/env python3
"""Register the Megamenu native messaging host for Chrome and Firefox.

Run this from the plugin directory (or a git checkout). It points the
browsers at scripts/native-host.py next to this file and allows the
extension id pinned in extension/manifest.json.
"""

import ctypes
import errno
import json
import os
import stat
import sys

AT_FDCWD = -100
RENAME_NOREPLACE = 1

HOST_NAME = "gruut.megamenu"
GECKO_ID = "megamenu@gruut"
DESCRIPTION = "Save the current page into Omarchy Megamenu"

CHROME_ROOTS = [
    "~/.config/google-chrome",
    "~/.config/chromium",
    "~/.config/BraveSoftware/Brave-Browser",
    "~/.config/microsoft-edge",
    "~/.config/vivaldi",
]
# Firefox always gets a manifest. The others are written when that browser
# already has a config directory, so unused browsers are left untouched.
ALWAYS_FIREFOX = ["~/.mozilla/native-messaging-hosts"]
OPTIONAL_FIREFOX = [
    "~/.librewolf/native-messaging-hosts",
    "~/.zen/native-messaging-hosts",
]


def repo_root():
    return os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def extension_id():
    manifest_path = os.path.join(repo_root(), "extension", "manifest.json")
    with open(manifest_path, "r", encoding="utf-8") as handle:
        manifest = json.load(handle)
    key = manifest.get("key")
    if not key:
        raise SystemExit(f"Missing \"key\" in {manifest_path}")
    import base64
    import hashlib
    der = base64.b64decode(key)
    digest = hashlib.sha256(der).hexdigest()[:32]
    return "".join(chr(ord("a") + int(char, 16)) for char in digest)


def chrome_manifest(host_path, ext_id):
    return {
        "name": HOST_NAME,
        "description": DESCRIPTION,
        "path": host_path,
        "type": "stdio",
        "allowed_origins": [f"chrome-extension://{ext_id}/"],
    }


def firefox_manifest(host_path):
    return {
        "name": HOST_NAME,
        "description": DESCRIPTION,
        "path": host_path,
        "type": "stdio",
        "allowed_extensions": [GECKO_ID],
    }


def _rename_noreplace(src, dst):
    libc = ctypes.CDLL(None, use_errno=True)
    try:
        renameat2 = libc.renameat2
    except AttributeError:
        raise OSError(errno.ENOSYS, "atomic no-replace rename is unavailable") from None
    renameat2.argtypes = [ctypes.c_int, ctypes.c_char_p, ctypes.c_int,
                         ctypes.c_char_p, ctypes.c_uint]
    renameat2.restype = ctypes.c_int
    if renameat2(AT_FDCWD, os.fsencode(src), AT_FDCWD, os.fsencode(dst), RENAME_NOREPLACE) != 0:
        err = ctypes.get_errno()
        raise OSError(err, os.strerror(err), dst)


def _regular_file(path):
    try:
        return stat.S_ISREG(os.lstat(path).st_mode)
    except FileNotFoundError:
        return False


def read_manifest(path):
    """Return the JSON object, None when absent, or False when it is not a regular file we can trust."""
    if not os.path.lexists(path):
        return None
    if not _regular_file(path):
        return False
    try:
        with open(path, "r", encoding="utf-8") as handle:
            data = json.load(handle)
    except (OSError, json.JSONDecodeError, UnicodeError):
        return False
    if not isinstance(data, dict):
        return False
    return data


def same_host(existing, host_path):
    if not isinstance(existing, dict) or existing.get("name") != HOST_NAME:
        return False
    recorded = existing.get("path")
    if not isinstance(recorded, str) or not recorded:
        return False
    try:
        return os.path.realpath(recorded) == os.path.realpath(host_path)
    except OSError:
        return False


def registration_state(path, host_path):
    existing = read_manifest(path)
    if existing is None:
        return "absent"
    if existing is False or not same_host(existing, host_path):
        return "foreign"
    return "ours"


def write_json(path, payload, dry_run, quiet=False):
    expanded = os.path.expanduser(path)
    host_path = payload.get("path") or ""
    state = registration_state(expanded, host_path)
    if state == "foreign":
        if not quiet:
            print(f"refusing to replace existing registration {expanded}", file=sys.stderr)
        return None
    if dry_run:
        if not quiet:
            print(f"would write {expanded}")
        return expanded
    os.makedirs(os.path.dirname(expanded), exist_ok=True)
    tmp = expanded + ".tmp"
    flags = os.O_WRONLY | os.O_CREAT | os.O_EXCL | os.O_NOFOLLOW | os.O_CLOEXEC
    try:
        fd = os.open(tmp, flags, 0o644)
    except FileExistsError:
        if not _regular_file(tmp):
            print(f"refusing to replace existing registration {tmp}", file=sys.stderr)
            return None
        os.unlink(tmp)
        fd = os.open(tmp, flags, 0o644)
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as handle:
            json.dump(payload, handle, indent=2)
            handle.write("\n")
            handle.flush()
            os.fsync(handle.fileno())
        os.chmod(tmp, 0o644)
        try:
            _rename_noreplace(tmp, expanded)
        except FileExistsError:
            # Created between the check and the rename. Replace only our own host.
            if registration_state(expanded, host_path) != "ours":
                print(f"refusing to replace existing registration {expanded}", file=sys.stderr)
                return None
            os.replace(tmp, expanded)
        tmp = None
    finally:
        if tmp is not None:
            try:
                os.unlink(tmp)
            except FileNotFoundError:
                pass
    if not quiet:
        print(f"wrote {expanded}")
    return expanded


def remove_path(path, dry_run, host_path, quiet=False):
    expanded = os.path.expanduser(path)
    state = registration_state(expanded, host_path)
    if state == "absent":
        return "absent"
    if state == "foreign":
        if not quiet:
            print(f"refusing to remove existing registration {expanded}", file=sys.stderr)
        return "foreign"
    if dry_run:
        if not quiet:
            print(f"would remove {expanded}")
        return "removed"
    os.remove(expanded)
    return "removed"


def target_dirs():
    chrome_dirs = []
    for root in CHROME_ROOTS:
        expanded = os.path.expanduser(root)
        if os.path.isdir(expanded):
            chrome_dirs.append(os.path.join(root, "NativeMessagingHosts"))
    firefox_dirs = list(ALWAYS_FIREFOX)
    for directory in OPTIONAL_FIREFOX:
        parent = os.path.dirname(os.path.expanduser(directory))
        if os.path.isdir(parent):
            firefox_dirs.append(directory)
    return chrome_dirs, firefox_dirs


def host_manifest_paths(directories):
    filename = HOST_NAME + ".json"
    return [os.path.expanduser(os.path.join(directory, filename)) for directory in directories]


def registered_paths(directories, host_path):
    return [path for path in host_manifest_paths(directories)
            if registration_state(path, host_path) == "ours"]


def emit(payload, json_mode):
    if json_mode:
        print(json.dumps(payload, ensure_ascii=False))
        return
    if not payload.get("ok", True):
        raise SystemExit(payload.get("error") or "Registration failed")
    for path in payload.get("wrote") or []:
        print(f"wrote {path}")
    for path in payload.get("removed") or []:
        print(f"removed {path}")
    if "registered" in payload:
        state = "registered" if payload["registered"] else "not registered"
        print(f"Firefox host is {state}.")


def main():
    args = set(sys.argv[1:])
    dry_run = "--dry-run" in args
    remove = "--remove" in args
    firefox_only = "--firefox-only" in args
    json_mode = "--json" in args
    status_only = "--status" in args
    host_path = os.path.join(repo_root(), "scripts", "native-host.py")
    if not os.path.isfile(host_path):
        emit({"ok": False, "error": f"Missing host script: {host_path}"}, json_mode)
        return 1
    if not dry_run and not remove and not status_only:
        mode = os.stat(host_path).st_mode
        os.chmod(host_path, mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)

    chrome_dirs, firefox_dirs = target_dirs()
    if firefox_only:
        chrome_dirs = []
    filename = HOST_NAME + ".json"

    firefox_manifest_path = os.path.expanduser("~/.mozilla/native-messaging-hosts/" + filename)

    def firefox_registered():
        return registration_state(firefox_manifest_path, host_path) == "ours"

    if status_only:
        found = registered_paths(firefox_dirs if firefox_only else chrome_dirs + firefox_dirs, host_path)
        emit({
            "ok": True,
            "registered": firefox_registered(),
            "paths": found,
        }, json_mode)
        return 0

    if remove:
        removed = []
        refused = []
        for directory in chrome_dirs + firefox_dirs:
            path = os.path.join(directory, filename)
            outcome = remove_path(path, dry_run, host_path, quiet=json_mode)
            expanded = os.path.expanduser(path)
            if outcome == "removed" and not dry_run:
                removed.append(expanded)
            elif outcome == "foreign":
                refused.append(expanded)
        if refused:
            emit({
                "ok": False,
                "error": "Refusing to remove an existing browser host registration",
                "removed": removed,
                "refused": refused,
                "registered": firefox_registered(),
            }, json_mode)
            return 1
        emit({"ok": True, "removed": removed, "registered": firefox_registered()}, json_mode)
        return 0

    if not firefox_only and not chrome_dirs and not json_mode:
        print("No Chromium-based browser config found. Chrome, Chromium, Brave, Edge, and Vivaldi will be skipped until one of them has been started.", file=sys.stderr)

    wrote = []
    refused = []

    def record(result, directory):
        if result:
            wrote.append(result)
        else:
            refused.append(os.path.expanduser(os.path.join(directory, filename)))

    if chrome_dirs:
        ext_id = extension_id()
        for directory in chrome_dirs:
            record(write_json(
                os.path.join(directory, filename),
                chrome_manifest(host_path, ext_id),
                dry_run,
                quiet=json_mode,
            ), directory)
    for directory in firefox_dirs:
        record(write_json(
            os.path.join(directory, filename),
            firefox_manifest(host_path),
            dry_run,
            quiet=json_mode,
        ), directory)

    if refused:
        emit({
            "ok": False,
            "error": "Refusing to replace an existing browser host registration",
            "refused": refused,
            "wrote": [] if dry_run else wrote,
            "registered": firefox_registered(),
            "geckoId": GECKO_ID,
        }, json_mode)
        return 1

    if json_mode:
        emit({
            "ok": True,
            "registered": True,
            "wrote": [] if dry_run else wrote,
            "geckoId": GECKO_ID,
        }, True)
        return 0

    extension_dir = os.path.join(repo_root(), "extension")
    print("")
    print(f"Firefox id:   {GECKO_ID}")
    print(f"Load this folder as an unpacked extension: {extension_dir}")
    print("Firefox / Zen: about:debugging  →  This Firefox  →  Load Temporary Add-on  →  extension/manifest.json")
    print("Open Megamenu once before the first save so data.json exists.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
