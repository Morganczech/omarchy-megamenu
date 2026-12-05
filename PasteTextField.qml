import QtQuick
import QtQuick.Controls

TextField {
  id: input
  required property var pasteMenu

  ClipboardPaste {
    id: clipboard
    field: input
    menu: input.pasteMenu
    limit: Math.min(8192, input.maximumLength)
  }
  ContextMenu.menu: clipboard.editMenu
  Keys.onShortcutOverride: function(event) { clipboard.override(event) }
  Keys.onPressed: function(event) { clipboard.handle(event) }
}
