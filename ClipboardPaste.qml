import QtQuick
import QtQuick.Controls as Controls
import Quickshell.Io

Item {
  id: paste
  anchors.fill: parent

  required property var field
  required property var menu
  property int limit: 8192
  property var revision: null
  property var request: null
  property int editSerial: 0

  function override(event) {
    if (event.matches(StandardKey.Paste)) event.accepted = true
  }

  function handle(event) {
    if (!event.matches(StandardKey.Paste)) return false
    event.accepted = true
    start(false)
    return true
  }

  function start(primary, position) {
    if (reader.running || field.readOnly || !field.enabled || !field.visible) return
    var start = typeof position === "number" ? position : field.selectionStart
    var end = typeof position === "number" ? position : field.selectionEnd
    var available = limit - field.length + end - start
    if (available <= 0) {
      menu.showStatus(menu.tr("clipboardLimit"))
      return
    }
    request = {
      serial: editSerial,
      revision: revision,
      start: start,
      end: end,
      available: available
    }
    var path = menu.pluginDir + "/scripts/read-clipboard.py"
    var args = ["python3", path, String(Math.min(1048576, available * 4))]
    if (primary) args.push("--primary")
    reader.command = args
    reader.running = true
  }

  Connections {
    target: paste.field
    function onTextChanged() { paste.editSerial++ }
    function onCursorPositionChanged() { paste.editSerial++ }
    function onSelectionStartChanged() { paste.editSerial++ }
    function onSelectionEndChanged() { paste.editSerial++ }
    function onActiveFocusChanged() { paste.editSerial++ }
  }

  MouseArea {
    anchors.fill: parent
    acceptedButtons: Qt.MiddleButton
    onPressed: function(mouse) {
      paste.field.forceActiveFocus()
      paste.start(true, paste.field.positionAt(mouse.x, mouse.y))
    }
  }

  property Controls.Menu editMenu: Controls.Menu {
    Controls.MenuItem {
      text: paste.menu.tr("clipboardCut")
      enabled: !paste.field.readOnly && paste.field.selectionStart !== paste.field.selectionEnd
      onTriggered: paste.field.cut()
    }
    Controls.MenuItem {
      text: paste.menu.tr("clipboardCopy")
      enabled: paste.field.selectionStart !== paste.field.selectionEnd
      onTriggered: paste.field.copy()
    }
    Controls.MenuItem {
      text: paste.menu.tr("clipboardPaste")
      enabled: !paste.field.readOnly
      onTriggered: Qt.callLater(function() {
        paste.field.forceActiveFocus()
        paste.start(false)
      })
    }
    Controls.MenuItem {
      text: paste.menu.tr("clipboardSelectAll")
      onTriggered: paste.field.selectAll()
    }
  }

  Process {
    id: reader
    stdout: StdioCollector { id: output; waitForEnd: true }
    onExited: {
      var pending = paste.request
      paste.request = null
      var field = paste.field
      if (!pending || pending.serial !== paste.editSerial || pending.revision !== paste.revision
          || !field.activeFocus || !field.visible || !field.enabled || field.readOnly) return
      var result
      try { result = JSON.parse(output.text) } catch (error) { result = {} }
      if (result.error === "too-large" || (result.text && result.text.length > pending.available)) {
        paste.menu.showStatus(paste.menu.tr("clipboardLimit"))
        return
      }
      if (typeof result.text !== "string") {
        paste.menu.showStatus(paste.menu.tr("clipboardUnavailable"))
        return
      }
      if (!result.text) return
      field.remove(pending.start, pending.end)
      field.insert(pending.start, result.text)
    }
  }
}
