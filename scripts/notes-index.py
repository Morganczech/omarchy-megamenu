#!/usr/bin/env python3
"""Private, rebuildable Markdown search cache. JSON lines over local pipes."""
import json
import os
import re
import sqlite3
import stat
import sys
from pathlib import Path

import notes

BUDGET = 48 * 1024 * 1024


def cache_path():
    root = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache")
    folder = root / "omarchy-megamenu-notes"
    folder.mkdir(mode=0o700, parents=True, exist_ok=True)
    st = folder.lstat()
    if not stat.S_ISDIR(st.st_mode) or st.st_uid != os.getuid() or st.st_mode & 0o077:
        raise PermissionError("private cache directory required")
    return folder / "index.sqlite"


def sync(db, roots, entries):
    db.execute("CREATE TABLE IF NOT EXISTS files(path TEXT PRIMARY KEY, stamp TEXT, size INTEGER)")
    db.execute("CREATE VIRTUAL TABLE IF NOT EXISTS docs USING fts5(title, tags, body, tokenize='unicode61 remove_diacritics 2')")
    if sqlite3.sqlite_version_info >= (3, 42):
        db.execute("INSERT INTO docs(docs,rank) VALUES('secure-delete',1)")
    old = {p: (i, stamp) for i, p, stamp in db.execute("SELECT rowid,path,stamp FROM files")}
    keep = set()
    total = 0
    limited = False
    for entry in entries[:notes.SCAN_CAP]:
        path = entry["path"]
        if path in keep or not path.endswith(".md") or not notes._allowed(path, roots):
            continue
        try:
            parent = notes._open_parent(path)
            try:
                stream, st = notes._open_note(parent, os.path.basename(path))
            finally:
                os.close(parent)
            with stream:
                size = st.st_size
                if size > notes.BODY_CAP or total + size > BUDGET:
                    limited = True
                    continue
                title = str(entry.get("title", ""))[:512]
                tags = str(entry.get("badgeText", ""))[:512]
                stamp = json.dumps([st.st_ino, st.st_dev, st.st_ctime_ns, size, title, tags])
                previous = old.get(path)
                if not previous or previous[1] != stamp:
                    raw = stream.read(notes.BODY_CAP + 1)
                    if len(raw) != size:
                        continue
                    body = notes._split(raw.decode("utf8").replace("\r\n", "\n"))[1]
                    if previous:
                        db.execute("DELETE FROM docs WHERE rowid=?", (previous[0],))
                    cur = db.execute("INSERT OR REPLACE INTO files(path,stamp,size) VALUES(?,?,?)", (path, stamp, size))
                    db.execute("INSERT INTO docs(rowid,title,tags,body) VALUES(?,?,?,?)", (cur.lastrowid, title, tags, body))
                total += size
                keep.add(path)
        except (OSError, UnicodeError):
            continue
    for path in old.keys() - keep:
        db.execute("DELETE FROM docs WHERE rowid=?", (old[path][0],))
        db.execute("DELETE FROM files WHERE path=?", (path,))
    return {"count": len(keep), "limited": limited}


def search(db, query):
    terms = []
    for phrase, word in re.findall(r'"([^"]+)"|([^\s"]+)', query[:256])[:12]:
        tokens = re.findall(r"[^\W_]+", phrase or word)
        if tokens:
            terms.append('"' + " ".join(tokens) + '"' + ("" if phrase else "*"))
    if not terms:
        return []
    sql = """SELECT files.path, snippet(docs,2,'⟦','⟧',' … ',16)
             FROM docs JOIN files ON files.rowid=docs.rowid WHERE docs MATCH ?
             ORDER BY bm25(docs,5,3,1) LIMIT 60"""
    return [{"path": p, "snippet": s[:320]} for p, s in db.execute(sql, (" AND ".join(terms),))]


def main():
    os.umask(0o077)
    for line in sys.stdin:
        request = {}
        try:
            request = json.loads(line)
            path = cache_path()
            action = request["action"]
            if action == "clear":
                for suffix in ("", "-journal", "-wal", "-shm"):
                    Path(str(path) + suffix).unlink(missing_ok=True)
                result = {}
            else:
                uri = path.as_uri() + ("?mode=ro" if action == "query" else "?mode=rwc")
                db = sqlite3.connect(uri, uri=True)
                try:
                    with db:
                        if action == "sync":
                            db.execute("PRAGMA secure_delete=ON")
                            result = sync(db, request["roots"], request["entries"])
                        elif action == "query":
                            result = {"hits": search(db, request["text"])}
                        else:
                            raise ValueError("unknown action")
                finally:
                    db.close()
            result["ok"] = True
        except (sqlite3.Error, OSError, ValueError, KeyError, TypeError):
            result = {"ok": False}
        result["id"] = request.get("id")
        print(json.dumps(result), flush=True)


if __name__ == "__main__":
    main()
