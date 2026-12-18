import QtQuick
import Quickshell
import qs.Common
import qs.Widgets
import qs.Services
import qs.Modules.Plugins

PluginComponent {
    id: root

    layerNamespacePlugin: "dmsBoard"
    pluginId: "dmsBoard"

    property bool showBarWidget: pluginData.showBarWidget !== undefined ? pluginData.showBarWidget : true

    function updateBarVisibility() {
        if (root.showBarWidget) {
            root.clearVisibilityOverride();
        } else {
            root.setVisibilityOverride(false);
        }
    }

    Component.onCompleted: updateBarVisibility()
    onShowBarWidgetChanged: updateBarVisibility()

    pillClickAction: (x, y, width, section, screen) => {
        PluginService.setGlobalVar(root.pluginId || "dmsBoard", "toggleRequest", {
            at: Date.now(),
            screen: screen?.name || ""
        });
    }

    pillRightClickAction: () => {
        PopoutService.openSettingsWithTab("plugins");
    }

    horizontalBarPill: Component {
        Item {
            implicitWidth: icon.size
            implicitHeight: icon.size

            DankIcon {
                id: icon
                anchors.centerIn: parent
                name: "view_kanban"
                size: Theme.barIconSize(root.barThickness, -4, root.barConfig?.maximizeWidgetIcons, root.barConfig?.iconScale)
                color: Theme.widgetIconColor
            }
        }
    }

    verticalBarPill: Component {
        Item {
            implicitWidth: icon.size
            implicitHeight: icon.size

            DankIcon {
                id: icon
                anchors.centerIn: parent
                name: "view_kanban"
                size: Theme.barIconSize(root.barThickness, -4, root.barConfig?.maximizeWidgetIcons, root.barConfig?.iconScale)
                color: Theme.widgetIconColor
            }
        }
    }
}
