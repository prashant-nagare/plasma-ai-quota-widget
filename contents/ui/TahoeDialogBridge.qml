import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.mac.tahoe.launcher as Tahoe
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasmoid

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
            readonly property string appearanceCfg: Plasmoid.configuration.themeAppearance
            readonly property bool systemLight: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor) === Kirigami.ColorUtils.Dark
            readonly property bool lightMode: appearanceCfg === "light" || (appearanceCfg === "auto" && systemLight)
            readonly property color inkColor: lightMode ? "#121216" : "#ffffff"
            readonly property real configuredRadius: Math.max(12, Math.min(28, Plasmoid.configuration.glassCornerRadius))
            readonly property real baseOpacity: Math.max(0.18, Math.min(0.88, Plasmoid.configuration.glassTintOpacity / 100.0 + 0.24))
            readonly property color surfaceFill: lightMode
                ? Qt.rgba(1, 1, 1, dialog.glassSettings.lightOpacity >= 0 ? dialog.glassSettings.lightOpacity : baseOpacity)
                : Qt.rgba(0.06, 0.07, 0.10, dialog.glassSettings.darkOpacity >= 0 ? dialog.glassSettings.darkOpacity : baseOpacity)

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
                radius: popoverWrapper.configuredRadius
                color: popoverWrapper.surfaceFill

                // Subtle macOS Liquid Glass vertical sheen
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Vertical
                        GradientStop {
                            position: 0.0
                            color: Qt.rgba(1, 1, 1, popoverWrapper.lightMode ? 0.30 : 0.12)
                        }
                        GradientStop {
                            position: 0.45
                            color: Qt.rgba(1, 1, 1, popoverWrapper.lightMode ? 0.05 : 0.02)
                        }
                        GradientStop {
                            position: 1.0
                            color: Qt.rgba(1, 1, 1, popoverWrapper.lightMode ? 0.14 : 0.05)
                        }
                    }
                }

                // Luminous Liquid Glass specular rim
                LiquidGlassRim {
                    anchors.fill: parent
                    z: 10
                    cornerRadius: parent.radius
                    lightMode: popoverWrapper.lightMode
                    glowStrength: 0.9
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
