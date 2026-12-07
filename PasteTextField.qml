import QtQuick
import QtQuick.Controls

TextField {
  id: input
  required property var pasteMenu
  property alias writable: clipboard.writable

  // Keep the underlying Qt control read-only so Qt's accessibility bridge
  // never exposes EditableText.PasteText on the shell thread.
  readOnly: true
  cursorVisible: clipboard.writable && input.activeFocus
  selectByMouse: true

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
