import QtQuick
import QtQuick.Controls as Controls
import qs.Commons

FocusScope {
    id: page
    required property var menu
    signal closed
    property int section: 0
    readonly property var navSections: ["generalTab", "searchTab", "notesTab", "webTab"]
    readonly property int splitGap: Style.space(16)
    readonly property color panelFill: Qt.rgba(menu.foreground.r, menu.foreground.g, menu.foreground.b, 0.06)
    readonly property color panelBorder: Qt.rgba(menu.foreground.r, menu.foreground.g, menu.foreground.b, 0.14)
    readonly property color activeFill: Qt.rgba(menu.roleColor("cyan").r, menu.roleColor("cyan").g, menu.roleColor("cyan").b, 0.16)
    readonly property color activeBorder: Qt.rgba(menu.roleColor("cyan").r, menu.roleColor("cyan").g, menu.roleColor("cyan").b, 0.45)

    function sectionIcon(index) {
        return ["󰒓", "󰍉", "󰎞", "󰖟"][index] || "󰒓"
    }

    function sectionSubtitle(index) {
        var cs = menu.activeLang === "cs"
        return [
            cs ? "Jazyk, zkratky, import" : "Language, shortcuts, import",
            cs ? "Učení, aliasy, řazení" : "Learning, aliases, ranking",
            cs ? "Složky a indexace" : "Folders and indexing",
            cs ? "Vyhledávače a prohlížeč" : "Engines and browser"
        ][index] || ""
    }

    function generalActionIcon(action) {
        if (action === "language") return "󰗊"
        if (action === "font") return "󰛖"
        if (action === "shortcut") return "󰌌"
        if (action === "register") return "󰈹"
        if (action === "import") return "󰋺"
        return "󰒓"
    }

    function enter() {
        section = 0;
        back.forceActiveFocus();
    }
    Keys.onEscapePressed: event => {
        event.accepted = true;
        page.closed();
    }

    Rectangle {
        anchors.fill: parent
        radius: page.menu.cornerRadius
        color: Qt.rgba(page.menu.background.r, page.menu.background.g, page.menu.background.b, 1)
        border.width: 2
        border.color: page.menu.roleColor("cyan")
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }
    }
    Column {
        id: header
        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
            margins: Style.space(22)
        }
        spacing: Style.space(12)
        Item {
            width: parent.width
            height: back.implicitHeight
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(10)

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.menu.tr("settingsTitle")
                    color: page.menu.foreground
                    font.family: page.menu.fontFamily
                    font.pixelSize: Style.font.title
                    font.bold: true
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: page.menu.pluginVersion !== ""
                    text: page.menu.tr("settingsVersion") + " " + page.menu.pluginVersion
                    color: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.55)
                    font.family: page.menu.fontFamily
                    font.pixelSize: Style.font.caption
                }
            }
            Controls.Button {
                id: back
                anchors.right: parent.right
                text: page.menu.tr("settingsBack")
                onClicked: page.closed()
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                background: Rectangle {
                    radius: Math.max(6, page.menu.cornerRadius)
                    color: page.panelFill
                    border.width: 1
                    border.color: page.panelBorder
                }
                contentItem: Text {
                    text: parent.text
                    color: page.menu.foreground
                    font.family: page.menu.fontFamily
                    font.pixelSize: Style.font.body
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
        Rectangle {
            width: parent.width
            height: 1
            color: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.3)
        }
    }
    Item {
        anchors {
            top: header.bottom
            bottom: parent.bottom
            left: parent.left
            right: parent.right
            margins: Style.space(22)
        }

        // Left navigation (Strata-like)
        Column {
            id: nav
            anchors {
                left: parent.left
                top: parent.top
                bottom: parent.bottom
            }
            width: Math.min(parent.width * 0.28, Style.space(220)) - page.splitGap
            spacing: Style.space(8)

            Repeater {
                model: page.navSections
                Rectangle {
                    required property string modelData
                    required property int index

                    width: parent.width - Style.space(8)
                    height: Style.space(56)
                    radius: Math.max(6, page.menu.cornerRadius)
                    color: page.section === index ? page.activeFill : "transparent"
                    border.width: 1
                    border.color: page.section === index ? page.activeBorder : "transparent"

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: Style.space(12)
                        anchors.rightMargin: Style.space(10)
                        spacing: Style.space(10)

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: page.sectionIcon(index)
                            color: page.section === index ? page.menu.roleColor("cyan") : page.menu.foreground
                            font.family: page.menu.fontFamily
                            font.pixelSize: Style.font.body
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - Style.space(44)
                            spacing: 1

                            Text {
                                width: parent.width
                                text: page.menu.tr(modelData)
                                color: page.menu.foreground
                                font.family: page.menu.fontFamily
                                font.pixelSize: Style.font.body
                                font.bold: page.section === index
                                elide: Text.ElideRight
                            }

                            Text {
                                width: parent.width
                                text: page.sectionSubtitle(index)
                                color: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.62)
                                font.family: page.menu.fontFamily
                                font.pixelSize: Math.max(11, Style.font.body - 3)
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            page.section = index;
                            if (index === 3)
                                webSettings.enter();
                        }
                    }
                }
            }
        }

        // Divider between navigation and content
        Rectangle {
            id: navDivider
            width: 1
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: nav.right
            }
            color: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.3)
        }

        Item {
            id: contentHeader
            height: Style.space(38)
            anchors {
                top: parent.top
                left: navDivider.right
                right: parent.right
                leftMargin: page.splitGap
            }

            Text {
                anchors.verticalCenter: parent.verticalCenter
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Style.space(16)
                text: page.menu.tr(page.navSections[page.section])
                color: page.menu.foreground
                font.family: page.menu.fontFamily
                font.pixelSize: Style.font.title
                font.bold: true
                elide: Text.ElideRight
            }
        }

        WebSettings {
            id: webSettings
            anchors {
                left: navDivider.right
                right: parent.right
                top: contentHeader.bottom
                bottom: parent.bottom
                leftMargin: page.splitGap
            }
            visible: page.section === 3
            menu: page.menu
            onClosed: {
                page.section = 0;
                back.forceActiveFocus();
            }
        }
        Controls.ScrollView {
            id: generalScroll
            visible: page.section !== 3
            anchors {
                left: navDivider.right
                right: parent.right
                top: contentHeader.bottom
                bottom: parent.bottom
                leftMargin: page.splitGap
            }
            contentWidth: availableWidth
            clip: true
            Column {
                width: Math.min(generalScroll.availableWidth, Style.space(560))
                spacing: Style.space(10)
                Repeater {
                    model: [
                        {
                            label: page.menu.tr("settingsLanguage") + " · " + page.menu.languagePref.toUpperCase(),
                            action: "language"
                        },
                        {
                            label: page.menu.tr("settingsFont") + " · " + page.menu.menuFontLabel,
                            action: "font"
                        },
                        {
                            label: page.menu.tr("shortcutSetBtnLabel"),
                            action: "shortcut"
                        },
                        {
                            label: page.menu.tr(page.menu.browserHostRegistered ? "browserHostBtnOn" : "browserHostBtn"),
                            action: "register"
                        },
                        {
                            label: page.menu.tr("importBtn"),
                            action: "import"
                        }
                    ]
                    Rectangle {
                        required property var modelData
                        visible: page.section === 0
                        width: parent.width
                        height: Style.space(46)
                        radius: Math.max(6, page.menu.cornerRadius)
                        color: page.panelFill
                        border.width: 1
                        border.color: page.panelBorder

                        Row {
                            anchors.fill: parent
                            anchors.leftMargin: Style.space(12)
                            anchors.rightMargin: Style.space(12)
                            spacing: Style.space(10)

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: page.generalActionIcon(modelData.action)
                                color: page.menu.roleColor("cyan")
                                font.family: page.menu.fontFamily
                                font.pixelSize: Style.font.body
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - Style.space(44)
                                text: modelData.label
                                color: page.menu.foreground
                                font.family: page.menu.fontFamily
                                font.pixelSize: Style.font.body
                                elide: Text.ElideRight
                            }
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.action === "language")
                                    page.menu.cycleLanguage();
                                else if (modelData.action === "font")
                                    page.menu.cycleMenuFont();
                                else if (modelData.action === "register")
                                    page.menu.toggleBrowserHost();
                                else {
                                    page.closed();
                                    if (modelData.action === "shortcut")
                                        page.menu.openShortcutModal();
                                    else
                                        page.menu.openImportBookmarksModal();
                                }
                            }
                        }
                    }
                }
                Column {
                    width: parent.width
                    spacing: Style.space(8)
                    visible: page.section === 1
                    Controls.CheckBox {
                        text: page.menu.tr("fuzzySearch")
                        checked: page.menu.fuzzySearch
                        onToggled: page.menu.fuzzySearch = checked
                        palette.text: page.menu.foreground
                        indicator: Rectangle {
                            implicitWidth: Style.space(16)
                            implicitHeight: Style.space(16)
                            radius: 3
                            color: parent.checked ? page.activeFill : page.panelFill
                            border.width: 1
                            border.color: parent.checked ? page.activeBorder : page.panelBorder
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
                    Controls.CheckBox {
                        text: page.menu.tr("adaptiveSearch")
                        checked: page.menu.adaptiveSearch
                        onToggled: page.menu.adaptiveSearch = checked
                        palette.text: page.menu.foreground
                        indicator: Rectangle {
                            implicitWidth: Style.space(16)
                            implicitHeight: Style.space(16)
                            radius: 3
                            color: parent.checked ? page.activeFill : page.panelFill
                            border.width: 1
                            border.color: parent.checked ? page.activeBorder : page.panelBorder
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
                    Controls.Button {
                        text: page.menu.tr("clearLearning")
                        onClicked: page.menu.clearLearning()
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        background: Rectangle {
                            radius: Math.max(6, page.menu.cornerRadius)
                            color: page.panelFill
                            border.width: 1
                            border.color: page.panelBorder
                        }
                        contentItem: Text {
                            text: parent.text
                            color: page.menu.foreground
                            font.family: page.menu.fontFamily
                            font.pixelSize: Style.font.body
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    Controls.CheckBox {
                        text: page.menu.tr("recentWeight")
                        checked: page.menu.recentWeight
                        onToggled: page.menu.recentWeight = checked
                        palette.text: page.menu.foreground
                        indicator: Rectangle {
                            implicitWidth: Style.space(16)
                            implicitHeight: Style.space(16)
                            radius: 3
                            color: parent.checked ? page.activeFill : page.panelFill
                            border.width: 1
                            border.color: parent.checked ? page.activeBorder : page.panelBorder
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
                    Controls.ComboBox {
                        id: target
                        width: parent.width
                        model: page.visible && page.section === 1 ? page.menu.aliasTargets() : []
                        textRole: "label"
                        valueRole: "key"
                        Accessible.name: page.menu.tr("aliasTarget")
                        palette.text: page.menu.foreground
                        background: Rectangle {
                            radius: Math.max(6, page.menu.cornerRadius)
                            color: page.panelFill
                            border.width: 1
                            border.color: page.panelBorder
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
                    }
                    PasteTextField {
                      pasteMenu: page.menu
                        id: aliasInput
                        width: parent.width
                        maximumLength: 80
                        placeholderText: page.menu.tr("aliasHint")
                        text: page.menu.searchAliases["@" + target.currentValue] || ""
                        onAccepted: page.menu.saveSearchAlias(target.currentValue, text)
                        color: page.menu.foreground
                        placeholderTextColor: Qt.rgba(page.menu.foreground.r, page.menu.foreground.g, page.menu.foreground.b, 0.5)
                        background: Rectangle {
                            radius: Math.max(6, page.menu.cornerRadius)
                            color: page.panelFill
                            border.width: 1
                            border.color: page.panelBorder
                        }
                    }
                    Controls.Button {
                        text: page.menu.tr("aliasSave")
                        enabled: !!target.currentValue
                        onClicked: page.menu.saveSearchAlias(target.currentValue, aliasInput.text)
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        background: Rectangle {
                            radius: Math.max(6, page.menu.cornerRadius)
                            color: page.activeFill
                            border.width: 1
                            border.color: page.activeBorder
                        }
                        contentItem: Text {
                            text: parent.text
                            color: page.menu.foreground
                            font.family: page.menu.fontFamily
                            font.pixelSize: Style.font.body
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
                Column {
                    width: parent.width
                    spacing: Style.space(8)
                    visible: page.section === 2
                    Controls.Button {
                        text: page.menu.tr("notesFoldersTitle")
                        onClicked: {
                            page.closed();
                            page.menu.openNoteFoldersModal();
                        }
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        background: Rectangle {
                            radius: Math.max(6, page.menu.cornerRadius)
                            color: page.panelFill
                            border.width: 1
                            border.color: page.panelBorder
                        }
                        contentItem: Text {
                            text: parent.text
                            color: page.menu.foreground
                            font.family: page.menu.fontFamily
                            font.pixelSize: Style.font.body
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                    Controls.CheckBox {
                        text: page.menu.tr("indexEnable")
                        checked: page.menu.indexNotes
                        onToggled: page.menu.indexNotes = checked
                        palette.text: page.menu.foreground
                        indicator: Rectangle {
                            implicitWidth: Style.space(16)
                            implicitHeight: Style.space(16)
                            radius: 3
                            color: parent.checked ? page.activeFill : page.panelFill
                            border.width: 1
                            border.color: parent.checked ? page.activeBorder : page.panelBorder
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
                    Text {
                        width: parent.width
                        wrapMode: Text.Wrap
                        text: page.menu.tr("indexPrivacy")
                        color: page.menu.foreground
                    }
                    Text {
                        text: page.menu.tr(page.menu.indexState)
                        color: page.menu.foreground
                    }
                    Row {
                        spacing: Style.space(8)
                        Controls.Button {
                            text: page.menu.tr("indexRebuild")
                            enabled: page.menu.indexNotes
                            leftPadding: Style.space(12)
                            rightPadding: Style.space(12)
                            onClicked: page.menu.rebuildIndex()
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            background: Rectangle {
                                radius: Math.max(6, page.menu.cornerRadius)
                                color: page.panelFill
                                border.width: 1
                                border.color: page.panelBorder
                            }
                            contentItem: Text {
                                text: parent.text
                                color: page.menu.foreground
                                font.family: page.menu.fontFamily
                                font.pixelSize: Style.font.body
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                        Controls.Button {
                            text: page.menu.tr("indexRemove")
                            leftPadding: Style.space(12)
                            rightPadding: Style.space(12)
                            onClicked: page.menu.removeIndex()
                            HoverHandler { cursorShape: Qt.PointingHandCursor }
                            background: Rectangle {
                                radius: Math.max(6, page.menu.cornerRadius)
                                color: page.panelFill
                                border.width: 1
                                border.color: page.panelBorder
                            }
                            contentItem: Text {
                                text: parent.text
                                color: page.menu.foreground
                                font.family: page.menu.fontFamily
                                font.pixelSize: Style.font.body
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }
            }
        }
    }
}
