import QtQuick
import Quickshell.Io

Item {
  id: index
  required property string script
  required property bool optedIn
  required property bool menuOpen
  required property var entries
  required property string rootsJson
  required property string query
  property var hits: []
  property string statusKey: "indexIdle"
  property int revision: 0
  property bool dirty: true
  property bool pendingClear: false
  property bool pendingQuery: false
  property bool ready: false
  property var active: null
  property string lastSnapshot: ""

  function refresh() {
    revision++
    hits = []
    dirty = true
    pendingQuery = !!query
    delay.restart()
  }
  function clearCache() {
    pendingClear = true
    refresh()
  }
  function pump() {
    if (active) return
    var request
    if (pendingClear) {
      pendingClear = false
      lastSnapshot = ""
      request = {action:"clear"}
    } else if (optedIn && menuOpen && dirty) {
      dirty = false
      var rows = entries.map(function(e) {
        return {path:e.path, title:e.title, badgeText:e.badgeText, mtime:e.mtime}
      })
      var snapshot = rootsJson + JSON.stringify(rows)
      if (snapshot === lastSnapshot) { pump(); return }
      lastSnapshot = snapshot
      statusKey = "indexBusy"
      request = {action:"sync", roots:JSON.parse(rootsJson), entries:rows}
    } else if (optedIn && menuOpen && query && pendingQuery) {
      pendingQuery = false
      request = {action:"query", text:query}
    } else {
      if ((!optedIn || !menuOpen) && proc.running) proc.running = false
      return
    }
    request.id = revision
    active = request
    if (ready && proc.running) proc.write(JSON.stringify(request) + "\n")
    else proc.running = true
  }

  onEntriesChanged: refresh()
  onRootsJsonChanged: refresh()
  onOptedInChanged: {
    if (!optedIn && active && active.action !== "clear") {
      proc.running = false
      active = null
      ready = false
      lastSnapshot = ""
    }
    if (!optedIn) statusKey = "indexIdle"
    refresh()
  }
  onMenuOpenChanged: {
    lastSnapshot = ""
    refresh()
  }
  onQueryChanged: {
    revision++
    hits = []
    pendingQuery = !!query
    delay.restart()
  }
  Timer { id: delay; interval: 120; onTriggered: index.pump() }
  Process {
    id: proc
    command: ["python3", "-B", index.script]
    stdinEnabled: true
    onStarted: {
      index.ready = true
      if (index.active) write(JSON.stringify(index.active) + "\n")
    }
    onExited: {
      index.ready = false
      if (index.active) {
        index.active = null
        index.lastSnapshot = ""
        index.statusKey = "indexUnavailable"
      }
    }
    stdout: SplitParser {
      onRead: function(line) {
        var job = index.active
        if (!job) return
        var result
        try { result = JSON.parse(line) } catch (error) { result = {} }
        index.active = null
        if (!result.ok) {
          index.statusKey = "indexUnavailable"
          index.lastSnapshot = ""
        } else if (job.action === "sync") {
          index.statusKey = result.limited ? "indexLimited" : "indexReady"
        } else if (job.action === "clear") {
          index.statusKey = "indexIdle"
        } else if (result.id === index.revision && index.optedIn && index.menuOpen) {
          index.hits = result.hits || []
        }
        if (!delay.running) index.pump()
      }
    }
  }
}
