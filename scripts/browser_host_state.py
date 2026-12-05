"""Per-user page-saving state shared by the installer and native host."""

import fcntl
import os
from contextlib import contextmanager


def data_path():
    override = os.environ.get("MEGAMENU_DATA_FILE", "").strip()
    if override:
        return os.path.abspath(override)
    return os.path.expanduser("~/.local/share/omarchy-megamenu/data.json")


@contextmanager
def data_lock(path):
    fd = os.open(path + ".lock", os.O_CREAT | os.O_RDWR | os.O_NOFOLLOW, 0o600)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX)
        yield
    finally:
        os.close(fd)


def enabled(path):
    return not os.path.lexists(path + ".browser-host-disabled")


def set_enabled(value):
    path = data_path()
    os.makedirs(os.path.dirname(path), mode=0o700, exist_ok=True)
    marker = path + ".browser-host-disabled"
    with data_lock(path):
        try:
            if value:
                os.rmdir(marker)
            else:
                os.mkdir(marker, mode=0o700)
        except FileNotFoundError:
            if not value:
                raise
        except FileExistsError:
            if value or not os.path.isdir(marker) or os.path.islink(marker):
                raise
