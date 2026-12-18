import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.Common
import qs.Widgets
import qs.Services

Item {
    id: root

    property var pluginApi: null
    property var screen: null
    readonly property var main: pluginApi?.mainInstance || null
    property var columns: main?.kanbanColumns || []
    property int revision: main?.kanbanRevision || 0

    property bool addingColumn: false

    // Card drag state
    property string dragItemId: ""
    property var dragItemData: null
    property real dragX: 0
    property real dragY: 0
    property string hoverColumnId: ""
    property int dropIndex: -1

    // Column drag state
    property string dragColumnId: ""
    property string dragColumnTitle: ""
    property int columnDropIndex: -1

    function requestClose() {
        const closeOnOutside = root.pluginApi?.pluginSettings?.closeOnOutsideClick ?? true;
        if (closeOnOutside && !root.dragItemId && !root.dragColumnId && root.pluginApi && root.screen) {
            root.pluginApi.closePanel(root.screen);
        }
    }

    // Background MouseArea - closes panel when clicking empty area
    MouseArea {
        anchors.fill: parent
        z: 0
        acceptedButtons: Qt.LeftButton
        onClicked: root.requestClose()
    }

    function commitNewColumn() {
        const name = newColumnInput.text.trim();
        if (name.length > 0)
            root.main?.addKanbanColumn(name);
        newColumnInput.text = "";
        root.addingColumn = false;
    }

    function setItemTitle(itemId, text) {
        root.main?.updateKanbanItem(itemId, {
            title: String(text || "")
        });
    }

    function setItemDescription(itemId, text) {
        root.main?.updateKanbanItem(itemId, {
            description: String(text || "")
        });
    }

    // ── Card drag ─────────────────────────────────────────────────────────────

    function startDrag(itemId, x, y) {
        const found = root.main ? root.main.findKanbanItem(itemId) : null;
        if (!found)
            return;
        root.dragItemId = itemId;
        root.dragItemData = found.item;
        root.dragX = x;
        root.dragY = y;
        root.updateDrag(x, y);
    }

    function updateDrag(x, y) {
        root.dragX = x;
        root.dragY = y;
        let hoverId = "";
        let idx = -1;
        for (let i = 0; i < columnsRepeater.count; i++) {
            const col = columnsRepeater.itemAt(i);
            if (col && col.columnContains(x, y)) {
                hoverId = col.columnId;
                idx = col.computeDropIndex(x, y);
                break;
            }
        }
        root.hoverColumnId = hoverId;
        root.dropIndex = idx;
    }

    function finishDrag() {
        if (!root.dragItemId)
            return;
        const itemId = root.dragItemId;
        const toCol = root.hoverColumnId;
        const toIdx = root.dropIndex;
        root.cancelDrag();
        if (toCol !== "" && toIdx >= 0)
            root.main?.moveKanbanItem(itemId, toCol, toIdx);
    }

    function cancelDrag() {
        root.dragItemId = "";
        root.dragItemData = null;
        root.hoverColumnId = "";
        root.dropIndex = -1;
    }

    // ── Column drag ───────────────────────────────────────────────────────────

    function startColumnDrag(columnId, x, y) {
        const col = (root.main?.kanbanColumns || []).find(c => c.id === columnId);
        if (!col)
            return;
        root.dragColumnId = columnId;
        root.dragColumnTitle = col.title || "Column";
        root.updateColumnDrag(x, y);
    }

    function remainingColumnCount() {
        const cols = root.columns || [];
        const hasDragged = cols.some(c => c.id === root.dragColumnId);
        return cols.length - (hasDragged ? 1 : 0);
    }

    function columnRemainingIndex(colId) {
        const cols = root.columns || [];
        let n = 0;
        for (let i = 0; i < cols.length; i++) {
            const id = cols[i].id;
            if (id === root.dragColumnId)
                continue;
            if (id === colId)
                return n;
            n++;
        }
        return n;
    }

    function computeColumnDropIndex(boardX) {
        let idx = 0;
        for (let i = 0; i < columnsRepeater.count; i++) {
            const col = columnsRepeater.itemAt(i);
            if (!col || col.columnId === root.dragColumnId)
                continue;
            const p = col.mapFromItem(root, boardX, 0);
            const centerX = col.actualColumnX() + 160;
            if (p.x < centerX)
                return idx;
            idx++;
        }
        return idx;
    }

    function updateColumnDrag(x, y) {
        root.columnDropIndex = root.computeColumnDropIndex(x);
    }

    function finishColumnDrag() {
        if (!root.dragColumnId)
            return;
        const colId = root.dragColumnId;
        const idx = root.columnDropIndex;
        root.cancelColumnDrag();
        if (idx >= 0)
            root.main?.moveKanbanColumn(colId, idx);
    }

    function cancelColumnDrag() {
        root.dragColumnId = "";
        root.dragColumnTitle = "";
        root.columnDropIndex = -1;
    }

    // ── Add Column toolbar (top-left) ─────────────────────────────────────────

    Rectangle {
        id: addColumnBar
        visible: (root.columns || []).length > 0
        anchors.left: parent.left
        anchors.leftMargin: 214
        anchors.top: parent.top
        anchors.topMargin: 16
        height: 40
        width: addColumnRow.implicitWidth + 16
        color: Theme.surfaceContainer
        border.color: Theme.surfaceVariantText
        border.width: 1
        radius: Theme.cornerRadius
        z: 10

        RowLayout {
            id: addColumnRow
            anchors.centerIn: parent
            spacing: 8

            DankActionButton {
                width: 28
                height: 28
                buttonSize: 28
                iconSize: 18
                iconName: root.addingColumn ? (newColumnInput.text.trim().length > 0 ? "check" : "close") : "add"
                tooltipText: root.addingColumn ? "Add Column" : "Add Column"
                backgroundColor: Theme.primary
                iconColor: Theme.onPrimary
                onClicked: {
                    if (!root.addingColumn) {
                        root.addingColumn = true;
                        Qt.callLater(() => newColumnInput.forceActiveFocus());
                    } else {
                        root.commitNewColumn();
                    }
                }
            }

            Rectangle {
                visible: !root.addingColumn
                width: 1
                height: 24
                color: Theme.surfaceVariantText
                opacity: 0.3
            }

            StyledText {
                visible: !root.addingColumn
                text: "Add Column"
                font.pixelSize: Theme.fontSizeMedium
                font.bold: true
                color: Theme.surfaceVariantText

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.addingColumn = true;
                        Qt.callLater(() => newColumnInput.forceActiveFocus());
                    }
                }
            }

            TextInput {
                id: newColumnInput
                visible: root.addingColumn
                Layout.preferredWidth: 160
                Layout.preferredHeight: 28
                color: Theme.surfaceText
                font.pixelSize: Theme.fontSizeSmall
                selectByMouse: true
                clip: true
                verticalAlignment: TextInput.AlignVCenter
                onAccepted: root.commitNewColumn()
                Keys.onEscapePressed: {
                    text = "";
                    root.addingColumn = false;
                }

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    text: "Column name"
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
    }

    // ── Empty state ───────────────────────────────────────────────────────────

    Item {
        anchors.centerIn: parent
        width: 400
        height: 200
        visible: (root.columns || []).length === 0
        z: 1

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 16

            DankIcon {
                Layout.alignment: Qt.AlignHCenter
                name: "view_kanban"
                size: 64
                color: Theme.surfaceVariantText
                opacity: 0.5
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: "No columns yet"
                font.pixelSize: Theme.fontSizeLarge
                font.bold: true
                color: Theme.surfaceVariantText
            }

            StyledText {
                Layout.alignment: Qt.AlignHCenter
                text: "Click the button below to create your first column"
                font.pixelSize: Theme.fontSizeMedium
                color: Theme.surfaceVariantText
                opacity: 0.7
            }

            DankButton {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 16
                text: "Add Column"
                iconName: "add"
                onClicked: root.main?.addKanbanColumn("")
            }
        }
    }

    // ── Columns board ─────────────────────────────────────────────────────────

    Flickable {
        id: boardFlick
        anchors.top: parent.top
        anchors.topMargin: 80
        anchors.left: parent.left
        anchors.leftMargin: 16
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 12
        width: Math.min(parent.width - 32, Math.max(0, columnsRow.width))
        contentWidth: columnsRow.width
        contentHeight: height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.HorizontalFlick
        interactive: contentWidth > width && !root.dragItemId && !root.dragColumnId

        ScrollBar.horizontal: ScrollBar {
            policy: ScrollBar.AsNeeded
            visible: boardFlick.contentWidth > boardFlick.width
            contentItem: Rectangle {
                radius: width / 2
                color: Theme.primary
                opacity: parent.pressed ? 0.9 : 0.6
            }
            background: Rectangle {
                radius: width / 2
                color: Theme.surfaceContainerHighest
                opacity: 0.4
            }
        }

        Row {
            id: columnsRow
            height: boardFlick.height
            spacing: 16

            Repeater {
                id: columnsRepeater
                model: root.columns

                delegate: Item {
                    id: columnItem
                    property var columnData: modelData
                    property string columnId: modelData.id
                    property bool confirmDelete: false
                    property bool isDraggedColumn: root.dragColumnId === columnId
                    property int remainingColIndex: root.columnRemainingIndex(columnId)
                    property bool showColGhostBefore: root.dragColumnId !== "" && !isDraggedColumn && root.columnDropIndex === remainingColIndex
                    property bool isCardDropTarget: root.dragItemId !== "" && root.hoverColumnId === columnId
                    width: 320 + (showColGhostBefore ? 336 : 0)
                    height: columnsRow.height

                    function actualColumnX() {
                        return columnBody.x;
                    }

                    function columnContains(boardX, boardY) {
                        const p = columnBody.mapFromItem(root, boardX, boardY);
                        return p.x >= 0 && p.x <= columnBody.width && p.y >= 0 && p.y <= columnBody.height;
                    }

                    function remainingCardCount() {
                        const items = columnItem.columnData.items || [];
                        const hasDragged = items.some(it => it.id === root.dragItemId);
                        return items.length - (hasDragged ? 1 : 0);
                    }

                    function computeDropIndex(boardX, boardY) {
                        const items = columnItem.columnData.items || [];
                        const p = itemsColumn.mapFromItem(root, boardX, boardY);
                        let remainingIndex = 0;
                        for (let i = 0; i < items.length; i++) {
                            const it = items[i];
                            if (it.id === root.dragItemId)
                                continue;
                            const wrapper = itemsRepeater.itemAt(i);
                            if (!wrapper) {
                                remainingIndex++;
                                continue;
                            }
                            if (p.y < wrapper.cardCenterY())
                                return remainingIndex;
                            remainingIndex++;
                        }
                        return remainingIndex;
                    }

                    // Ghost column shown at drop position
                    Rectangle {
                        visible: columnItem.showColGhostBefore
                        x: 0
                        y: 0
                        width: 320
                        height: columnItem.height
                        radius: Theme.cornerRadius
                        color: Theme.withAlpha(Theme.primary, 0.14)
                        border.width: 1
                        border.color: Theme.primary

                        StyledText {
                            anchors.centerIn: parent
                            width: parent.width - 32
                            horizontalAlignment: Text.AlignHCenter
                            text: root.dragColumnTitle || "Column"
                            font.pixelSize: Theme.fontSizeMedium
                            font.bold: true
                            color: Theme.primary
                            elide: Text.ElideRight
                        }
                    }

                    Rectangle {
                        id: columnBody
                        x: columnItem.showColGhostBefore ? 336 : 0
                        width: 320
                        height: parent.height
                        radius: Theme.cornerRadius
                        color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.2, Math.min(1.0, (root.pluginApi?.pluginSettings?.panelOpacityClipboard ?? 100) / 100)))
                        border.width: columnItem.isCardDropTarget ? 2 : 1
                        border.color: columnItem.isCardDropTarget ? Theme.primary : Theme.outlineVariant
                        opacity: columnItem.isDraggedColumn ? 0.3 : 1

                        RowLayout {
                            id: colHeader
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            anchors.topMargin: 12
                            height: 30
                            spacing: 6

                            // Column drag handle
                            Item {
                                width: 24
                                height: 24

                                DankIcon {
                                    anchors.centerIn: parent
                                    name: "drag_indicator"
                                    size: 18
                                    color: Theme.surfaceVariantText
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.SizeAllCursor
                                    preventStealing: true
                                    onPressed: mouse => {
                                        const pt = mapToItem(root, mouse.x, mouse.y);
                                        root.startColumnDrag(columnItem.columnId, pt.x, pt.y);
                                    }
                                    onPositionChanged: mouse => {
                                        if (!root.dragColumnId)
                                            return;
                                        const pt = mapToItem(root, mouse.x, mouse.y);
                                        root.updateColumnDrag(pt.x, pt.y);
                                    }
                                    onReleased: root.finishColumnDrag()
                                    onCanceled: root.cancelColumnDrag()
                                }
                            }

                            TextInput {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 26
                                text: columnItem.columnData.title || ""
                                color: Theme.surfaceText
                                font.pixelSize: Theme.fontSizeMedium
                                font.bold: true
                                selectByMouse: true
                                clip: true
                                verticalAlignment: TextInput.AlignVCenter
                                onTextChanged: {
                                    if (columnItem.columnData && text !== (columnItem.columnData.title || ""))
                                        root.main?.renameKanbanColumn(columnItem.columnId, text);
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.NoButton
                                    hoverEnabled: true
                                    cursorShape: Qt.IBeamCursor
                                }
                            }

                            StyledText {
                                text: String((columnItem.columnData.items || []).length)
                                font.pixelSize: Theme.fontSizeSmall
                                color: Theme.surfaceVariantText
                            }

                            DankActionButton {
                                width: 26
                                height: 26
                                buttonSize: 26
                                iconSize: 16
                                iconName: "add"
                                tooltipText: "Add item"
                                backgroundColor: Theme.surfaceContainer
                                iconColor: Theme.surfaceText
                                onClicked: {
                                    root.main?.addKanbanItem(columnItem.columnId);
                                    Qt.callLater(() => {
                                        itemFlick.contentY = Math.max(0, itemFlick.contentHeight - itemFlick.height);
                                    });
                                }
                            }

                            DankActionButton {
                                width: 26
                                height: 26
                                buttonSize: 26
                                iconSize: 16
                                iconName: columnItem.confirmDelete ? "check" : "delete"
                                tooltipText: columnItem.confirmDelete ? "Click again to delete category" : "Delete category"
                                backgroundColor: "transparent"
                                iconColor: columnItem.confirmDelete ? Theme.error : Theme.surfaceVariantText
                                onClicked: {
                                    if (columnItem.confirmDelete) {
                                        columnItem.confirmDelete = false;
                                        root.main?.deleteKanbanColumn(columnItem.columnId);
                                    } else {
                                        columnItem.confirmDelete = true;
                                        confirmTimer.restart();
                                    }
                                }
                            }
                        }

                        Timer {
                            id: confirmTimer
                            interval: 2500
                            repeat: false
                            onTriggered: columnItem.confirmDelete = false
                        }

                        Flickable {
                            id: itemFlick
                            anchors.top: colHeader.bottom
                            anchors.topMargin: 8
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            height: Math.min(parent.height - colHeader.y - colHeader.height - 8 - 12, Math.max(0, itemsColumn.height))
                            visible: itemsColumn.height > 0
                            contentWidth: width
                            contentHeight: itemsColumn.height
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            interactive: contentHeight > height

                            Column {
                                id: itemsColumn
                                width: itemFlick.width - 8
                                spacing: 8

                                Repeater {
                                    id: itemsRepeater
                                    model: columnItem.columnData.items || []

                                    delegate: Item {
                                        id: cardWrapper
                                        property var cardItem: modelData || ({ id: "", title: "", description: "" })
                                        property int originalIndex: index
                                        property int remainingIndexBefore: {
                                            const items = columnItem.columnData.items || [];
                                            let n = 0;
                                            for (let i = 0; i < index; i++) {
                                                if (items[i].id !== root.dragItemId)
                                                    n++;
                                            }
                                            return n;
                                        }
                                        property bool showGhostBefore: root.dragItemId !== "" && root.hoverColumnId === columnItem.columnId && root.dropIndex === remainingIndexBefore
                                        width: itemsColumn.width
                                        height: card.height + (showGhostBefore ? 60 : 0)

                                        function cardCenterY() {
                                            return card.mapToItem(itemsColumn, 0, card.height / 2).y;
                                        }

                                        // Drop target ghost
                                        Rectangle {
                                            visible: cardWrapper.showGhostBefore
                                            x: 0
                                            y: 0
                                            width: parent.width
                                            height: 52
                                            radius: Theme.cornerRadius / 2
                                            color: Theme.withAlpha(Theme.primary, 0.16)
                                            border.width: 1
                                            border.color: Theme.primary

                                            StyledText {
                                                anchors.centerIn: parent
                                                width: parent.width - 20
                                                horizontalAlignment: Text.AlignHCenter
                                                text: root.dragItemData && root.dragItemData.title ? root.dragItemData.title : "Drop here"
                                                font.pixelSize: Theme.fontSizeSmall
                                                font.bold: true
                                                color: Theme.primary
                                                elide: Text.ElideRight
                                            }
                                        }

                                        Rectangle {
                                            id: card
                                            property var cardItem: cardWrapper.cardItem
                                            y: cardWrapper.showGhostBefore ? 60 : 0
                                            width: parent.width
                                            height: cardLayout.implicitHeight + 20
                                            radius: Theme.cornerRadius / 2
                                            color: Theme.surfaceContainer
                                            border.width: 1
                                            border.color: Theme.outlineVariant
                                            opacity: root.dragItemId === cardItem.id ? 0.25 : 1

                                            // Consume clicks on card background so the panel stays open
                                            MouseArea {
                                                anchors.fill: parent
                                                acceptedButtons: Qt.LeftButton
                                                onClicked: {}
                                            }

                                            ColumnLayout {
                                                id: cardLayout
                                                anchors.left: parent.left
                                                anchors.right: parent.right
                                                anchors.top: parent.top
                                                anchors.margins: 10
                                                spacing: 6

                                                RowLayout {
                                                    Layout.fillWidth: true
                                                    spacing: 6

                                                    Item {
                                                        width: 24
                                                        height: 24
                                                        z: 2

                                                        DankIcon {
                                                            anchors.centerIn: parent
                                                            name: "drag_indicator"
                                                            size: 18
                                                            color: Theme.surfaceVariantText
                                                        }

                                                        MouseArea {
                                                            anchors.fill: parent
                                                            cursorShape: Qt.SizeAllCursor
                                                            preventStealing: true
                                                            onPressed: mouse => {
                                                                const pt = mapToItem(root, mouse.x, mouse.y);
                                                                root.startDrag(card.cardItem.id, pt.x, pt.y);
                                                            }
                                                            onPositionChanged: mouse => {
                                                                if (!root.dragItemId)
                                                                    return;
                                                                const pt = mapToItem(root, mouse.x, mouse.y);
                                                                root.updateDrag(pt.x, pt.y);
                                                            }
                                                            onReleased: root.finishDrag()
                                                            onCanceled: root.cancelDrag()
                                                        }
                                                    }

                                                    TextInput {
                                                        Layout.fillWidth: true
                                                        Layout.preferredHeight: 26
                                                        text: card.cardItem.title || ""
                                                        color: Theme.surfaceText
                                                        font.pixelSize: Theme.fontSizeMedium
                                                        font.bold: true
                                                        selectByMouse: true
                                                        clip: true
                                                        verticalAlignment: TextInput.AlignVCenter
                                                        onTextChanged: {
                                                            if (text !== (card.cardItem.title || ""))
                                                                root.setItemTitle(card.cardItem.id, text);
                                                        }

                                                        Text {
                                                            anchors.fill: parent
                                                            verticalAlignment: Text.AlignVCenter
                                                            text: "Title"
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

                                                    DankActionButton {
                                                        width: 26
                                                        height: 26
                                                        buttonSize: 26
                                                        iconSize: 16
                                                        iconName: "delete"
                                                        tooltipText: "Delete item"
                                                        backgroundColor: "transparent"
                                                        iconColor: Theme.surfaceVariantText
                                                        onClicked: root.main?.deleteKanbanItem(card.cardItem.id)
                                                    }
                                                }

                                                TextEdit {
                                                    Layout.fillWidth: true
                                                    Layout.preferredHeight: Math.max(30, contentHeight)
                                                    text: card.cardItem.description || ""
                                                    color: Theme.surfaceText
                                                    font.pixelSize: Theme.fontSizeSmall
                                                    wrapMode: TextEdit.Wrap
                                                    selectByMouse: true
                                                    clip: true
                                                    onTextChanged: {
                                                        if (text !== (card.cardItem.description || ""))
                                                            root.setItemDescription(card.cardItem.id, text);
                                                    }

                                                    Text {
                                                        anchors.left: parent.left
                                                        anchors.top: parent.top
                                                        text: "Description"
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
                                        }
                                    }
                                }

                                // Drop ghost at end of list
                                Rectangle {
                                    visible: root.dragItemId !== "" && root.hoverColumnId === columnItem.columnId && root.dropIndex === columnItem.remainingCardCount()
                                    width: itemsColumn.width
                                    height: 52
                                    radius: Theme.cornerRadius / 2
                                    color: Theme.withAlpha(Theme.primary, 0.16)
                                    border.width: 1
                                    border.color: Theme.primary

                                    StyledText {
                                        anchors.centerIn: parent
                                        width: parent.width - 20
                                        horizontalAlignment: Text.AlignHCenter
                                        text: root.dragItemData && root.dragItemData.title ? root.dragItemData.title : "Drop here"
                                        font.pixelSize: Theme.fontSizeSmall
                                        font.bold: true
                                        color: Theme.primary
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }

                        StyledText {
                            anchors.centerIn: parent
                            visible: (columnItem.columnData.items || []).length === 0
                            text: "No items yet"
                            color: Theme.surfaceVariantText
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }
                }
            }

            // Drop ghost at end of columns
            Rectangle {
                visible: root.dragColumnId !== "" && root.columnDropIndex === root.remainingColumnCount()
                width: 320
                height: columnsRow.height
                radius: Theme.cornerRadius
                color: Theme.withAlpha(Theme.primary, 0.14)
                border.width: 1
                border.color: Theme.primary

                StyledText {
                    anchors.centerIn: parent
                    width: parent.width - 32
                    horizontalAlignment: Text.AlignHCenter
                    text: root.dragColumnTitle || "Column"
                    font.pixelSize: Theme.fontSizeMedium
                    font.bold: true
                    color: Theme.primary
                    elide: Text.ElideRight
                }
            }
        }
    }
}
