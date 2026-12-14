import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.mac.tahoe.launcher as Tahoe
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
        dialog.togglePrepared();
    }

    function close() {
        dialog.visible = false;
    }

    PlasmaCore.Dialog {
        id: dialog
        type: PlasmaCore.Dialog.AppletPopup
        flags: Qt.WindowStaysOnTopHint
        backgroundHints: PlasmaCore.Dialog.NoBackground
        hideOnWindowDeactivate: true
        visible: false
        visualParent: bridge.visualParentItem
        location: PlasmaCore.Types.Floating

        readonly property Tahoe.GlassSettings glassSettings: Tahoe.GlassSettings {
            window: dialog
            component: "control-center"
        }

        function togglePrepared() {
            if (visible) {
                visible = false;
                return;
            }
            if (controlGlass.cancelOpening()) {
                return;
            }
            controlGlass.claimPanelPopup();
            if (glassSettings.dynamicTinting) {
                controlGlass.prepareOpening();
            } else {
                visible = true;
            }
        }

        readonly property Tahoe.ControlGlass controlGlass: Tahoe.ControlGlass {
            window: dialog
            surfaces: popoverWrapper.surfaces
            maskWindow: true
            onOpeningPrepared: dialog.visible = true
        }

        onVisibleChanged: {
            if (visible) {
                bridge.opened();
                requestActivate();
                popoverView.forceActiveFocus();
            }
        }

        mainItem: Item {
            id: popoverWrapper
            readonly property string contrastProfile: "status.menu"
            readonly property bool lightMode: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor) === Kirigami.ColorUtils.Dark
            readonly property color inkColor: lightMode ? "#111111" : "#ffffff"
            readonly property color surfaceFill: lightMode
                ? Qt.rgba(1, 1, 1, dialog.glassSettings.lightOpacity >= 0 ? dialog.glassSettings.lightOpacity : 0.62)
                : Qt.rgba(0.06, 0.06, 0.08, dialog.glassSettings.darkOpacity >= 0 ? dialog.glassSettings.darkOpacity : 0.56)

            readonly property var surfaces: [{
                x: surfaceRect.x,
                y: surfaceRect.y,
                width: surfaceRect.width,
                height: surfaceRect.height,
                radius: surfaceRect.radius,
                fill: surfaceFill
            }]

            implicitWidth: popoverView.implicitWidth + 44
            implicitHeight: popoverView.implicitHeight + 44

            Rectangle {
                id: surfaceRect
                x: 10
                y: 10
                width: parent.width - 20
                height: parent.height - 20
                radius: 16
                color: popoverWrapper.surfaceFill
                border.width: 0.75
                border.color: popoverWrapper.lightMode ? Qt.rgba(0, 0, 0, 0.10) : Qt.rgba(1, 1, 1, 0.18)

                // Specular top rim highlight matching Tahoe glass
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    height: 1
                    color: Qt.rgba(1, 1, 1, popoverWrapper.lightMode ? 0.5 : 0.22)
                }

                QuotaView {
                    id: popoverView
                    anchors.fill: parent
                    anchors.margins: 12
                    groups: bridge.groups
                    loading: bridge.loading
                    errorText: bridge.errorText
                    stale: bridge.stale
                    fetchedAt: bridge.fetchedAt
                    nowMs: bridge.nowMs
                    inkColor: popoverWrapper.inkColor
                    onRefreshRequested: bridge.refreshRequested()
                    onConfigureRequested: {
                        dialog.visible = false;
                        bridge.configureRequested();
                    }
                }
            }
        }
    }
}
