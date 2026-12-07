import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import "WebSearch.js" as WebSearch

Controls.ScrollView {
  id: page
  required property var menu
  signal closed()
  contentWidth: availableWidth
  property int editing: -1
  property string errorText: ""
  readonly property color fieldFill: Qt.rgba(
    (menu.background.r * 0.88) + (menu.foreground.r * 0.12),
    (menu.background.g * 0.88) + (menu.foreground.g * 0.12),
    (menu.background.b * 0.88) + (menu.foreground.b * 0.12),
    1
  )
  readonly property color popupFill: Qt.rgba(
    (menu.background.r * 0.92) + (menu.foreground.r * 0.08),
    (menu.background.g * 0.92) + (menu.foreground.g * 0.08),
    (menu.background.b * 0.92) + (menu.foreground.b * 0.08),
    1
  )
  readonly property color fieldBorder: Qt.rgba(menu.foreground.r, menu.foreground.g, menu.foreground.b, 0.14)
  readonly property color accentFill: Qt.rgba(menu.roleColor("cyan").r, menu.roleColor("cyan").g, menu.roleColor("cyan").b, 0.14)
  readonly property color accentBorder: Qt.rgba(menu.roleColor("cyan").r, menu.roleColor("cyan").g, menu.roleColor("cyan").b, 0.4)
  readonly property var services: menu.webServices
  readonly property var enabledServices: services.filter(function(s) { return s.enabled })
  readonly property var browsers: [{id:"", name:menu.tr("webSystemBrowser")}].concat(menu.installedBrowsers)

  function edit(index) {
    editing = index
    var item = services[index]
    picker.currentIndex = index
    nameInput.text = item ? item.name : ""
    aliasInput.text = item ? item.alias : ""
    templateInput.text = item ? item.template : ""
    iconInput.text = item ? item.icon : "⌕"
    enabledBox.checked = item ? item.enabled : true
    errorText = ""
  }
  function apply(rows, index, preferred) {
    menu.saveWebServices(rows)
    var next = rows.find(function(s) { return s.enabled && s.alias === preferred }) ||
               rows.find(function(s) { return s.enabled })
    menu.defaultEngine = next ? next.alias : ""
    edit(index)
  }
  function save() {
    var row = {name:nameInput.text.trim(), alias:aliasInput.text.trim().toLowerCase(),
               template:templateInput.text.trim(), icon:iconInput.text.trim(), enabled:enabledBox.checked}
    var index = editing
    if (!WebSearch.valid(row) || services.some(function(s,i) { return i !== index && s.alias === row.alias })) {
      errorText = menu.tr("webInvalidService")
      return
    }
    var rows = services.slice()
    var preferred = menu.defaultEngine
    if (index < 0) index = rows.length
    if (rows[index] && rows[index].alias === preferred) preferred = row.alias
    rows[index] = row
    apply(rows, index, preferred)
  }
  function move(delta) {
    var rows = services.slice()
    var index = editing + delta
    rows.splice(index, 0, rows.splice(editing, 1)[0])
    apply(rows, index, menu.defaultEngine)
  }
  function enter() { edit(services.length ? 0 : -1); picker.forceActiveFocus() }

  Column {
    width: Math.min(page.availableWidth, Style.space(440))
    x: 0
    spacing: Style.space(8)
    Text { text: page.menu.tr("webDefault"); color: page.menu.foreground }
    Controls.ComboBox {
      id: defaultEngineBox
      width: parent.width
      model: page.enabledServices
      textRole: "name"
      currentIndex: page.enabledServices.findIndex(function(s) { return s.alias === page.menu.defaultEngine })
      onActivated: index => page.menu.defaultEngine = page.enabledServices[index].alias
      palette.text: page.menu.foreground
      background: Rectangle {
        radius: Math.max(6, page.menu.cornerRadius)
        color: page.fieldFill
        border.width: 1
        border.color: page.fieldBorder
      }
      contentItem: Text {
        leftPadding: Style.space(12)
        rightPadding: Style.space(30)
        text: parent.displayText
        color: page.menu.foreground
        font.family: page.menu.fontFamily
        font.pixelSize: Style.font.body
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
      }
      indicator: Text {
        x: parent.width - width - Style.space(10)
        y: (parent.height - height) / 2
        text: "▾"
        color: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.72)
        font.family: page.menu.fontFamily
      }
      popup: Controls.Popup {
        y: defaultEngineBox.height + Style.space(4)
        width: defaultEngineBox.width
        implicitHeight: Math.min(contentItem.implicitHeight, Style.space(320))
        padding: 1
        background: Rectangle {
          radius: Math.max(6, page.menu.cornerRadius)
          color: page.popupFill
          border.width: 1
          border.color: page.fieldBorder
        }
        contentItem: ListView {
          clip: true
          implicitHeight: contentHeight
          model: defaultEngineBox.popup.visible ? defaultEngineBox.delegateModel : null
          currentIndex: defaultEngineBox.highlightedIndex
          Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
        }
      }
      delegate: Controls.ItemDelegate {
        width: defaultEngineBox.width - 2
        text: modelData && defaultEngineBox.textRole ? modelData[defaultEngineBox.textRole] : modelData
        highlighted: defaultEngineBox.highlightedIndex === index
        background: Rectangle {
          color: parent.highlighted ? page.accentFill : "transparent"
        }
        contentItem: Text {
          text: parent.text
          color: page.menu.foreground
          font.family: page.menu.fontFamily
          font.pixelSize: Style.font.body
          leftPadding: Style.space(12)
          rightPadding: Style.space(12)
          verticalAlignment: Text.AlignVCenter
          elide: Text.ElideRight
        }
      }
    }
    Text { text: page.menu.tr("webBrowser"); color: page.menu.foreground }
    Controls.ComboBox {
      id: browserBox
      width: parent.width
      model: page.browsers
      textRole: "name"
      currentIndex: Math.max(0,page.browsers.findIndex(function(b) { return b.id === page.menu.webBrowser }))
      onActivated: index => page.menu.webBrowser = page.browsers[index].id
      palette.text: page.menu.foreground
      background: Rectangle {
        radius: Math.max(6, page.menu.cornerRadius)
        color: page.fieldFill
        border.width: 1
        border.color: page.fieldBorder
      }
      contentItem: Text {
        leftPadding: Style.space(12)
        rightPadding: Style.space(30)
        text: parent.displayText
        color: page.menu.foreground
        font.family: page.menu.fontFamily
        font.pixelSize: Style.font.body
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
      }
      indicator: Text {
        x: parent.width - width - Style.space(10)
        y: (parent.height - height) / 2
        text: "▾"
        color: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.72)
        font.family: page.menu.fontFamily
      }
      popup: Controls.Popup {
        y: browserBox.height + Style.space(4)
        width: browserBox.width
        implicitHeight: Math.min(contentItem.implicitHeight, Style.space(320))
        padding: 1
        background: Rectangle {
          radius: Math.max(6, page.menu.cornerRadius)
          color: page.popupFill
          border.width: 1
          border.color: page.fieldBorder
        }
        contentItem: ListView {
          clip: true
          implicitHeight: contentHeight
          model: browserBox.popup.visible ? browserBox.delegateModel : null
          currentIndex: browserBox.highlightedIndex
          Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
        }
      }
      delegate: Controls.ItemDelegate {
        width: browserBox.width - 2
        text: modelData && browserBox.textRole ? modelData[browserBox.textRole] : modelData
        highlighted: browserBox.highlightedIndex === index
        background: Rectangle {
          color: parent.highlighted ? page.accentFill : "transparent"
        }
        contentItem: Text {
          text: parent.text
          color: page.menu.foreground
          font.family: page.menu.fontFamily
          font.pixelSize: Style.font.body
          leftPadding: Style.space(12)
          rightPadding: Style.space(12)
          verticalAlignment: Text.AlignVCenter
          elide: Text.ElideRight
        }
      }
    }
    Text { text: page.menu.tr("webServices"); color: page.menu.foreground }
    Controls.ComboBox {
      id: picker
      width: parent.width
      model: page.services
      textRole: "name"
      onActivated: index => page.edit(index)
      palette.text: page.menu.foreground
      background: Rectangle {
        radius: Math.max(6, page.menu.cornerRadius)
        color: page.fieldFill
        border.width: 1
        border.color: page.fieldBorder
      }
      contentItem: Text {
        leftPadding: Style.space(12)
        rightPadding: Style.space(30)
        text: parent.displayText
        color: page.menu.foreground
        font.family: page.menu.fontFamily
        font.pixelSize: Style.font.body
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
      }
      indicator: Text {
        x: parent.width - width - Style.space(10)
        y: (parent.height - height) / 2
        text: "▾"
        color: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.72)
        font.family: page.menu.fontFamily
      }
      popup: Controls.Popup {
        y: picker.height + Style.space(4)
        width: picker.width
        implicitHeight: Math.min(contentItem.implicitHeight, Style.space(320))
        padding: 1
        background: Rectangle {
          radius: Math.max(6, page.menu.cornerRadius)
          color: page.popupFill
          border.width: 1
          border.color: page.fieldBorder
        }
        contentItem: ListView {
          clip: true
          implicitHeight: contentHeight
          model: picker.popup.visible ? picker.delegateModel : null
          currentIndex: picker.highlightedIndex
          Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {}
        }
      }
      delegate: Controls.ItemDelegate {
        width: picker.width - 2
        text: modelData && picker.textRole ? modelData[picker.textRole] : modelData
        highlighted: picker.highlightedIndex === index
        background: Rectangle {
          color: parent.highlighted ? page.accentFill : "transparent"
        }
        contentItem: Text {
          text: parent.text
          color: page.menu.foreground
          font.family: page.menu.fontFamily
          font.pixelSize: Style.font.body
          leftPadding: Style.space(12)
          rightPadding: Style.space(12)
          verticalAlignment: Text.AlignVCenter
          elide: Text.ElideRight
        }
      }
    }
    Row {
      spacing: Style.space(4)
      Controls.Button {
        text: "+"
        Accessible.name: page.menu.tr("webAdd")
        enabled: page.services.length < 64
        onClicked: page.edit(-1)
        background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.fieldFill; border.width: 1; border.color: page.fieldBorder }
        contentItem: Text { text: parent.text; color: page.menu.foreground; font.family: page.menu.fontFamily; font.pixelSize: Style.font.body; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
      }
      Controls.Button {
        text: "↑"
        Accessible.name: page.menu.tr("webUp")
        enabled: page.editing > 0
        onClicked: page.move(-1)
        background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.fieldFill; border.width: 1; border.color: page.fieldBorder }
        contentItem: Text { text: parent.text; color: page.menu.foreground; font.family: page.menu.fontFamily; font.pixelSize: Style.font.body; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
      }
      Controls.Button {
        text: "↓"
        Accessible.name: page.menu.tr("webDown")
        enabled: page.editing >= 0 && page.editing + 1 < page.services.length
        onClicked: page.move(1)
        background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.fieldFill; border.width: 1; border.color: page.fieldBorder }
        contentItem: Text { text: parent.text; color: page.menu.foreground; font.family: page.menu.fontFamily; font.pixelSize: Style.font.body; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
      }
      Controls.Button {
        text: page.menu.tr("webRemove")
        enabled: page.editing >= 0
        onClicked: {
          var rows = page.services.slice()
          rows.splice(page.editing, 1)
          page.apply(rows, Math.min(page.editing, rows.length - 1), page.menu.defaultEngine)
        }
        background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.fieldFill; border.width: 1; border.color: page.fieldBorder }
        contentItem: Text { text: parent.text; color: page.menu.foreground; font.family: page.menu.fontFamily; font.pixelSize: Style.font.body; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
      }
    }
    PasteTextField {
      pasteMenu: page.menu
      id: nameInput
      width: parent.width
      maximumLength: 64
      placeholderText: page.menu.tr("webName")
      color: page.menu.foreground
      placeholderTextColor: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.5)
      background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.fieldFill; border.width: 1; border.color: page.fieldBorder }
    }
    PasteTextField {
      pasteMenu: page.menu
      id: aliasInput
      width: parent.width
      maximumLength: 16
      placeholderText: page.menu.tr("webAlias")
      color: page.menu.foreground
      placeholderTextColor: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.5)
      background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.fieldFill; border.width: 1; border.color: page.fieldBorder }
    }
    PasteTextField {
      pasteMenu: page.menu
      id: templateInput
      width: parent.width
      maximumLength: 2048
      placeholderText: "https://example.org/search?q={query}"
      color: page.menu.foreground
      placeholderTextColor: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.5)
      background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.fieldFill; border.width: 1; border.color: page.fieldBorder }
    }
    PasteTextField {
      pasteMenu: page.menu
      id: iconInput
      width: parent.width
      maximumLength: 12
      placeholderText: page.menu.tr("webIcon")
      color: page.menu.foreground
      placeholderTextColor: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.5)
      background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.fieldFill; border.width: 1; border.color: page.fieldBorder }
    }
    Controls.CheckBox {
      id: enabledBox
      text: page.menu.tr("webEnabled")
      palette.text: page.menu.foreground
      indicator: Rectangle {
        implicitWidth: Style.space(16)
        implicitHeight: Style.space(16)
        radius: 3
        color: parent.checked ? page.accentFill : page.fieldFill
        border.width: 1
        border.color: parent.checked ? page.accentBorder : page.fieldBorder
        Text {
          anchors.centerIn: parent
          text: parent.parent.checked ? "✓" : ""
          color: page.menu.foreground
          font.family: page.menu.fontFamily
          font.pixelSize: Math.max(11, Style.font.body - 3)
        }
      }
      contentItem: Text {
        text: parent.text
        color: page.menu.foreground
        font.family: page.menu.fontFamily
        font.pixelSize: Style.font.body
        verticalAlignment: Text.AlignVCenter
        leftPadding: parent.indicator.width + parent.spacing
      }
    }
    Text { width: parent.width; wrapMode: Text.Wrap; text: page.errorText; visible: !!text; color: page.menu.foreground }
    Row {
      spacing: Style.space(6)
      Controls.Button {
        text: page.menu.tr("webSave")
        onClicked: page.save()
        background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.accentFill; border.width: 1; border.color: page.accentBorder }
        contentItem: Text { text: parent.text; color: page.menu.foreground; font.family: page.menu.fontFamily; font.pixelSize: Style.font.body; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
      }
      Controls.Button {
        text: page.menu.tr("settingsBack")
        onClicked: page.closed()
        background: Rectangle { radius: Math.max(6, page.menu.cornerRadius); color: page.fieldFill; border.width: 1; border.color: page.fieldBorder }
        contentItem: Text { text: parent.text; color: page.menu.foreground; font.family: page.menu.fontFamily; font.pixelSize: Style.font.body; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
      }
    }
  }
}
