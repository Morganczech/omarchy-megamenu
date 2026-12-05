import QtQuick
import Quickshell
import qs.Commons
import qs.Ui

BarWidget {
  id: root

  moduleName: "gruut.megamenu"

  // Omarchy 4.5 / 4.6+: render cleanly on left/right (vertical) bars.
  // root.vertical, root.barSize, and root.fixedEdge are provided by qs.Ui.BarWidget.
  readonly property int faceSize: root.barSize > 0 ? root.barSize : Style.bar.iconSlot
  readonly property string edge: root.fixedEdge
  implicitWidth: root.vertical ? root.faceSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.faceSize

  readonly property string iconGlyph: String(setting("icon", "󰀻"))
  readonly property string languageSetting: String(setting("language", "auto"))

  function toggleMegamenu() {
    var payload = JSON.stringify({ language: root.languageSetting })
    Quickshell.execDetached(["omarchy-shell", "shell", "toggle", "gruut.megamenu", payload])
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.iconGlyph
    tooltipText: "Omarchy Megamenu"
    onPressed: root.toggleMegamenu()
  }
}
