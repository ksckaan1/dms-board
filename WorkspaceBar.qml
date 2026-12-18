import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.Widgets
import qs.Services

Item {
    id: root

    property var pluginApi: null
    property bool panelVisible: true
    readonly property var main: pluginApi?.mainInstance || null
    property bool menuOpen: false
    property string editingId: ""
    property string editingName: ""
    property string confirmDeleteId: ""
    property var workspaces: main?.workspaces || []
    property string currentId: main?.currentWorkspaceId || "ws_default"
    readonly property var currentWorkspace: (workspaces || []).find(w => w.id === currentId) || ({
            id: currentId,
            name: "Default"
        })

    width: 190
    height: 40

    onPanelVisibleChanged: {
        if (!panelVisible) {
            menuOpen = false;
            editingId = "";
            editingName = "";
            confirmDeleteId = "";
        }
    }

    function addFromInput() {
        const name = newNameInput.text.trim();
        if (name.length === 0)
            return;
        root.main?.addWorkspace(name);
        newNameInput.text = "";
        root.editingId = "";
        root.confirmDeleteId = "";
        root.menuOpen = false;
    }

    function commitEdit() {
        if (root.editingId === "")
            return;
        root.main?.renameWorkspace(root.editingId, root.editingName);
        root.editingId = "";
        root.editingName = "";
    }

    function selectWorkspace(id) {
        root.main?.selectWorkspace(id);
        root.menuOpen = false;
        root.editingId = "";
        root.editingName = "";
        root.confirmDeleteId = "";
    }

    Timer {
        id: deleteConfirmTimer
        interval: 2500
        repeat: false
        onTriggered: root.confirmDeleteId = ""
    }

    // Current workspace pill
    Rectangle {
        anchors.fill: parent
        radius: Theme.cornerRadius
        color: Theme.surfaceContainer
        border.color: Theme.surfaceVariantText
        border.width: 1

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 8
            spacing: 6

            DankIcon {
                name: "workspaces"
                size: 16
                color: Theme.surfaceVariantText
            }

            StyledText {
                Layout.fillWidth: true
                text: root.currentWorkspace.name || "Workspace"
                font.pixelSize: Theme.fontSizeMedium
                font.bold: true
                color: Theme.surfaceText
                elide: Text.ElideRight
            }

            DankIcon {
                name: root.menuOpen ? "expand_less" : "expand_more"
                size: 18
                color: Theme.surfaceVariantText
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.menuOpen = !root.menuOpen;
                if (!root.menuOpen) {
                    root.editingId = "";
                    root.editingName = "";
                    root.confirmDeleteId = "";
                }
            }
        }
    }

    // Workspace dropdown menu
    Rectangle {
        id: menu
        visible: root.menuOpen
        anchors.top: parent.bottom
        anchors.topMargin: 6
        width: 280
        height: menuColumn.implicitHeight + 24
        z: 100
        radius: Theme.cornerRadius
        color: Theme.surfaceContainerHigh
        border.color: Theme.outline
        border.width: 1
        clip: true

        // Consume clicks on empty menu area so the panel does not close
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            onClicked: {}
        }

        ColumnLayout {
            id: menuColumn
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            StyledText {
                text: "Workspaces"
                font.pixelSize: Theme.fontSizeSmall
                font.bold: true
                color: Theme.surfaceVariantText
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 34
                    radius: Theme.cornerRadius / 2
                    color: Theme.surfaceContainer
                    border.width: 1
                    border.color: newNameInput.activeFocus ? Theme.primary : Theme.outline

                    TextInput {
                        id: newNameInput
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: TextInput.AlignVCenter
                        color: Theme.surfaceText
                        font.pixelSize: Theme.fontSizeSmall
                        selectByMouse: true
                        clip: true
                        onAccepted: root.addFromInput()
                        Keys.onEscapePressed: text = ""

                        Text {
                            anchors.fill: parent
                            verticalAlignment: Text.AlignVCenter
                            text: "New workspace"
                            color: Theme.surfaceVariantText
                            font: parent.font
                            visible: parent.text.length === 0
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.NoButton
                            hoverEnabled: true
                            cursorShape: Qt.IBeamCursor
                        }
                    }
                }

                DankActionButton {
                    width: 28
                    height: 28
                    buttonSize: 28
                    iconSize: 18
                    iconName: "add"
                    tooltipText: "Add workspace"
                    enabled: newNameInput.text.trim().length > 0
                    backgroundColor: Theme.primary
                    iconColor: Theme.onPrimary
                    onClicked: root.addFromInput()
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.outlineVariant
                opacity: 0.5
            }

            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(listColumn.implicitHeight, 220)
                contentHeight: listColumn.implicitHeight
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    width: 6
                    minimumSize: 0.1
                }

                Column {
                    id: listColumn
                    width: parent.width - 8
                    spacing: 2

                    Repeater {
                        model: root.workspaces

                        delegate: Rectangle {
                            id: wsRow
                            property var ws: modelData
                            property bool isEditing: root.editingId === ws.id
                            width: listColumn.width
                            height: 36
                            radius: 8
                            color: ws.id === root.currentId ? Theme.withAlpha(Theme.primary, 0.16) : "transparent"

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 2
                                spacing: 2

                                TextInput {
                                    visible: wsRow.isEditing
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 28
                                    text: wsRow.isEditing ? root.editingName : (wsRow.ws.name || "")
                                    color: Theme.surfaceText
                                    font.pixelSize: Theme.fontSizeSmall
                                    selectByMouse: true
                                    clip: true
                                    verticalAlignment: TextInput.AlignVCenter
                                    onTextChanged: {
                                        if (wsRow.isEditing && text !== root.editingName)
                                            root.editingName = text;
                                    }
                                    onAccepted: root.commitEdit()
                                    Keys.onEscapePressed: {
                                        root.editingId = "";
                                        root.editingName = "";
                                    }
                                    onVisibleChanged: {
                                        if (visible)
                                            Qt.callLater(() => forceActiveFocus());
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        acceptedButtons: Qt.NoButton
                                        hoverEnabled: true
                                        cursorShape: Qt.IBeamCursor
                                    }
                                }

                                StyledText {
                                    visible: !wsRow.isEditing
                                    Layout.fillWidth: true
                                    text: wsRow.ws.name || "Workspace"
                                    font.pixelSize: Theme.fontSizeSmall
                                    font.bold: wsRow.ws.id === root.currentId
                                    color: Theme.surfaceText
                                    elide: Text.ElideRight

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.selectWorkspace(wsRow.ws.id)
                                    }
                                }

                                DankActionButton {
                                    visible: wsRow.isEditing
                                    width: 26
                                    height: 26
                                    buttonSize: 26
                                    iconSize: 16
                                    iconName: "check"
                                    tooltipText: "Save"
                                    backgroundColor: Theme.primary
                                    iconColor: Theme.onPrimary
                                    onClicked: root.commitEdit()
                                }

                                DankActionButton {
                                    visible: !wsRow.isEditing
                                    width: 26
                                    height: 26
                                    buttonSize: 26
                                    iconSize: 16
                                    iconName: "edit"
                                    tooltipText: "Rename"
                                    backgroundColor: "transparent"
                                    iconColor: Theme.surfaceVariantText
                                    onClicked: {
                                        root.editingId = wsRow.ws.id;
                                        root.editingName = wsRow.ws.name || "";
                                        root.confirmDeleteId = "";
                                    }
                                }

                                DankActionButton {
                                    visible: !wsRow.isEditing
                                    width: 26
                                    height: 26
                                    buttonSize: 26
                                    iconSize: 16
                                    iconName: root.confirmDeleteId === wsRow.ws.id ? "check" : "delete"
                                    tooltipText: root.confirmDeleteId === wsRow.ws.id ? "Click again to delete workspace" : "Delete workspace"
                                    enabled: (root.workspaces || []).length > 1
                                    backgroundColor: "transparent"
                                    iconColor: root.confirmDeleteId === wsRow.ws.id ? Theme.error : Theme.surfaceVariantText
                                    onClicked: {
                                        if ((root.workspaces || []).length <= 1)
                                            return;
                                        if (root.confirmDeleteId === wsRow.ws.id) {
                                            root.confirmDeleteId = "";
                                            root.main?.deleteWorkspace(wsRow.ws.id);
                                        } else {
                                            root.confirmDeleteId = wsRow.ws.id;
                                            deleteConfirmTimer.restart();
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
