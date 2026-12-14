import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.plasma.core as PlasmaCore

Item {
    id: bridge

    property Item visualParentItem: null
    property var groups: []
    property bool loading: false
    property string errorText: ""
    property bool stale: false
    property double fetchedAt: 0
    property double nowMs: Date.now()

    readonly property alias popupVisible: dialog.visible

    signal refreshRequested()
    signal configureRequested()
    signal opened()

    function togglePrepared() {
        dialog.visible = !dialog.visible;
    }

    function close() {
        dialog.visible = false;
    }

    PlasmaCore.Dialog {
        id: dialog
        type: PlasmaCore.Dialog.AppletPopup
        flags: Qt.WindowStaysOnTopHint
        backgroundHints: PlasmaCore.Dialog.StandardBackground
        hideOnWindowDeactivate: true
        visible: false
        visualParent: bridge.visualParentItem
        location: PlasmaCore.Types.Floating

        onVisibleChanged: {
            if (visible) {
                bridge.opened();
                requestActivate();
                fallbackView.forceActiveFocus();
            }
        }

        mainItem: Item {
            implicitWidth: fallbackView.implicitWidth + 24
            implicitHeight: fallbackView.implicitHeight + 24

            QuotaView {
                id: fallbackView
                anchors.fill: parent
                anchors.margins: 12
                groups: bridge.groups
                loading: bridge.loading
                errorText: bridge.errorText
                stale: bridge.stale
                fetchedAt: bridge.fetchedAt
                nowMs: bridge.nowMs
                inkColor: Kirigami.Theme.textColor
                onRefreshRequested: bridge.refreshRequested()
                onConfigureRequested: {
                    dialog.visible = false;
                    bridge.configureRequested();
                }
            }
        }
    }
}
