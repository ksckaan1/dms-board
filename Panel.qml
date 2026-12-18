import QtQuick
import QtQuick.Controls
import Quickshell.Wayland
import Quickshell.Io
import QtQuick.Layouts
import Quickshell
import qs.Common
import qs.Modals.Common
import qs.Widgets
import qs.Services

Item {
    id: root

    // Plugin API (injected by PluginPanelSlot)
    property var pluginApi: null
    property var screen: null
    property bool panelOpen: true
    property bool animationsEnabled: pluginApi?.pluginSettings?.enableAnimations ?? true
    property real openProgress: panelOpen ? 1 : 0

    Behavior on openProgress {
        enabled: animationsEnabled
        NumberAnimation {
            duration: 200
            easing.type: Theme.emphasizedEasing
        }
    }

    function focusClipboardList() {
        if (!listView || pluginApi?.mainInstance?.emojiLaunchRequested)
            return;
        applyPendingSelectionReset();
        listView.forceActiveFocus();
        if (listView.count > 0) {
            selectedIndex = Math.min(selectedIndex, listView.count - 1);
            listView.positionViewAtIndex(selectedIndex, selectedIndex === 0 ? ListView.Beginning : ListView.Contain);
        }
    }

    onPanelOpenChanged: {
        if (panelOpen) {
            Qt.callLater(() => focusClipboardList());
            pluginApi?.mainInstance?.refreshOnPanelOpen();
            if (pluginApi?.mainInstance) {
                pluginApi.mainInstance.loadNoteCards();
            }
            if (pluginApi?.mainInstance) {
                pluginApi.mainInstance.panelVisible = true;
            }
        } else {
            if (noteCardsPanel && noteCardsPanel.children[0] && noteCardsPanel.children[0].syncAllChanges) {
                noteCardsPanel.children[0].syncAllChanges();
            }
            if (pluginApi?.mainInstance) {
                pluginApi.mainInstance.panelVisible = false;
                pluginApi.mainInstance.clearEmojiLaunchRequest();
            }
        }
    }

    opacity: animationsEnabled ? openProgress : 1
    scale: animationsEnabled ? (0.98 + 0.02 * openProgress) : 1

    ConfirmModal {
        id: clearConfirmDialog
        confirmButtonText: "Clear All"
        useOverlayLayer: true
        allowStacking: true
    }

    // Screen context - store reference for child components
    property var currentScreen: screen

    // Track currently open ToDo context menu
    property var activeContextMenu: null
    property var confirmDialog: clearConfirmDialog

    // Refresh clipboard list and load notecards when panel becomes visible
    // Save notecards when panel is closed
    onVisibleChanged: {
        if (visible) {
            Qt.callLater(() => focusClipboardList());
            pluginApi?.mainInstance?.refreshOnPanelOpen();
            if (pluginApi?.mainInstance) {
                pluginApi.mainInstance.loadNoteCards();
            }
            if (pluginApi?.mainInstance) {
                pluginApi.mainInstance.panelVisible = true;
            }
        } else {
            // Sync all local changes from notecards before saving
            if (noteCardsPanel && noteCardsPanel.children[0] && noteCardsPanel.children[0].syncAllChanges) {
                noteCardsPanel.children[0].syncAllChanges();
            }
            if (pluginApi?.mainInstance) {
                pluginApi.mainInstance.panelVisible = false;
                pluginApi.mainInstance.clearEmojiLaunchRequest();
            }
        }
    }

    Connections {
        target: pluginApi?.mainInstance || null

        function onEmojiLaunchRevisionChanged() {
            if (!root.visible)
                return;
            Qt.callLater(() => {
                const selector = emojiStandaloneSelector;
                if (selector && typeof selector.focusSearchField === "function")
                    selector.focusSearchField();
            });
        }
    }

    // SmartPanel properties (required for panel behavior)
    readonly property var geometryPlaceholder: mainContainer
    readonly property bool allowAttach: true

    property bool isFullscreen: pluginApi?.pluginSettings?.fullscreenMode ?? false
    property real panelMarginLeft: Math.max(0, pluginApi?.pluginSettings?.panelMarginLeft ?? pluginApi?.pluginSettings?.panelMarginX ?? 0)
    property real panelMarginRight: Math.max(0, pluginApi?.pluginSettings?.panelMarginRight ?? pluginApi?.pluginSettings?.panelMarginX ?? 0)
    property real panelMarginTop: Math.max(0, pluginApi?.pluginSettings?.panelMarginTop ?? pluginApi?.pluginSettings?.panelMarginY ?? 0)
    property real panelMarginBottom: Math.max(0, pluginApi?.pluginSettings?.panelMarginBottom ?? pluginApi?.pluginSettings?.panelMarginY ?? 0)
    property real screenAvailableWidth: Math.max(320, (screen?.width ?? 1920) - panelMarginLeft - panelMarginRight)
    property real screenAvailableHeight: Math.max(240, (screen?.height ?? 900) - panelMarginTop - panelMarginBottom)
    property real contentPreferredWidth: isFullscreen ? screenAvailableWidth : Math.min(pluginApi?.pluginSettings?.panelWidth ?? 1450, screenAvailableWidth)
    property real contentPreferredHeight: isFullscreen ? screenAvailableHeight : Math.min(pluginApi?.pluginSettings?.panelHeight ?? 760, screenAvailableHeight)
    property real dimOpacity: {
        const raw = pluginApi?.pluginSettings?.backgroundOpacity;
        const percent = (raw !== undefined && raw !== null) ? raw : 35;
        return Math.max(0, Math.min(1, percent / 100));
    }

    // Keyboard navigation
    property int selectedIndex: 0
    property bool resetSelectionOnNextFocus: false

    // Filtering
    property string filterType: ""
    property string searchText: ""
    property string activeTab: "notes"
    property bool enableTabNavigation: pluginApi?.pluginSettings?.enableTabNavigation ?? true
    property var categoryTabTarget: null
    property int categoryIndex: 0
    property bool emojiStandaloneLaunch: !!(pluginApi?.mainInstance?.emojiLaunchRequested)
    property bool emojiTabTrapActive: !!(pluginApi?.mainInstance?.emojiLaunchRequested && (pluginApi?.pluginSettings?.emojiTrapTabNavigationOnIpc ?? true))

    function categoryButtons() {
        const buttons = [btnAll, btnText, btnImage, btnColorFilter, btnLink, btnCode, btnEmoji, btnFile];
        return buttons.filter(b => b && (b.visible === undefined || b.visible));
    }

    function filterTypeToCategoryIndex() {
        switch (filterType) {
        case "Text":
            return 1;
        case "Image":
            return 2;
        case "Color":
            return 3;
        case "Link":
            return 4;
        case "Code":
            return 5;
        case "Emoji":
            return 6;
        case "File":
            return 7;
        default:
            return 0;
        }
    }

    function categoryIndexToFilterType(idx) {
        switch (idx) {
        case 1:
            return "Text";
        case 2:
            return "Image";
        case 3:
            return "Color";
        case 4:
            return "Link";
        case 5:
            return "Code";
        case 6:
            return "Emoji";
        case 7:
            return "File";
        default:
            return "";
        }
    }

    function focusCategoryIndex(idx) {
        const buttons = categoryButtons();
        if (buttons.length === 0)
            return;
        let next = idx;
        if (next < 0)
            next = buttons.length - 1;
        if (next >= buttons.length)
            next = 0;
        categoryIndex = next;
        const target = buttons[next];
        if (target && typeof target.forceActiveFocus === "function") {
            target.forceActiveFocus();
        }
    }

    function handleListLeft() {
        if (listView && listView.count > 0) {
            selectedIndex = Math.max(0, selectedIndex - 1);
            listView.positionViewAtIndex(selectedIndex, ListView.Contain);
        }
    }

    function handleListRight() {
        if (listView && listView.count > 0) {
            selectedIndex = Math.min(listView.count - 1, selectedIndex + 1);
            listView.positionViewAtIndex(selectedIndex, ListView.Contain);
        }
    }

    function scheduleResetSelectionAfterPasteClose() {
        if (!(pluginApi?.pluginSettings?.resetSelectionAfterPasteClose ?? false))
            return;
        resetSelectionOnNextFocus = true;
    }

    function applyPendingSelectionReset() {
        if (!resetSelectionOnNextFocus || !listView)
            return;
        selectedIndex = 0;
        listView.contentX = 0;
        listView.contentY = 0;
        if (listView.count > 0) {
            listView.positionViewAtIndex(0, ListView.Beginning);
            resetSelectionOnNextFocus = false;
        }
    }

    // Tab navigation
    function normalizeTabKey(key) {
        if (!key)
            return "";
        const k = key.toLowerCase().trim();
        if (k === "clipboard" || k.startsWith("clip") || k === "history")
            return "clipboard";
        if (k === "search")
            return "search";
        if (k === "category" || k === "categories" || k === "filters")
            return "category";
        return "";
    }

    function resolveTabOrder() {
        const fallback = ["clipboard", "search", "category"];
        const raw = pluginApi?.pluginSettings?.tabOrder;
        if (!raw || !raw.trim())
            return fallback;
        const parts = raw.split(",").map(s => s.trim()).filter(Boolean);
        const seen = {};
        const order = [];
        for (let i = 0; i < parts.length; i++) {
            const key = normalizeTabKey(parts[i]);
            if (!key || seen[key])
                continue;
            seen[key] = true;
            order.push(key);
        }
        for (let i = 0; i < fallback.length; i++) {
            if (!seen[fallback[i]])
                order.push(fallback[i]);
        }
        return order;
    }

    function resolveEnabledSet() {
        const raw = pluginApi?.pluginSettings?.tabOrderEnabled;
        if (raw === undefined || raw === null)
            return null; // null = all enabled
        if (!raw.trim())
            return {};                         // empty = all disabled
        const set = {};
        const parts = raw.split(",").map(s => s.trim()).filter(Boolean);
        for (let i = 0; i < parts.length; i++) {
            const key = normalizeTabKey(parts[i]);
            if (key)
                set[key] = true;
        }
        return set;
    }

    function tabTargets() {
        if (emojiTabTrapActive || emojiStandaloneLaunch) {
            const selector = emojiStandaloneSelector;
            const emojiTargets = [];
            if (selector?.searchFieldItem)
                emojiTargets.push(selector.searchFieldItem);
            if (selector?.recentFocusTarget && selector.recentFocusTarget.visible)
                emojiTargets.push(selector.recentFocusTarget);
            if (selector?.gridFocusTarget)
                emojiTargets.push(selector.gridFocusTarget);
            return emojiTargets;
        }

        const order = resolveTabOrder();
        const enabledSet = resolveEnabledSet();

        const targets = [];
        for (let i = 0; i < order.length; i++) {
            const key = order[i];
            if (enabledSet !== null && !enabledSet[key])
                continue;

            let target = null;
            switch (key) {
            case "clipboard":
                target = listView;
                break;
            case "search":
                target = searchField;
                break;
            case "category":
                target = categoryFocus;
                break;
            }

            if (target && (target.visible === undefined || target.visible)) {
                targets.push(target);
            }
        }
        return targets;
    }

    // Returns true if `target` has activeFocus OR any of its descendants do.
    // Needed because ListView delegates steal focus from the ListView itself,
    // and FocusScopes forward focus inward — so target.activeFocus is often
    // false even when that section is "active" from the user's perspective.
    function targetHasFocus(target) {
        if (!target)
            return false;
        if (target.activeFocus)
            return true;
        // Walk up from the window's currently focused item to see if target
        // is an ancestor — i.e. focus is somewhere inside target's subtree.
        const focused = Window.activeFocusItem;
        if (!focused)
            return false;
        let item = focused;
        while (item) {
            if (item === target)
                return true;
            item = item.parent;
        }
        return false;
    }

    function currentTabIndex(targets) {
        for (let i = 0; i < targets.length; i++) {
            if (targetHasFocus(targets[i]))
                return i;
        }
        return -1;
    }

    function focusTarget(target) {
        if (!target)
            return;
        if (typeof target.forceActiveFocus === "function") {
            target.forceActiveFocus();
        } else if (target.contentItem && typeof target.contentItem.forceActiveFocus === "function") {
            target.contentItem.forceActiveFocus();
        }
    }

    function advanceTab() {
        if (!enableTabNavigation)
            return;
        const targets = tabTargets();
        if (targets.length === 0)
            return;
        const idx = currentTabIndex(targets);
        const next = targets[(idx + 1) % targets.length];
        focusTarget(next);
    }

    function reverseTab() {
        if (!enableTabNavigation)
            return;
        const targets = tabTargets();
        if (targets.length === 0)
            return;
        const idx = currentTabIndex(targets);
        const next = targets[(idx - 1 + targets.length) % targets.length];
        focusTarget(next);
    }

    // Reset selection when filter changes
    onFilterTypeChanged: {
        selectedIndex = 0;
        categoryIndex = filterTypeToCategoryIndex();
    }
    onSearchTextChanged: selectedIndex = 0
    onFilteredItemsChanged: Qt.callLater(() => applyPendingSelectionReset())

    // Filtered items (uses shared getItemType from Main.qml)
    readonly property var filteredItems: {
        let items = pluginApi?.mainInstance?.items || [];
        if (!filterType && !searchText)
            return items;

        return items.filter(item => {
            if (filterType) {
                const itemType = pluginApi?.mainInstance?.getItemType(item) || "Text";
                if (itemType !== filterType)
                    return false;
            }
            if (searchText) {
                const preview = item.preview || "";
                if (!preview.toLowerCase().includes(searchText.toLowerCase()))
                    return false;
            }
            return true;
        });
    }

    Keys.onLeftPressed: {
        if (listView.count > 0) {
            selectedIndex = Math.max(0, selectedIndex - 1);
            listView.positionViewAtIndex(selectedIndex, ListView.Contain);
        }
    }

    Keys.onRightPressed: {
        if (listView.count > 0) {
            selectedIndex = Math.min(listView.count - 1, selectedIndex + 1);
            listView.positionViewAtIndex(selectedIndex, ListView.Contain);
        }
    }

    Keys.onReturnPressed: {
        if (!listView || !listView.activeFocus)
            return;
        if (listView.count > 0 && selectedIndex >= 0 && selectedIndex < listView.count) {
            const item = root.filteredItems[selectedIndex];
            if (item) {
                pluginApi?.mainInstance?.copyToClipboard(item.id);
                if (pluginApi) {
                    pluginApi.closePanel(screen);
                    scheduleResetSelectionAfterPasteClose();
                    const enterPaste = pluginApi?.pluginSettings?.autoPasteOnEnterSelect ?? false;
                    if (enterPaste) {
                        pluginApi.mainInstance?.triggerAutoPaste();
                    }
                }
            }
        }
    }

    Keys.onTabPressed: event => {
        advanceTab();
        event.accepted = true;
    }

    Keys.onEscapePressed: {
        if (pluginApi) {
            pluginApi.closePanel(screen);
        }
    }

    Keys.onDeletePressed: {
        if (listView.count > 0 && selectedIndex >= 0 && selectedIndex < listView.count) {
            const item = root.filteredItems[selectedIndex];
            if (item) {
                pluginApi?.mainInstance?.deleteById(item.id);
                if (selectedIndex >= listView.count - 1) {
                    selectedIndex = Math.max(0, listView.count - 2);
                }
            }
        }
    }

    Keys.onDigit1Pressed: filterType = ""
    Keys.onDigit2Pressed: filterType = "Text"
    Keys.onDigit3Pressed: filterType = "Image"
    Keys.onDigit4Pressed: filterType = "Color"
    Keys.onDigit5Pressed: filterType = "Link"
    Keys.onDigit6Pressed: filterType = "Code"
    Keys.onDigit7Pressed: filterType = "Emoji"
    Keys.onDigit8Pressed: filterType = "File"

    // Fullscreen backdrop + click-to-close
    Rectangle {
        id: backdrop
        anchors.fill: parent
        z: -2
        color: (pluginApi?.pluginSettings?.hidePanelBackground ?? false) ? "transparent" : Qt.rgba(0, 0, 0, root.dimOpacity)
    }

    MouseArea {
        anchors.fill: parent
        z: -1
        onClicked: function (mouse) {
            if (!(root.pluginApi?.pluginSettings?.closeOnOutsideClick ?? true)) {
                return;
            }
            const target = root.emojiStandaloneLaunch ? emojiStandaloneContainer : mainContainer;
            const p = mapToItem(target, mouse.x, mouse.y);
            const outside = (p.x < 0 || p.y < 0 || p.x > target.width || p.y > target.height);
            if (outside && root.pluginApi) {
                root.pluginApi.closePanel(screen);
            }
        }
    }

    Rectangle {
        id: emojiStandaloneContainer
        visible: root.emojiStandaloneLaunch
        width: Math.min(480, Math.max(340, (screen?.width || 480) * 0.28))
        height: Math.min(560, Math.max(380, (screen?.height || 560) * 0.58))
        x: Math.max(Theme.spacingL, ((screen?.width || parent.width) - width) / 2)
        y: Math.max(Theme.spacingL, ((screen?.height || parent.height) - height) / 2)
        color: Theme.withAlpha(Theme.surfaceContainer, Theme.popupTransparency)
        radius: Theme.cornerRadius
        border.color: Theme.outlineMedium
        border.width: 1

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: Theme.spacingL
            spacing: Theme.spacingM

            RowLayout {
                Layout.fillWidth: true

                StyledText {
                    text: "Emoji & Unicode"
                    font.pixelSize: Theme.fontSizeLarge
                    font.weight: Font.Medium
                    color: Theme.surfaceText
                }

                Item {
                    Layout.fillWidth: true
                }

                DankActionButton {
                    iconName: "close"
                    tooltipText: "Close"
                    backgroundColor: Theme.surfaceContainerHigh
                    iconColor: Theme.surfaceText
                    onClicked: root.pluginApi?.closePanel(screen)
                }
            }

            EmojiUnicodePanel {
                id: emojiStandaloneSelector
                Layout.fillWidth: true
                Layout.fillHeight: true
                pluginApi: root.pluginApi
                screen: root.currentScreen
                standaloneMode: true
                trapTabNavigation: root.emojiTabTrapActive || root.emojiStandaloneLaunch
                focusSearchOnOpen: root.visible && root.emojiStandaloneLaunch && !!root.pluginApi?.mainInstance?.emojiLaunchRequested
                onTabForwardRequested: root.advanceTab()
                onTabBackwardRequested: root.reverseTab()
            }
        }
    }

    // Main container - centered when not fullscreen
    Item {
        id: mainContainer
        visible: !root.emojiStandaloneLaunch
        width: Math.min(root.contentPreferredWidth || parent.width, parent.width)
        height: Math.min(root.contentPreferredHeight || parent.height, parent.height)
        x: root.panelMarginLeft + Math.max(0, (root.screenAvailableWidth - width) / 2)
        y: root.panelMarginTop + Math.max(0, (root.screenAvailableHeight - height) / 2)

        DankActionButton {
            visible: pluginApi?.pluginSettings?.showCloseButton ?? false
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 16
            width: 40
            height: 40
            buttonSize: 40
            iconSize: 20
            z: 10
            iconName: "close"
            tooltipText: "Close"
            backgroundColor: Theme.surfaceContainer
            iconColor: Theme.surfaceText
            onClicked: {
                if (root.pluginApi) {
                    root.pluginApi.closePanel(screen);
                }
            }

            // Subtle outline for contrast
            StyledRect {
                anchors.fill: parent
                radius: parent.radius
                color: "transparent"
                border.color: Theme.outline
                border.width: 1
                z: 1
            }
        }

        WorkspaceBar {
            id: workspaceBar
            visible: !root.emojiStandaloneLaunch
            z: 60
            anchors.left: parent.left
            anchors.top: parent.top
            anchors.leftMargin: 16
            anchors.topMargin: 16
            pluginApi: root.pluginApi
            panelVisible: root.visible
        }

        // CLIPBOARD PANEL - Bottom, full width (horizontal)
        Rectangle {
            id: clipboardPanel
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.right: parent.right
            height: Math.min(300, screen?.height * 0.3 || 300)
            color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.2, Math.min(1.0, (pluginApi?.pluginSettings?.panelOpacityClipboard ?? 100) / 100)))
            radius: Theme.cornerRadius
            opacity: 1.0

            Rectangle {
                topLeftRadius: Theme.cornerRadius
                topRightRadius: Theme.cornerRadius
                bottomLeftRadius: 0
                bottomRightRadius: 0
                color: Theme.withAlpha(Theme.surfaceContainerHigh, Math.max(0.2, Math.min(1.0, (pluginApi?.pluginSettings?.panelOpacityClipboard ?? 100) / 100)))
                opacity: 1.0
            }

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Theme.spacingL
                spacing: Theme.spacingM

                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.spacingM

                    StyledText {
                        text: "Clipboard History"
                        font.bold: true
                        font.pixelSize: Theme.fontSizeLarge
                        Layout.alignment: Qt.AlignVCenter
                        Layout.topMargin: -2 * 1
                    }

                    DankActionButton {
                        iconName: "refresh"
                        tooltipText: "Refresh"
                        Layout.alignment: Qt.AlignVCenter
                        backgroundColor: Theme.surfaceContainer
                        iconColor: Theme.surfaceText
                        onClicked: {
                            pluginApi?.mainInstance?.list(screen?.width || 100);
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    DankActionButton {
                        iconName: "settings"
                        tooltipText: "Settings"
                        Layout.alignment: Qt.AlignVCenter
                        backgroundColor: Theme.surfaceContainer
                        iconColor: Theme.surfaceText
                        onClicked: {
                            PopoutService.openSettingsWithTab("plugins");
                        }
                    }

                    StyledRect {
                        id: searchInput
                        Layout.preferredWidth: 250
                        Layout.alignment: Qt.AlignVCenter
                        radius: Theme.cornerRadius
                        color: Theme.surfaceContainerHigh
                        border.color: Theme.outline
                        border.width: 1
                        height: Math.round(Theme.fontSizeMedium * 2.2)

                        TextInput {
                            id: searchField
                            anchors.fill: parent
                            anchors.margins: Theme.spacingS
                            font.pixelSize: Theme.fontSizeMedium
                            color: Theme.surfaceText
                            text: root.searchText
                            onTextChanged: root.searchText = text

                            Keys.onEscapePressed: {
                                if (text !== "") {
                                    text = "";
                                } else if (root.pluginApi) {
                                    root.pluginApi.closePanel(screen);
                                }
                            }
                            Keys.onLeftPressed: event => {
                                if (searchField.cursorPosition === 0) {
                                    root.handleListLeft();
                                    event.accepted = true;
                                }
                            }
                            Keys.onRightPressed: event => {
                                if (searchField.cursorPosition === text.length) {
                                    root.handleListRight();
                                    event.accepted = true;
                                }
                            }
                            Keys.onReturnPressed: root.onReturnPressed()
                            Keys.onEnterPressed: root.onReturnPressed()
                            Keys.onTabPressed: event => {
                                root.advanceTab();
                                event.accepted = true;
                            }
                            Keys.onUpPressed: event => {
                                event.accepted = true;
                            }
                            Keys.onDownPressed: event => {
                                listView.forceActiveFocus();
                                event.accepted = true;
                            }
                            Keys.onPressed: event => {
                                if (event.key === Qt.Key_Home && event.modifiers & Qt.ControlModifier) {
                                    root.onHomePressed();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_End && event.modifiers & Qt.ControlModifier) {
                                    root.onEndPressed();
                                    event.accepted = true;
                                } else if (event.key === Qt.Key_Delete) {
                                    if (listView.count > 0 && root.selectedIndex >= 0 && root.selectedIndex < listView.count) {
                                        const item = root.filteredItems[root.selectedIndex];
                                        if (item) {
                                            pluginApi?.mainInstance?.deleteById(item.id);
                                        }
                                    }
                                }
                            }
                        }

                        StyledText {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.leftMargin: Theme.spacingS
                            text: "Search..."
                            color: Theme.surfaceVariantText
                            visible: searchField.text.length === 0
                            font.pixelSize: Theme.fontSizeSmall
                        }
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    // Filter buttons row
                    FocusScope {
                        id: categoryFocus
                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: filterRow.implicitWidth
                        implicitHeight: filterRow.implicitHeight
                        Keys.onTabPressed: event => {
                            root.advanceTab();
                            event.accepted = true;
                        }
                        Keys.onBacktabPressed: event => {
                            root.reverseTab();
                            event.accepted = true;
                        }
                        Keys.onLeftPressed: event => {
                            root.focusCategoryIndex(root.categoryIndex - 1);
                            event.accepted = true;
                        }
                        Keys.onRightPressed: event => {
                            root.focusCategoryIndex(root.categoryIndex + 1);
                            event.accepted = true;
                        }
                        Keys.onReturnPressed: event => {
                            root.filterType = root.categoryIndexToFilterType(root.categoryIndex);
                            event.accepted = true;
                        }
                        Keys.onEnterPressed: event => {
                            root.filterType = root.categoryIndexToFilterType(root.categoryIndex);
                            event.accepted = true;
                        }
                        onActiveFocusChanged: {
                            if (activeFocus) {
                                root.focusCategoryIndex(root.filterTypeToCategoryIndex());
                            }
                        }
                        Component.onCompleted: root.categoryTabTarget = categoryFocus

                        RowLayout {
                            id: filterRow
                            spacing: Theme.spacingXS
                            Layout.alignment: Qt.AlignVCenter

                            // --- ALL ---
                            Item {
                                readonly property string fType: ""
                                readonly property color accentColor: Theme.primary
                                readonly property color accentFgColor: Theme.primaryText
                                readonly property bool isActive: root.filterType === fType
                                readonly property int itemCount: (pluginApi?.mainInstance?.items || []).length
                                readonly property bool keyboardFocus: categoryFocus.activeFocus && root.categoryIndex === 0
                                width: btnAll.width + Theme.fontSizeSmall
                                height: btnAll.height + Theme.fontSizeSmall + 8

                                Rectangle {
                                    anchors.centerIn: btnAll
                                    width: btnAll.width + 8
                                    height: btnAll.height + 8
                                    radius: (btnAll.height + 8) / 2
                                    color: "transparent"
                                    border.width: parent.keyboardFocus ? 2 : 0
                                    border.color: Theme.primary
                                    z: -1
                                    opacity: parent.keyboardFocus ? 1 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.shortDuration
                                        }
                                    }
                                }

                                DankActionButton {
                                    id: btnAll
                                    anchors.centerIn: parent
                                    focus: true
                                    iconName: "apps"
                                    tooltipText: "All"
                                    backgroundColor: parent.isActive ? Theme.primary : Theme.surfaceContainer
                                    iconColor: parent.isActive ? Theme.primaryText : Theme.surfaceText
                                    onClicked: root.filterType = ""
                                    Keys.onTabPressed: event => {
                                        root.advanceTab();
                                        event.accepted = true;
                                    }
                                    Keys.onBacktabPressed: event => {
                                        root.reverseTab();
                                        event.accepted = true;
                                    }
                                }

                                Rectangle {
                                    anchors.top: btnAll.bottom
                                    anchors.topMargin: 4
                                    anchors.horizontalCenter: btnAll.horizontalCenter
                                    width: btnAll.width * 0.6
                                    height: 3
                                    radius: 2
                                    color: parent.isActive ? parent.accentColor : "transparent"
                                    opacity: parent.isActive ? 1.0 : 0
                                }

                                Item {
                                    visible: parent.itemCount > 0
                                    anchors {
                                        left: btnAll.left
                                        top: btnAll.top
                                        leftMargin: -Theme.fontSizeSmall * 0.55
                                        topMargin: -Theme.fontSizeSmall * 0.25
                                    }
                                    width: Math.max(badgeAll.implicitWidth + 2, Theme.fontSizeTiny * 2)
                                    height: Math.max(badgeAll.implicitHeight + Theme.spacingXS, Theme.fontSizeTiny * 2)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.min(Theme.cornerRadius, width / 2)
                                        color: parent.parent.isActive ? Theme.primary : Theme.surfaceContainerHighest
                                        scale: parent.parent.parent.isActive ? 1.0 : 0.85
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                        Behavior on color {
                                            enabled: true
                                            ColorAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.InOutCubic
                                            }
                                        }
                                    }

                                    StyledText {
                                        id: badgeAll
                                        anchors.centerIn: parent
                                        text: parent.parent.itemCount > 99 ? "99+" : parent.parent.itemCount
                                        font.pixelSize: Theme.fontSizeSmall * 0.75
                                        font.bold: true
                                        color: Theme.surfaceText
                                    }
                                }
                            }

                            // --- TEXT ---
                            Item {
                                readonly property string fType: "Text"
                                readonly property color accentColor: Theme.primary
                                readonly property color accentFgColor: Theme.primaryText
                                readonly property bool isActive: root.filterType === fType
                                readonly property int itemCount: {
                                    const all = pluginApi?.mainInstance?.items || [];
                                    return all.filter(i => (pluginApi?.mainInstance?.getItemType(i) || "Text") === "Text").length;
                                }
                                readonly property bool keyboardFocus: categoryFocus.activeFocus && root.categoryIndex === 1
                                width: btnText.width + Theme.fontSizeSmall
                                height: btnText.height + Theme.fontSizeSmall + 8

                                Rectangle {
                                    anchors.centerIn: btnText
                                    width: btnText.width + 8
                                    height: btnText.height + 8
                                    radius: (btnText.height + 8) / 2
                                    color: "transparent"
                                    border.width: parent.keyboardFocus ? 2 : 0
                                    border.color: Theme.primary
                                    z: -1
                                    opacity: parent.keyboardFocus ? 1 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.shortDuration
                                        }
                                    }
                                }

                                DankActionButton {
                                    id: btnText
                                    anchors.centerIn: parent
                                    iconName: "format_align_left"
                                    tooltipText: "Text"
                                    backgroundColor: parent.isActive ? Theme.primary : Theme.surfaceContainer
                                    iconColor: parent.isActive ? Theme.primaryText : Theme.surfaceText
                                    onClicked: root.filterType = "Text"
                                    Keys.onTabPressed: event => {
                                        root.advanceTab();
                                        event.accepted = true;
                                    }
                                    Keys.onBacktabPressed: event => {
                                        root.reverseTab();
                                        event.accepted = true;
                                    }
                                }

                                Rectangle {
                                    anchors.top: btnText.bottom
                                    anchors.topMargin: 4
                                    anchors.horizontalCenter: btnText.horizontalCenter
                                    width: btnText.width * 0.6
                                    height: 3
                                    radius: 2
                                    color: parent.isActive ? parent.accentColor : "transparent"
                                    opacity: parent.isActive ? 1.0 : 0
                                }

                                Item {
                                    visible: parent.itemCount > 0
                                    anchors {
                                        left: btnText.left
                                        top: btnText.top
                                        leftMargin: -Theme.fontSizeSmall * 0.55
                                        topMargin: -Theme.fontSizeSmall * 0.25
                                    }
                                    width: Math.max(badgeText.implicitWidth + 2, Theme.fontSizeTiny * 2)
                                    height: Math.max(badgeText.implicitHeight + Theme.spacingXS, Theme.fontSizeTiny * 2)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.min(Theme.cornerRadius, width / 2)
                                        color: parent.parent.isActive ? Theme.primary : Theme.surfaceContainerHighest
                                        scale: parent.parent.parent.isActive ? 1.0 : 0.85
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                        Behavior on color {
                                            enabled: true
                                            ColorAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.InOutCubic
                                            }
                                        }
                                    }
                                    StyledText {
                                        id: badgeText
                                        anchors.centerIn: parent
                                        text: parent.parent.itemCount > 99 ? "99+" : parent.parent.itemCount
                                        font.pixelSize: Theme.fontSizeSmall * 0.75
                                        font.bold: true
                                        color: Theme.surfaceText
                                    }
                                }
                            }

                            // --- IMAGE ---
                            Item {
                                readonly property string fType: "Image"
                                readonly property color accentColor: Theme.secondary
                                readonly property color accentFgColor: Theme.surfaceText
                                readonly property bool isActive: root.filterType === fType
                                readonly property int itemCount: {
                                    const all = pluginApi?.mainInstance?.items || [];
                                    return all.filter(i => (pluginApi?.mainInstance?.getItemType(i) || "Text") === "Image").length;
                                }
                                readonly property bool keyboardFocus: categoryFocus.activeFocus && root.categoryIndex === 2
                                width: btnImage.width + Theme.fontSizeSmall
                                height: btnImage.height + Theme.fontSizeSmall + 8

                                Rectangle {
                                    anchors.centerIn: btnImage
                                    width: btnImage.width + 8
                                    height: btnImage.height + 8
                                    radius: (btnImage.height + 8) / 2
                                    color: "transparent"
                                    border.width: parent.keyboardFocus ? 2 : 0
                                    border.color: Theme.primary
                                    z: -1
                                    opacity: parent.keyboardFocus ? 1 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.shortDuration
                                        }
                                    }
                                }

                                DankActionButton {
                                    id: btnImage
                                    anchors.centerIn: parent
                                    iconName: "image"
                                    tooltipText: "Images"
                                    backgroundColor: parent.isActive ? Theme.secondary : Theme.surfaceContainer
                                    iconColor: parent.isActive ? Theme.primaryText : Theme.surfaceText
                                    onClicked: root.filterType = "Image"
                                    Keys.onTabPressed: event => {
                                        root.advanceTab();
                                        event.accepted = true;
                                    }
                                    Keys.onBacktabPressed: event => {
                                        root.reverseTab();
                                        event.accepted = true;
                                    }
                                }

                                Rectangle {
                                    anchors.top: btnImage.bottom
                                    anchors.topMargin: 4
                                    anchors.horizontalCenter: btnImage.horizontalCenter
                                    width: btnImage.width * 0.6
                                    height: 3
                                    radius: 2
                                    color: parent.isActive ? parent.accentColor : "transparent"
                                    opacity: parent.isActive ? 1.0 : 0
                                }

                                Item {
                                    visible: parent.itemCount > 0
                                    anchors {
                                        left: btnImage.left
                                        top: btnImage.top
                                        leftMargin: -Theme.fontSizeSmall * 0.55
                                        topMargin: -Theme.fontSizeSmall * 0.25
                                    }
                                    width: Math.max(badgeImage.implicitWidth + 2, Theme.fontSizeTiny * 2)
                                    height: Math.max(badgeImage.implicitHeight + Theme.spacingXS, Theme.fontSizeTiny * 2)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.min(Theme.cornerRadius, width / 2)
                                        color: parent.parent.isActive ? Theme.primary : Theme.surfaceContainerHighest
                                        scale: parent.parent.parent.isActive ? 1.0 : 0.85
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                        Behavior on color {
                                            enabled: true
                                            ColorAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.InOutCubic
                                            }
                                        }
                                    }
                                    StyledText {
                                        id: badgeImage
                                        anchors.centerIn: parent
                                        text: parent.parent.itemCount > 99 ? "99+" : parent.parent.itemCount
                                        font.pixelSize: Theme.fontSizeSmall * 0.75
                                        font.bold: true
                                        color: Theme.surfaceText
                                    }
                                }
                            }

                            // --- COLOR ---
                            Item {
                                readonly property string fType: "Color"
                                readonly property color accentColor: Theme.secondary
                                readonly property color accentFgColor: Theme.surfaceText
                                readonly property bool isActive: root.filterType === fType
                                readonly property int itemCount: {
                                    const all = pluginApi?.mainInstance?.items || [];
                                    return all.filter(i => (pluginApi?.mainInstance?.getItemType(i) || "Text") === "Color").length;
                                }
                                readonly property bool keyboardFocus: categoryFocus.activeFocus && root.categoryIndex === 3
                                width: btnColorFilter.width + Theme.fontSizeSmall
                                height: btnColorFilter.height + Theme.fontSizeSmall + 8

                                Rectangle {
                                    anchors.centerIn: btnColorFilter
                                    width: btnColorFilter.width + 8
                                    height: btnColorFilter.height + 8
                                    radius: (btnColorFilter.height + 8) / 2
                                    color: "transparent"
                                    border.width: parent.keyboardFocus ? 2 : 0
                                    border.color: Theme.primary
                                    z: -1
                                    opacity: parent.keyboardFocus ? 1 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.shortDuration
                                        }
                                    }
                                }

                                DankActionButton {
                                    id: btnColorFilter
                                    anchors.centerIn: parent
                                    iconName: "palette"
                                    tooltipText: "Colors"
                                    backgroundColor: parent.isActive ? Theme.secondary : Theme.surfaceContainer
                                    iconColor: parent.isActive ? Theme.primaryText : Theme.surfaceText
                                    onClicked: root.filterType = "Color"
                                    Keys.onTabPressed: event => {
                                        root.advanceTab();
                                        event.accepted = true;
                                    }
                                    Keys.onBacktabPressed: event => {
                                        root.reverseTab();
                                        event.accepted = true;
                                    }
                                }

                                Rectangle {
                                    anchors.top: btnColorFilter.bottom
                                    anchors.topMargin: 4
                                    anchors.horizontalCenter: btnColorFilter.horizontalCenter
                                    width: btnColorFilter.width * 0.6
                                    height: 3
                                    radius: 2
                                    color: parent.isActive ? parent.accentColor : "transparent"
                                    opacity: parent.isActive ? 1.0 : 0
                                }

                                Item {
                                    visible: parent.itemCount > 0
                                    anchors {
                                        left: btnColorFilter.left
                                        top: btnColorFilter.top
                                        leftMargin: -Theme.fontSizeSmall * 0.55
                                        topMargin: -Theme.fontSizeSmall * 0.25
                                    }
                                    width: Math.max(badgeColorFilter.implicitWidth + 2, Theme.fontSizeTiny * 2)
                                    height: Math.max(badgeColorFilter.implicitHeight + Theme.spacingXS, Theme.fontSizeTiny * 2)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.min(Theme.cornerRadius, width / 2)
                                        color: parent.parent.isActive ? Theme.primary : Theme.surfaceContainerHighest
                                        scale: parent.parent.parent.isActive ? 1.0 : 0.85
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                        Behavior on color {
                                            enabled: true
                                            ColorAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.InOutCubic
                                            }
                                        }
                                    }
                                    StyledText {
                                        id: badgeColorFilter
                                        anchors.centerIn: parent
                                        text: parent.parent.itemCount > 99 ? "99+" : parent.parent.itemCount
                                        font.pixelSize: Theme.fontSizeSmall * 0.75
                                        font.bold: true
                                        color: Theme.surfaceText
                                    }
                                }
                            }

                            // --- LINK ---
                            Item {
                                readonly property string fType: "Link"
                                readonly property color accentColor: Theme.primary
                                readonly property color accentFgColor: Theme.primaryText
                                readonly property bool isActive: root.filterType === fType
                                readonly property int itemCount: {
                                    const all = pluginApi?.mainInstance?.items || [];
                                    return all.filter(i => (pluginApi?.mainInstance?.getItemType(i) || "Text") === "Link").length;
                                }
                                readonly property bool keyboardFocus: categoryFocus.activeFocus && root.categoryIndex === 4
                                width: btnLink.width + Theme.fontSizeSmall
                                height: btnLink.height + Theme.fontSizeSmall + 8

                                Rectangle {
                                    anchors.centerIn: btnLink
                                    width: btnLink.width + 8
                                    height: btnLink.height + 8
                                    radius: (btnLink.height + 8) / 2
                                    color: "transparent"
                                    border.width: parent.keyboardFocus ? 2 : 0
                                    border.color: Theme.primary
                                    z: -1
                                    opacity: parent.keyboardFocus ? 1 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.shortDuration
                                        }
                                    }
                                }

                                DankActionButton {
                                    id: btnLink
                                    anchors.centerIn: parent
                                    iconName: "link"
                                    tooltipText: "Links"
                                    backgroundColor: parent.isActive ? Theme.primary : Theme.surfaceContainer
                                    iconColor: parent.isActive ? Theme.primaryText : Theme.surfaceText
                                    onClicked: root.filterType = "Link"
                                    Keys.onTabPressed: event => {
                                        root.advanceTab();
                                        event.accepted = true;
                                    }
                                    Keys.onBacktabPressed: event => {
                                        root.reverseTab();
                                        event.accepted = true;
                                    }
                                }

                                Rectangle {
                                    anchors.top: btnLink.bottom
                                    anchors.topMargin: 4
                                    anchors.horizontalCenter: btnLink.horizontalCenter
                                    width: btnLink.width * 0.6
                                    height: 3
                                    radius: 2
                                    color: parent.isActive ? parent.accentColor : "transparent"
                                    opacity: parent.isActive ? 1.0 : 0
                                }

                                Item {
                                    visible: parent.itemCount > 0
                                    anchors {
                                        left: btnLink.left
                                        top: btnLink.top
                                        leftMargin: -Theme.fontSizeSmall * 0.55
                                        topMargin: -Theme.fontSizeSmall * 0.25
                                    }
                                    width: Math.max(badgeLink.implicitWidth + 2, Theme.fontSizeTiny * 2)
                                    height: Math.max(badgeLink.implicitHeight + Theme.spacingXS, Theme.fontSizeTiny * 2)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.min(Theme.cornerRadius, width / 2)
                                        color: parent.parent.isActive ? Theme.primary : Theme.surfaceContainerHighest
                                        scale: parent.parent.parent.isActive ? 1.0 : 0.85
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                        Behavior on color {
                                            enabled: true
                                            ColorAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.InOutCubic
                                            }
                                        }
                                    }
                                    StyledText {
                                        id: badgeLink
                                        anchors.centerIn: parent
                                        text: parent.parent.itemCount > 99 ? "99+" : parent.parent.itemCount
                                        font.pixelSize: Theme.fontSizeSmall * 0.75
                                        font.bold: true
                                        color: Theme.surfaceText
                                    }
                                }
                            }

                            // --- CODE ---
                            Item {
                                readonly property string fType: "Code"
                                readonly property color accentColor: Theme.secondary
                                readonly property color accentFgColor: Theme.surfaceText
                                readonly property bool isActive: root.filterType === fType
                                readonly property int itemCount: {
                                    const all = pluginApi?.mainInstance?.items || [];
                                    return all.filter(i => (pluginApi?.mainInstance?.getItemType(i) || "Text") === "Code").length;
                                }
                                readonly property bool keyboardFocus: categoryFocus.activeFocus && root.categoryIndex === 5
                                width: btnCode.width + Theme.fontSizeSmall
                                height: btnCode.height + Theme.fontSizeSmall + 8

                                Rectangle {
                                    anchors.centerIn: btnCode
                                    width: btnCode.width + 8
                                    height: btnCode.height + 8
                                    radius: (btnCode.height + 8) / 2
                                    color: "transparent"
                                    border.width: parent.keyboardFocus ? 2 : 0
                                    border.color: Theme.primary
                                    z: -1
                                    opacity: parent.keyboardFocus ? 1 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.shortDuration
                                        }
                                    }
                                }

                                DankActionButton {
                                    id: btnCode
                                    anchors.centerIn: parent
                                    iconName: "code"
                                    tooltipText: "Code"
                                    backgroundColor: parent.isActive ? Theme.secondary : Theme.surfaceContainer
                                    iconColor: parent.isActive ? Theme.primaryText : Theme.surfaceText
                                    onClicked: root.filterType = "Code"
                                    Keys.onTabPressed: event => {
                                        root.advanceTab();
                                        event.accepted = true;
                                    }
                                    Keys.onBacktabPressed: event => {
                                        root.reverseTab();
                                        event.accepted = true;
                                    }
                                }

                                Rectangle {
                                    anchors.top: btnCode.bottom
                                    anchors.topMargin: 4
                                    anchors.horizontalCenter: btnCode.horizontalCenter
                                    width: btnCode.width * 0.6
                                    height: 3
                                    radius: 2
                                    color: parent.isActive ? parent.accentColor : "transparent"
                                    opacity: parent.isActive ? 1.0 : 0
                                }

                                Item {
                                    visible: parent.itemCount > 0
                                    anchors {
                                        left: btnCode.left
                                        top: btnCode.top
                                        leftMargin: -Theme.fontSizeSmall * 0.55
                                        topMargin: -Theme.fontSizeSmall * 0.25
                                    }
                                    width: Math.max(badgeCode.implicitWidth + 2, Theme.fontSizeTiny * 2)
                                    height: Math.max(badgeCode.implicitHeight + Theme.spacingXS, Theme.fontSizeTiny * 2)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.min(Theme.cornerRadius, width / 2)
                                        color: parent.parent.isActive ? Theme.primary : Theme.surfaceContainerHighest
                                        scale: parent.parent.parent.isActive ? 1.0 : 0.85
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                        Behavior on color {
                                            enabled: true
                                            ColorAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.InOutCubic
                                            }
                                        }
                                    }
                                    StyledText {
                                        id: badgeCode
                                        anchors.centerIn: parent
                                        text: parent.parent.itemCount > 99 ? "99+" : parent.parent.itemCount
                                        font.pixelSize: Theme.fontSizeSmall * 0.75
                                        font.bold: true
                                        color: Theme.surfaceText
                                    }
                                }
                            }

                            // --- EMOJI ---
                            Item {
                                readonly property string fType: "Emoji"
                                readonly property color accentColor: Theme.primary
                                readonly property color accentFgColor: Theme.primaryText
                                readonly property bool isActive: root.filterType === fType
                                readonly property int itemCount: {
                                    const all = pluginApi?.mainInstance?.items || [];
                                    return all.filter(i => (pluginApi?.mainInstance?.getItemType(i) || "Text") === "Emoji").length;
                                }
                                readonly property bool keyboardFocus: categoryFocus.activeFocus && root.categoryIndex === 6
                                width: btnEmoji.width + Theme.fontSizeSmall
                                height: btnEmoji.height + Theme.fontSizeSmall + 8

                                Rectangle {
                                    anchors.centerIn: btnEmoji
                                    width: btnEmoji.width + 8
                                    height: btnEmoji.height + 8
                                    radius: (btnEmoji.height + 8) / 2
                                    color: "transparent"
                                    border.width: parent.keyboardFocus ? 2 : 0
                                    border.color: Theme.primary
                                    z: -1
                                    opacity: parent.keyboardFocus ? 1 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.shortDuration
                                        }
                                    }
                                }

                                DankActionButton {
                                    id: btnEmoji
                                    anchors.centerIn: parent
                                    iconName: "sentiment_satisfied"
                                    tooltipText: "Emoji"
                                    backgroundColor: parent.isActive ? Theme.primary : Theme.surfaceContainer
                                    iconColor: parent.isActive ? Theme.primaryText : Theme.surfaceText
                                    onClicked: root.filterType = "Emoji"
                                    Keys.onTabPressed: event => {
                                        root.advanceTab();
                                        event.accepted = true;
                                    }
                                    Keys.onBacktabPressed: event => {
                                        root.reverseTab();
                                        event.accepted = true;
                                    }
                                }

                                Rectangle {
                                    anchors.top: btnEmoji.bottom
                                    anchors.topMargin: 4
                                    anchors.horizontalCenter: btnEmoji.horizontalCenter
                                    width: btnEmoji.width * 0.6
                                    height: 3
                                    radius: 2
                                    color: parent.isActive ? parent.accentColor : "transparent"
                                    opacity: parent.isActive ? 1.0 : 0
                                }

                                Item {
                                    visible: parent.itemCount > 0
                                    anchors {
                                        left: btnEmoji.left
                                        top: btnEmoji.top
                                        leftMargin: -Theme.fontSizeSmall * 0.55
                                        topMargin: -Theme.fontSizeSmall * 0.25
                                    }
                                    width: Math.max(badgeEmoji.implicitWidth + 2, Theme.fontSizeTiny * 2)
                                    height: Math.max(badgeEmoji.implicitHeight + Theme.spacingXS, Theme.fontSizeTiny * 2)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.min(Theme.cornerRadius, width / 2)
                                        color: parent.parent.isActive ? Theme.primary : Theme.surfaceContainerHighest
                                        scale: parent.parent.parent.isActive ? 1.0 : 0.85
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                        Behavior on color {
                                            enabled: true
                                            ColorAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.InOutCubic
                                            }
                                        }
                                    }
                                    StyledText {
                                        id: badgeEmoji
                                        anchors.centerIn: parent
                                        text: parent.parent.itemCount > 99 ? "99+" : parent.parent.itemCount
                                        font.pixelSize: Theme.fontSizeSmall * 0.75
                                        font.bold: true
                                        color: Theme.surfaceText
                                    }
                                }
                            }

                            // --- FILE ---
                            Item {
                                readonly property string fType: "File"
                                readonly property color accentColor: Theme.secondary
                                readonly property color accentFgColor: Theme.surfaceText
                                readonly property bool isActive: root.filterType === fType
                                readonly property int itemCount: {
                                    const all = pluginApi?.mainInstance?.items || [];
                                    return all.filter(i => (pluginApi?.mainInstance?.getItemType(i) || "Text") === "File").length;
                                }
                                readonly property bool keyboardFocus: categoryFocus.activeFocus && root.categoryIndex === 7
                                width: btnFile.width + Theme.fontSizeSmall
                                height: btnFile.height + Theme.fontSizeSmall + 8

                                Rectangle {
                                    anchors.centerIn: btnFile
                                    width: btnFile.width + 8
                                    height: btnFile.height + 8
                                    radius: (btnFile.height + 8) / 2
                                    color: "transparent"
                                    border.width: parent.keyboardFocus ? 2 : 0
                                    border.color: Theme.primary
                                    z: -1
                                    opacity: parent.keyboardFocus ? 1 : 0
                                    Behavior on opacity {
                                        NumberAnimation {
                                            duration: Theme.shortDuration
                                        }
                                    }
                                }

                                DankActionButton {
                                    id: btnFile
                                    anchors.centerIn: parent
                                    iconName: "description"
                                    tooltipText: "Files"
                                    backgroundColor: parent.isActive ? Theme.secondary : Theme.surfaceContainer
                                    iconColor: parent.isActive ? Theme.primaryText : Theme.surfaceText
                                    onClicked: root.filterType = "File"
                                    Keys.onTabPressed: event => {
                                        root.advanceTab();
                                        event.accepted = true;
                                    }
                                    Keys.onBacktabPressed: event => {
                                        root.reverseTab();
                                        event.accepted = true;
                                    }
                                }

                                Rectangle {
                                    anchors.top: btnFile.bottom
                                    anchors.topMargin: 4
                                    anchors.horizontalCenter: btnFile.horizontalCenter
                                    width: btnFile.width * 0.6
                                    height: 3
                                    radius: 2
                                    color: parent.isActive ? parent.accentColor : "transparent"
                                    opacity: parent.isActive ? 1.0 : 0
                                }

                                Item {
                                    visible: parent.itemCount > 0
                                    anchors {
                                        left: btnFile.left
                                        top: btnFile.top
                                        leftMargin: -Theme.fontSizeSmall * 0.55
                                        topMargin: -Theme.fontSizeSmall * 0.25
                                    }
                                    width: Math.max(badgeFile.implicitWidth + 2, Theme.fontSizeTiny * 2)
                                    height: Math.max(badgeFile.implicitHeight + Theme.spacingXS, Theme.fontSizeTiny * 2)

                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Math.min(Theme.cornerRadius, width / 2)
                                        color: parent.parent.isActive ? Theme.primary : Theme.surfaceContainerHighest
                                        scale: parent.parent.parent.isActive ? 1.0 : 0.85
                                        Behavior on scale {
                                            NumberAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.OutBack
                                            }
                                        }
                                        Behavior on color {
                                            enabled: true
                                            ColorAnimation {
                                                duration: Theme.shortDuration
                                                easing.type: Easing.InOutCubic
                                            }
                                        }
                                    }
                                    StyledText {
                                        id: badgeFile
                                        anchors.centerIn: parent
                                        text: parent.parent.itemCount > 99 ? "99+" : parent.parent.itemCount
                                        font.pixelSize: Theme.fontSizeSmall * 0.75
                                        font.bold: true
                                        color: Theme.surfaceText
                                    }
                                }
                            }
                        } // End filter RowLayout
                    } // End categoryFocus

                    Rectangle {
                        Layout.preferredWidth: 1
                        Layout.preferredHeight: 24
                        Layout.alignment: Qt.AlignVCenter
                        color: Theme.outline
                        opacity: 0.5
                    }

                    DankButton {
                        focus: true
                        text: "Clear All"
                        iconName: "delete"
                        Layout.alignment: Qt.AlignVCenter
                        Layout.topMargin: -2 * 1
                        onClicked: {
                            clearConfirmDialog.show("Clear Clipboard History?", "This will remove all non-pinned clipboard history items. This action cannot be undone.", function () {
                                pluginApi?.mainInstance?.wipeAll();
                            }, function () {});
                        }
                    }
                } // End header RowLayout

                ListView {
                    id: listView
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    orientation: ListView.Horizontal
                    spacing: Theme.spacingM
                    clip: true
                    header: Item {
                        width: Theme.spacingS
                    }
                    footer: Item {
                        width: Theme.spacingS
                    }
                    currentIndex: root.selectedIndex
                    focus: false

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                        onWheel: wheel => {
                            listView.flick(wheel.angleDelta.y * 12, 0);
                            wheel.accepted = true;
                        }
                    }

                    model: root.filteredItems

                    function updateVisibleDecode() {
                        if (!(root.pluginApi?.pluginSettings?.enableFullTextDecode ?? false))
                            return;
                        const modelItems = root.filteredItems || [];
                        if (modelItems.length === 0)
                            return;
                        if (orientation === ListView.Horizontal) {
                            const y = height / 2;
                            let first = indexAt(contentX + 1, y);
                            let last = indexAt(contentX + width - 1, y);
                            if (first < 0)
                                first = 0;
                            if (last < 0)
                                last = modelItems.length - 1;
                            root.pluginApi?.mainInstance?.queueTextDecodesRange(modelItems, first, last);
                        } else {
                            const x = width / 2;
                            let first = indexAt(x, contentY + 1);
                            let last = indexAt(x, contentY + height - 1);
                            if (first < 0)
                                first = 0;
                            if (last < 0)
                                last = modelItems.length - 1;
                            root.pluginApi?.mainInstance?.queueTextDecodesRange(modelItems, first, last);
                        }
                    }

                    onContentXChanged: updateVisibleDecode()
                    onContentYChanged: updateVisibleDecode()
                    onWidthChanged: updateVisibleDecode()
                    onHeightChanged: updateVisibleDecode()
                    onCountChanged: {
                        root.applyPendingSelectionReset();
                        updateVisibleDecode();
                    }
                    Component.onCompleted: Qt.callLater(updateVisibleDecode)

                    Keys.onUpPressed: {
                        searchInput.forceActiveFocus();
                    }
                    Keys.onLeftPressed: {
                        if (count > 0) {
                            root.selectedIndex = Math.max(0, root.selectedIndex - 1);
                            positionViewAtIndex(root.selectedIndex, ListView.Contain);
                        }
                    }
                    Keys.onRightPressed: {
                        if (count > 0) {
                            root.selectedIndex = Math.min(count - 1, root.selectedIndex + 1);
                            positionViewAtIndex(root.selectedIndex, ListView.Contain);
                        }
                    }
                    Keys.onReturnPressed: {
                        if (count > 0 && root.selectedIndex >= 0 && root.selectedIndex < count) {
                            const item = root.filteredItems[root.selectedIndex];
                            if (item) {
                                root.pluginApi?.mainInstance?.copyToClipboard(item.id);
                                if (root.pluginApi) {
                                    root.pluginApi.closePanel(screen);
                                    root.scheduleResetSelectionAfterPasteClose();
                                    const enterPaste = root.pluginApi?.pluginSettings?.autoPasteOnEnterSelect ?? false;
                                    if (enterPaste) {
                                        root.pluginApi.mainInstance?.triggerAutoPaste();
                                    }
                                }
                            }
                        }
                    }
                    Keys.onTabPressed: event => {
                        root.advanceTab();
                        event.accepted = true;
                    }
                    Keys.onDeletePressed: {
                        if (count > 0 && root.selectedIndex >= 0 && root.selectedIndex < count) {
                            const item = root.filteredItems[root.selectedIndex];
                            if (item) {
                                root.pluginApi?.mainInstance?.deleteById(item.id);
                                if (root.selectedIndex >= count - 1) {
                                    root.selectedIndex = Math.max(0, count - 2);
                                }
                            }
                        }
                    }
                    Keys.onEscapePressed: {
                        if (root.pluginApi) {
                            root.pluginApi.closePanel(screen);
                        }
                    }
                    Keys.onBacktabPressed: event => {
                        root.reverseTab();
                        event.accepted = true;
                    }
                    Keys.onPressed: event => {
                        if (event.key >= Qt.Key_0 && event.key <= Qt.Key_9) {
                            const filterMap = {
                                [Qt.Key_1]: "",
                                [Qt.Key_2]: "Text",
                                [Qt.Key_3]: "Image",
                                [Qt.Key_4]: "Color",
                                [Qt.Key_5]: "Link",
                                [Qt.Key_6]: "Code",
                                [Qt.Key_7]: "Emoji",
                                [Qt.Key_8]: "File"
                            };
                            if (filterMap.hasOwnProperty(event.key)) {
                                root.filterType = filterMap[event.key];
                                event.accepted = true;
                            }
                        }
                    }

                    delegate: ClipboardCard {
                        clipboardItem: modelData
                        pluginApi: root.pluginApi
                        screen: root.currentScreen
                        panelRoot: root
                        fixedHeight: listView.height
                        selected: listView.activeFocus && index === root.selectedIndex
                        enableTodoIntegration: pluginApi?.pluginSettings?.todoEnabled ?? true
                        isPinned: {
                            const rev = root.pluginApi?.mainInstance?.pinnedRevision || 0;
                            const pinnedItems = root.pluginApi?.mainInstance?.pinnedItems || [];
                            return pinnedItems.some(p => p.id === clipboardId);
                        }
                        onClicked: {
                            root.selectedIndex = index;
                            root.pluginApi?.mainInstance?.copyToClipboard(clipboardId);
                            if (root.pluginApi) {
                                root.pluginApi.closePanel(screen);
                                root.scheduleResetSelectionAfterPasteClose();
                                const autoPaste = root.pluginApi.pluginSettings?.autoPasteOnClick ?? false;
                                const rmbOnly = root.pluginApi.pluginSettings?.autoPasteOnRightClick ?? false;
                                if (autoPaste && !rmbOnly) {
                                    root.pluginApi.mainInstance?.triggerAutoPaste();
                                }
                            }
                        }

                        onRightClicked: {
                            root.selectedIndex = index;
                            const autoPaste = root.pluginApi?.pluginSettings?.autoPasteOnClick ?? false;
                            const rmbOnly = root.pluginApi?.pluginSettings?.autoPasteOnRightClick ?? false;
                            if (autoPaste && rmbOnly) {
                                root.pluginApi?.mainInstance?.copyToClipboard(clipboardId);
                                if (root.pluginApi) {
                                    root.pluginApi.closePanel(screen);
                                    root.scheduleResetSelectionAfterPasteClose();
                                    root.pluginApi.mainInstance?.triggerAutoPaste();
                                }
                            }
                        }

                        onDeleteClicked: {
                            root.pluginApi?.mainInstance?.deleteById(clipboardId);
                        }

                        onPinClicked: {
                            if (isPinned) {
                                root.pluginApi?.mainInstance?.unpinItem(clipboardId);
                                ToastService.showInfo("Item unpinned");
                            } else {
                                const pinnedItems = root.pluginApi?.mainInstance?.pinnedItems || [];
                                if (pinnedItems.length >= 100) {
                                    ToastService.showWarning(("Maximum {max} pinned items reached").replace("{max}", "100"));
                                } else {
                                    root.pluginApi?.mainInstance?.pinItem(clipboardId);
                                    ToastService.showInfo("Item pinned");
                                }
                            }
                        }

                        onAddToTodoClicked: {
                            if (preview) {
                                root.pluginApi?.mainInstance?.addTodoWithText(preview.substring(0, 200), 0);
                            }
                        }
                    }

                    StyledText {
                        anchors.centerIn: parent
                        visible: listView.count === 0
                        text: root.filterType || root.searchText ? ("No matching items") : ("Clipboard is empty")
                        color: Theme.surfaceVariantText
                    }
                } // End ListView
            } // End ColumnLayout
        } // End clipboardPanel

        // NOTECARDS PANEL - Middle space (above clipboard)
        Item {
            id: noteCardsPanel
            visible: root.activeTab === "notes" && (pluginApi?.pluginSettings?.notecardsEnabled ?? true)
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: clipboardPanel.top
            anchors.bottomMargin: Theme.spacingM

            NoteCardsPanel {
                id: notecardsPanelInstance
                anchors.fill: parent
                pluginApi: root.pluginApi
                screen: root.currentScreen
            }
        } // End noteCardsPanel

        // KANBAN PANEL - Middle space (above clipboard)
        Item {
            id: kanbanPanel
            visible: root.activeTab === "kanban"
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: clipboardPanel.top
            anchors.bottomMargin: Theme.spacingM

            KanbanBoard {
                anchors.fill: parent
                pluginApi: root.pluginApi
                screen: root.currentScreen
            }
        } // End kanbanPanel
    } // End mainContainer

    // Tab switcher - top center
    Rectangle {
        id: viewTabSwitcher
        visible: !root.emojiStandaloneLaunch
        z: 50
        anchors.horizontalCenter: parent.horizontalCenter
        y: 16
        width: 240
        height: 40
        radius: Theme.cornerRadius
        color: Theme.withAlpha(Theme.surfaceContainerHigh, 0.96)
        border.width: 1
        border.color: Theme.outline

        RowLayout {
            anchors.fill: parent
            anchors.margins: 3
            spacing: 2

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Math.max(4, Theme.cornerRadius - 4)
                color: root.activeTab === "notes" ? Theme.primary : "transparent"

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    DankIcon {
                        name: "sticky_note_2"
                        size: 16
                        color: root.activeTab === "notes" ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        text: "Notes"
                        font.pixelSize: Theme.fontSizeSmall
                        font.bold: root.activeTab === "notes"
                        color: root.activeTab === "notes" ? Theme.onPrimary : Theme.surfaceText
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activeTab = "notes"
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: Math.max(4, Theme.cornerRadius - 4)
                color: root.activeTab === "kanban" ? Theme.primary : "transparent"

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    DankIcon {
                        name: "view_kanban"
                        size: 16
                        color: root.activeTab === "kanban" ? Theme.onPrimary : Theme.surfaceText
                    }

                    StyledText {
                        text: "Kanban"
                        font.pixelSize: Theme.fontSizeSmall
                        font.bold: root.activeTab === "kanban"
                        color: root.activeTab === "kanban" ? Theme.onPrimary : Theme.surfaceText
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activeTab = "kanban"
                }
            }
        }
    }

    Component.onCompleted: {
        selectedIndex = 0;
        filterType = "";
        searchText = "";
        pluginApi?.mainInstance?.list(screen?.width || 100);
        listView.forceActiveFocus();
    }
}
