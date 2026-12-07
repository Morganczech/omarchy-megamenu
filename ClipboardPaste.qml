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
  property bool writable: true
  property bool multiline: false
  property var request: null
  property int editSerial: 0

  function override(event) {
    if (!writable) return
    if (event.matches(StandardKey.Paste) || event.matches(StandardKey.Cut)
        || event.matches(StandardKey.Undo) || event.matches(StandardKey.Redo)) {
      event.accepted = true
    }
  }

  function handleShortcut(event) {
    if (event.matches(StandardKey.Paste)) {
      event.accepted = true
      if (writable) start(false)
      return true
    }
    if (event.matches(StandardKey.Cut)) {
      event.accepted = true
      if (writable) cutSelection()
      return true
    }
    if (event.matches(StandardKey.Undo)) {
      event.accepted = true
      if (writable && typeof field.undo === "function" && field.canUndo) field.undo()
      return true
    }
    if (event.matches(StandardKey.Redo)) {
      event.accepted = true
      if (writable && typeof field.redo === "function" && field.canRedo) field.redo()
      return true
    }
    return false
  }

  function replaceSelection(text) {
    if (!writable || !field.enabled || !field.visible) return
    var start = Math.min(field.selectionStart, field.selectionEnd)
    var end = Math.max(field.selectionStart, field.selectionEnd)
    if (start !== end) field.remove(start, end)
    if (text) field.insert(start, text)
  }

  function cutSelection() {
    if (!writable || field.selectionStart === field.selectionEnd) return
    field.copy()
    var start = Math.min(field.selectionStart, field.selectionEnd)
    var end = Math.max(field.selectionStart, field.selectionEnd)
    field.remove(start, end)
  }

  function wordStartBefore(text, pos) {
    var i = pos
    while (i > 0 && /\s/.test(text.charAt(i - 1))) i--
    if (i > 0 && /\w/.test(text.charAt(i - 1))) {
      while (i > 0 && /\w/.test(text.charAt(i - 1))) i--
    } else if (i > 0) {
      while (i > 0 && !/\s|\w/.test(text.charAt(i - 1))) i--
    }
    return i
  }

  function wordEndAfter(text, pos) {
    var len = text.length
    var i = pos
    if (i < len && /\s/.test(text.charAt(i))) {
      while (i < len && /\s/.test(text.charAt(i))) i++
      return i
    }
    if (i < len && /\w/.test(text.charAt(i))) {
      while (i < len && /\w/.test(text.charAt(i))) i++
    } else if (i < len) {
      while (i < len && !/\s|\w/.test(text.charAt(i))) i++
    }
    while (i < len && /\s/.test(text.charAt(i))) i++
    return i
  }

  function handleEdit(event) {
    if (!writable || !field.enabled || !field.visible) return false
    var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    var alt = (event.modifiers & Qt.AltModifier) !== 0
    var meta = (event.modifiers & Qt.MetaModifier) !== 0

    if (event.key === Qt.Key_Backspace && !alt && !meta) {
      var start = Math.min(field.selectionStart, field.selectionEnd)
      var end = Math.max(field.selectionStart, field.selectionEnd)
      if (start !== end) {
        field.remove(start, end)
      } else if (field.cursorPosition > 0) {
        var pos = field.cursorPosition
        var from = ctrl ? wordStartBefore(field.text, pos) : (
          pos >= 2 && field.text.charCodeAt(pos - 1) >= 0xDC00 && field.text.charCodeAt(pos - 1) <= 0xDFFF
          && field.text.charCodeAt(pos - 2) >= 0xD800 && field.text.charCodeAt(pos - 2) <= 0xDBFF
            ? pos - 2 : pos - 1
        )
        field.remove(from, pos)
      }
      event.accepted = true
      return true
    }

    if (event.key === Qt.Key_Delete && !alt && !meta) {
      var delStart = Math.min(field.selectionStart, field.selectionEnd)
      var delEnd = Math.max(field.selectionStart, field.selectionEnd)
      if (delStart !== delEnd) {
        field.remove(delStart, delEnd)
      } else if (field.cursorPosition < field.length) {
        var cur = field.cursorPosition
        var to = ctrl ? wordEndAfter(field.text, cur) : (
          cur + 1 < field.length && field.text.charCodeAt(cur) >= 0xD800 && field.text.charCodeAt(cur) <= 0xDBFF
          && field.text.charCodeAt(cur + 1) >= 0xDC00 && field.text.charCodeAt(cur + 1) <= 0xDFFF
            ? cur + 2 : cur + 1
        )
        field.remove(cur, to)
      }
      event.accepted = true
      return true
    }

    if (multiline && !ctrl && !alt && !meta) {
      if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        replaceSelection("\n")
        event.accepted = true
        return true
      }
      if (event.key === Qt.Key_Tab) {
        replaceSelection("\t")
        event.accepted = true
        return true
      }
    }

    if (!ctrl && !alt && !meta && event.text) {
      var clean = String(event.text).replace(/[\u0000-\u001F\u007F]/g, "")
      if (clean.length > 0) {
        replaceSelection(clean)
        event.accepted = true
        return true
      }
    }

    return false
  }

  function handle(event) {
    if (handleShortcut(event)) return true
    return handleEdit(event)
  }

  function start(primary, position) {
    if (reader.running || !writable || !field.enabled || !field.visible) return
    var start = Math.min(
      typeof position === "number" ? position : field.selectionStart,
      typeof position === "number" ? position : field.selectionEnd
    )
    var end = Math.max(
      typeof position === "number" ? position : field.selectionStart,
      typeof position === "number" ? position : field.selectionEnd
    )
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
      if (!paste.writable) return
      paste.field.forceActiveFocus()
      paste.start(true, paste.field.positionAt(mouse.x, mouse.y))
    }
  }

  property Controls.Menu editMenu: Controls.Menu {
    Controls.MenuItem {
      text: paste.menu.tr("clipboardCut")
      enabled: paste.writable && paste.field.selectionStart !== paste.field.selectionEnd
      onTriggered: paste.cutSelection()
    }
    Controls.MenuItem {
      text: paste.menu.tr("clipboardCopy")
      enabled: paste.field.selectionStart !== paste.field.selectionEnd
      onTriggered: paste.field.copy()
    }
    Controls.MenuItem {
      text: paste.menu.tr("clipboardPaste")
      enabled: paste.writable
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
          || !field.activeFocus || !field.visible || !field.enabled || !paste.writable) return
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
