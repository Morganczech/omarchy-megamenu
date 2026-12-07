import QtQuick
import QtQuick.Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Item {
  id: pane

  required property var menu
  property var notesModel: []
  property var categories: []
  property string filter: "all"
  property string draftText: ""
  property bool editorFocused: false
  property bool readOnly: false
  property string readOnlyMessage: ""
  property string currentPath: ""
  property string foldersLabel: ""
  property string omawriteLabel: ""
  property color foreground: "#dddddd"
  property string fontFamily: ""
  property var roleColorFor: null
  property Item searchField: null
  property var relayKey: null

  signal noteChosen(string path)
  signal pinRequested(string path)
  signal draftEdited(string text)
  signal saveRequested()
  signal foldersRequested()
  signal omawriteRequested()
  signal noteMenuRequested(string path, real x, real y)

  function focusEditor() {
    editor.forceActiveFocus()
  }

  function editorText() {
    return editor.text
  }

  function accentFor(note) {
    var role = note && note.colorRole ? String(note.colorRole) : ""
    if (!role && note) {
      var cats = pane.categories || []
      for (var i = 0; i < cats.length; i++) {
        if (cats[i] && cats[i].id === note.categoryId && cats[i].colorRole) {
          role = String(cats[i].colorRole)
          break
        }
      }
    }
    if (!role) role = "yellow"
    if (pane.roleColorFor) return pane.roleColorFor(role)
    return "#d6b25e"
  }

  readonly property var visibleNotes: {
    var src = pane.notesModel || []
    var list = []
    var filterId = String(pane.filter || "all")
    for (var i = 0; i < src.length; i++) {
      var note = src[i]
      if (!note) continue
      if (filterId && filterId !== "all" && filterId !== "favorites" && String(note.categoryId || "") !== filterId) continue
      list.push(note)
    }
    return list
  }

  onDraftTextChanged: {
    if (editor.text === pane.draftText) return
    pane.applyingDraft = true
    editor.text = pane.draftText
    pane.applyingDraft = false
    if (pane.findOpen) pane.rebuildFindMatches()
  }

  property bool applyingDraft: false
  property bool findOpen: false
  property string findQuery: ""
  property var findMatches: []
  property int findIndex: -1

  function tr(key) {
    // Megamenu injects tr via property when available; fall back to English keys used as labels.
    if (pane.roleColorFor && pane.searchField && pane.searchField.parent) {
      // Prefer menu.tr if exposed later; labels come from Megamenu binding below.
    }
    return pane.labels && pane.labels[key] ? pane.labels[key] : key
  }

  property var labels: ({})

  function rebuildFindMatches() {
    var q = String(pane.findQuery || "")
    var matches = []
    if (q.length > 0) {
      var hay = String(editor.text || "")
      var hayLower = hay.toLowerCase()
      var needle = q.toLowerCase()
      var from = 0
      while (from <= hayLower.length) {
        var at = hayLower.indexOf(needle, from)
        if (at < 0) break
        matches.push(at)
        from = at + Math.max(1, needle.length)
      }
    }
    pane.findMatches = matches
    if (matches.length === 0) {
      pane.findIndex = -1
      return
    }
    if (pane.findIndex < 0 || pane.findIndex >= matches.length)
      pane.findIndex = 0
  }

  function revealFindMatch(index) {
    var matches = pane.findMatches || []
    if (!matches.length) return
    var i = ((index % matches.length) + matches.length) % matches.length
    pane.findIndex = i
    var start = matches[i]
    var end = start + String(pane.findQuery || "").length
    editor.select(start, end)
    editor.cursorPosition = end
    // Keep selection visible after cursor move in some Qt builds.
    editor.select(start, end)
  }

  function findNext() {
    pane.rebuildFindMatches()
    if (!pane.findMatches.length) return
    pane.revealFindMatch(pane.findIndex < 0 ? 0 : pane.findIndex + 1)
  }

  function findPrev() {
    pane.rebuildFindMatches()
    if (!pane.findMatches.length) return
    pane.revealFindMatch(pane.findIndex < 0 ? pane.findMatches.length - 1 : pane.findIndex - 1)
  }

  function openFind() {
    pane.findOpen = true
    pane.rebuildFindMatches()
    Qt.callLater(function () { findInput.forceActiveFocus(); findInput.selectAll() })
  }

  function closeFind() {
    pane.findOpen = false
    pane.findQuery = ""
    pane.findMatches = []
    pane.findIndex = -1
    editor.forceActiveFocus()
  }

  Row {
    anchors.fill: parent
    spacing: Style.space(12)

    Rectangle {
      id: listColumn
      width: Style.space(320)
      height: parent.height
      radius: Style.cornerRadius > 0 ? Math.max(6, Style.cornerRadius) : 6
      color: Util.alpha(pane.foreground, 0.025)
      border.width: 1
      border.color: Util.alpha(pane.foreground, 0.14)
      clip: true

      Item {
        id: listHeader
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: Style.space(10)
        anchors.leftMargin: Style.space(12)
        anchors.rightMargin: Style.space(12)
        height: Math.max(foldersButton.implicitHeight, Style.space(28))

        Button {
          id: foldersButton
          anchors.right: parent.right
          anchors.verticalCenter: parent.verticalCenter
          text: pane.foldersLabel
          bordered: true
          onClicked: pane.foldersRequested()
        }
      }

      ListView {
        id: noteList
        anchors.top: listHeader.bottom
        anchors.topMargin: Style.space(8)
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: Style.space(8)
        anchors.rightMargin: Style.space(8)
        anchors.bottomMargin: Style.space(8)
        clip: true
        spacing: Style.space(6)
        boundsBehavior: Flickable.StopAtBounds
        model: pane.visibleNotes

        delegate: Rectangle {
          id: noteRow
          required property var modelData
          readonly property color rowAccent: pane.accentFor(modelData)
          readonly property bool selected: String(modelData.path || "") === String(pane.currentPath || "")
          readonly property bool pinned: (Number(modelData.pinOrder) || 0) > 0
          width: noteList.width
          height: Style.space(46)
          radius: 5
          color: (noteMouse.containsMouse || selected)
            ? Util.alpha(rowAccent, 0.16)
            : Util.alpha(pane.foreground, 0.03)
          border.width: 1
          border.color: (noteMouse.containsMouse || selected)
            ? rowAccent
            : Util.alpha(pane.foreground, 0.1)

          Rectangle {
            width: Style.space(4)
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.leftMargin: Style.space(4)
            anchors.topMargin: Style.space(8)
            anchors.bottomMargin: Style.space(8)
            radius: width / 2
            color: noteRow.rowAccent
          }

          Row {
            anchors.fill: parent
            anchors.leftMargin: Style.space(16)
            anchors.rightMargin: pinButton.width + Style.space(8)
            spacing: Style.space(8)

            Text {
              width: parent.width - (noteBadge.visible ? noteBadge.width + Style.space(8) : 0)
              anchors.verticalCenter: parent.verticalCenter
              elide: Text.ElideRight
              textFormat: Text.PlainText
              text: modelData.title || ""
              color: (noteMouse.containsMouse || noteRow.selected) ? noteRow.rowAccent : pane.foreground
              font.family: pane.fontFamily
              font.pixelSize: Style.font.bodySmall
              font.bold: true
            }

            Rectangle {
              id: noteBadge
              visible: String(modelData.badgeText || "").length > 0
              height: Style.space(16)
              width: noteBadgeText.implicitWidth + Style.space(8)
              radius: 3
              color: Util.alpha(noteRow.rowAccent, 0.2)
              anchors.verticalCenter: parent.verticalCenter

              Text {
                id: noteBadgeText
                anchors.centerIn: parent
                textFormat: Text.PlainText
                text: String(modelData.badgeText || "")
                color: noteRow.rowAccent
                font.family: pane.fontFamily
                font.pixelSize: Style.font.caption - 2
                font.bold: true
              }
            }
          }

          MouseArea {
            id: noteMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: function (mouse) {
              if (mouse.button === Qt.RightButton) {
                var pos = noteMouse.mapToItem(pane, mouse.x, mouse.y)
                pane.noteMenuRequested(String(modelData.path || ""), pos.x, pos.y)
                return
              }
              pane.noteChosen(String(modelData.path || ""))
            }
          }

          MouseArea {
            id: pinButton
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: Style.space(8)
            width: Style.space(22)
            height: Style.space(22)
            z: 2
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: pane.pinRequested(String(modelData.path || ""))

            Text {
              anchors.centerIn: parent
              text: "󰐃"
              color: noteRow.pinned
                ? noteRow.rowAccent
                : (pinButton.containsMouse ? pane.foreground : Commons.Color.muted)
              font.family: pane.fontFamily
              font.pixelSize: Style.font.body
            }
          }
        }
      }
    }

    Rectangle {
      id: editorPane
      width: parent.width - listColumn.width - parent.spacing
      height: parent.height
      radius: Style.cornerRadius > 0 ? Math.max(6, Style.cornerRadius) : 6
      color: Util.alpha(pane.foreground, 0.025)
      border.width: 1
      border.color: editor.activeFocus
        ? (pane.roleColorFor ? pane.roleColorFor("green") : pane.foreground)
        : Util.alpha(pane.foreground, 0.14)
      clip: true

      Button {
        id: omawriteButton
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(8)
        z: 3
        visible: String(pane.draftText || "").trim().length > 0 || String(pane.currentPath || "").length > 0
        text: pane.omawriteLabel
        bordered: true
        onClicked: pane.omawriteRequested()
      }

      Rectangle {
        id: findBar
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Style.space(8)
        anchors.rightMargin: omawriteButton.visible ? omawriteButton.width + Style.space(16) : Style.space(8)
        height: pane.findOpen ? Style.space(34) : 0
        visible: pane.findOpen
        radius: Style.cornerRadius > 0 ? Math.max(4, Style.cornerRadius - 2) : 4
        color: Util.alpha(pane.foreground, 0.06)
        border.width: 1
        border.color: Util.alpha(pane.foreground, 0.18)
        z: 2
        clip: true

        Row {
          anchors.fill: parent
          anchors.leftMargin: Style.space(8)
          anchors.rightMargin: Style.space(6)
          spacing: Style.space(6)

          TextField {
            id: findInput
            readOnly: true
            cursorVisible: findInput.activeFocus
            selectByMouse: true
            ClipboardPaste {
              id: findInputClipboard
              field: findInput
              menu: pane.menu
              limit: Math.min(8192, findInput.maximumLength)
            }
            ContextMenu.menu: findInputClipboard.editMenu
            Keys.onShortcutOverride: function (event) { findInputClipboard.override(event) }
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(Style.space(140), parent.width - Style.space(210))
            height: Style.space(26)
            placeholderText: pane.tr("noteFindPlaceholder")
            text: pane.findQuery
            font.family: pane.fontFamily
            font.pixelSize: Style.font.caption
            onTextChanged: {
              if (pane.findQuery === text) {
                pane.rebuildFindMatches()
                if (pane.findMatches.length) pane.revealFindMatch(0)
                return
              }
              pane.findQuery = text
              pane.rebuildFindMatches()
              if (pane.findMatches.length) pane.revealFindMatch(0)
            }
            Keys.onPressed: function (event) {
              if (findInputClipboard.handleShortcut(event)) return
              var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
              if (event.key === Qt.Key_Escape) {
                pane.closeFind()
                event.accepted = true
                return
              }
              if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_F3) {
                if (event.modifiers & Qt.ShiftModifier) pane.findPrev()
                else pane.findNext()
                event.accepted = true
                return
              }
              if (ctrl && event.key === Qt.Key_G) {
                if (event.modifiers & Qt.ShiftModifier) pane.findPrev()
                else pane.findNext()
                event.accepted = true
                return
              }
              findInputClipboard.handleEdit(event)
            }
          }

          Text {
            anchors.verticalCenter: parent.verticalCenter
            width: Style.space(64)
            horizontalAlignment: Text.AlignHCenter
            text: {
              if (!String(pane.findQuery || "").length) return ""
              if (!pane.findMatches.length) return pane.tr("noteFindNone")
              return pane.tr("noteFindCount").replace("%1", String(pane.findIndex + 1)).replace("%2", String(pane.findMatches.length))
            }
            color: Commons.Color.muted
            font.family: pane.fontFamily
            font.pixelSize: Style.font.caption
            elide: Text.ElideRight
          }

          Button {
            anchors.verticalCenter: parent.verticalCenter
            height: Style.space(26)
            verticalPadding: Style.space(2)
            text: "󰒮"
            tooltipText: pane.tr("noteFindPrev")
            bordered: true
            onClicked: pane.findPrev()
          }

          Button {
            anchors.verticalCenter: parent.verticalCenter
            height: Style.space(26)
            verticalPadding: Style.space(2)
            text: "󰒭"
            tooltipText: pane.tr("noteFindNext")
            bordered: true
            onClicked: pane.findNext()
          }

          Button {
            anchors.verticalCenter: parent.verticalCenter
            height: Style.space(26)
            verticalPadding: Style.space(2)
            text: "✕"
            bordered: true
            onClicked: pane.closeFind()
          }
        }
      }

      ScrollView {
        id: editorScroll
        anchors.fill: parent
        anchors.margins: Style.space(8)
        anchors.topMargin: {
          var top = Style.space(8)
          if (omawriteButton.visible) top = Math.max(top, omawriteButton.height + Style.space(12))
          if (pane.findOpen) top = Math.max(top, findBar.height + Style.space(16))
          return top
        }

        TextArea {
          id: editor
          ClipboardPaste {
            id: editorClipboard
            field: editor
            menu: pane.menu
            limit: 1048576
            revision: pane.menu.noteDraftToken
            writable: !pane.readOnly
            multiline: true
          }
          ContextMenu.menu: editorClipboard.editMenu
          width: Math.max(0, editorScroll.availableWidth)
          wrapMode: TextArea.Wrap
          selectByMouse: true
          selectByKeyboard: true
          // Keep Qt's underlying control read-only so EditableText.PasteText
          // cannot bypass the bounded helper on the shell thread.
          readOnly: true
          cursorVisible: !pane.readOnly && editor.activeFocus
          color: pane.foreground
          placeholderText: pane.readOnlyMessage
          placeholderTextColor: Commons.Color.muted
          selectionColor: pane.roleColorFor ? Util.alpha(pane.roleColorFor("green"), 0.35) : Util.alpha(pane.foreground, 0.25)
          selectedTextColor: pane.foreground
          font.family: pane.fontFamily
          font.pixelSize: Style.font.body
          background: Rectangle { color: "transparent" }
          textFormat: TextEdit.PlainText
          leftPadding: Style.space(8)
          rightPadding: Style.space(8)
          topPadding: Style.space(8)
          bottomPadding: Style.space(8)

          onTextChanged: {
            if (pane.applyingDraft) return
            if (editor.text === pane.draftText) return
            pane.draftEdited(editor.text)
          }

          onActiveFocusChanged: pane.editorFocused = activeFocus

          Keys.priority: Keys.BeforeItem
          Keys.onEscapePressed: function (event) {
            if (pane.findOpen) {
              pane.closeFind()
              event.accepted = true
              return
            }
            pane.editorFocused = false
            event.accepted = true
            Qt.callLater(function () {
              if (pane.searchField) pane.searchField.forceActiveFocus()
            })
          }
          // TextArea swallows Ctrl+S / Ctrl+F unless the shortcut override is accepted first.
          Keys.onShortcutOverride: function (event) {
            editorClipboard.override(event)
            if (event.accepted) return
            var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
            var meta = (event.modifiers & Qt.MetaModifier) !== 0
            var alt = (event.modifiers & Qt.AltModifier) !== 0
            if (ctrl && (event.key === Qt.Key_S || event.key === Qt.Key_F || event.key === Qt.Key_G)) {
              event.accepted = true
              return
            }
            if (event.key === Qt.Key_F3) {
              event.accepted = true
              return
            }
            if (!alt && event.key === Qt.Key_N && ((ctrl && !meta) || (meta && !ctrl))) {
              event.accepted = true
            }
          }
          Keys.onPressed: function (event) {
            if (editorClipboard.handleShortcut(event)) return
            var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
            var meta = (event.modifiers & Qt.MetaModifier) !== 0
            var alt = (event.modifiers & Qt.AltModifier) !== 0
            if (ctrl && event.key === Qt.Key_S) {
              pane.saveRequested()
              event.accepted = true
              return
            }
            if (ctrl && event.key === Qt.Key_F) {
              pane.openFind()
              event.accepted = true
              return
            }
            if (event.key === Qt.Key_F3 || (ctrl && event.key === Qt.Key_G)) {
              if (!pane.findOpen) pane.openFind()
              else if (event.modifiers & Qt.ShiftModifier) pane.findPrev()
              else pane.findNext()
              event.accepted = true
              return
            }
            if (!alt && event.key === Qt.Key_N && ((ctrl && !meta) || (meta && !ctrl))) {
              if (pane.relayKey) pane.relayKey(event)
              event.accepted = true
              return
            }
            editorClipboard.handleEdit(event)
          }
        }
      }
    }
  }
}
