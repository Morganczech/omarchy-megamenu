#!/usr/bin/env python3
"""Read one bounded text selection on a worker process."""

import json
import os
import selectors
import subprocess
import sys
import time

MAX_BYTES = 1048576
TIMEOUT = 2


def read_clipboard(limit, primary):
    command = ["wl-paste", "--no-newline", "--type", "text"]
    if primary:
        command.append("--primary")
    data = bytearray()
    deadline = time.monotonic() + TIMEOUT
    with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL) as reader:
        try:
            with selectors.DefaultSelector() as selector:
                selector.register(reader.stdout, selectors.EVENT_READ)
                while len(data) <= limit:
                    if not selector.select(max(0, deadline - time.monotonic())):
                        return {"error": "timeout"}
                    chunk = os.read(reader.stdout.fileno(), min(65536, limit + 1 - len(data)))
                    if not chunk:
                        if reader.wait(timeout=max(0, deadline - time.monotonic())) != 0:
                            return {"error": "unavailable"}
                        return {"text": data.decode("utf-8")}
                    data.extend(chunk)
                    if time.monotonic() >= deadline:
                        return {"error": "timeout"}
                return {"error": "too-large"}
        finally:
            if reader.poll() is None:
                reader.kill()


def main():
    try:
        limit = min(MAX_BYTES, max(0, int(sys.argv[1])))
        result = read_clipboard(limit, "--primary" in sys.argv[2:])
    except subprocess.TimeoutExpired:
        result = {"error": "timeout"}
    except (OSError, ValueError):
        result = {"error": "unavailable"}
    print(json.dumps(result, ensure_ascii=False))


if __name__ == "__main__":
    main()
