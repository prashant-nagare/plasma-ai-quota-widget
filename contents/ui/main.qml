pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.mac.tahoe.launcher as Tahoe
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.plasma.plasmoid
import "QuotaStyle.js" as Style

PlasmoidItem {
    id: root

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: fullRepresentation
    compactRepresentation: null

    readonly property bool inPanel: Plasmoid.formFactor === PlasmaCore.Types.Horizontal
        || Plasmoid.formFactor === PlasmaCore.Types.Vertical

    // Quota state
    property var groups: []
    property bool loading: false
    property string errorText: ""
    property bool stale: false
    property double fetchedAt: 0
    property double nowMs: Date.now()
    property int fetchSeq: 0

    readonly property string scriptPath: Qt.resolvedUrl("../scripts/fetch_quota.py").toString().replace(/^file:\/\//, "")
    readonly property var primaryMetricInfo: Style.pickPrimaryMetric(groups, Plasmoid.configuration.primaryMetric)
    readonly property int primaryPercent: primaryMetricInfo.hasValue ? primaryMetricInfo.percent : -1
    readonly property var windowPair: Style.pickWindowPair(groups, Plasmoid.configuration.bothWindowsScope)

    function colorForPercent(pct, fallbackInk) {
        if (pct < 0) {
            return fallbackInk;
        }
        const warn = Plasmoid.configuration.warningThreshold;
        const crit = Plasmoid.configuration.criticalThreshold;
        const colorMode = Plasmoid.configuration.panelColorMode;
        if (colorMode === "always_semantic") {
            return Style.statusColor(pct, warn, crit);
        }
        if (colorMode === "semantic_low" && pct <= warn) {
            return Style.statusColor(pct, warn, crit);
        }
        return fallbackInk;
    }

    readonly property var firstGroup: groups.length > 0 ? groups[0] : null
    readonly property var secondGroup: groups.length > 1 ? groups[1] : null
    readonly property int firstGroupPercent: firstGroup ? Style.groupLowestPercent(firstGroup) : 100
    readonly property int secondGroupPercent: secondGroup ? Style.groupLowestPercent(secondGroup) : 100

    function shellQuote(arg) {
        return "'" + String(arg).replace(/'/g, "'\"'\"'") + "'";
    }

    function runFetcher(mode) {
        if (mode === "fetch") {
            if (loading) {
                return;
            }
            loading = true;
        }
        fetchSeq += 1;
        const cmdArg = Plasmoid.configuration.agyCommand || "agy";
        const cmd = "python3 " + shellQuote(scriptPath)
            + " --mode " + shellQuote(mode)
            + " --cmd " + shellQuote(cmdArg)
            + " --nonce " + String(fetchSeq);
        execSource.connectSource(cmd);
    }

    function refresh() {
        runFetcher("fetch");
    }

    function applyPayload(rawStdout) {
        if (!rawStdout || !rawStdout.trim()) {
            return;
        }
        try {
            const data = JSON.parse(rawStdout);
            if (Array.isArray(data.groups) && (data.groups.length > 0 || !data.empty)) {
                groups = data.groups;
            }
            if (typeof data.fetched_at === "number" && data.fetched_at > 0) {
                fetchedAt = data.fetched_at;
            }
            stale = !!data.stale;
            errorText = data.error ? String(data.error) : "";
        } catch (e) {
            errorText = "Failed to parse quota response";
        }
    }

    Plasma5Support.DataSource {
        id: execSource
        engine: "executable"
        onNewData: (sourceName, data) => {
            disconnectSource(sourceName);
            const isFetch = sourceName.indexOf("--mode 'fetch'") >= 0 || sourceName.indexOf("--mode fetch") >= 0;
            if (isFetch) {
                root.loading = false;
            }
            const stdoutText = data && data.stdout ? String(data.stdout) : "";
            root.applyPayload(stdoutText);
            root.nowMs = Date.now();
        }
    }

    Timer {
        id: pollTimer
        interval: Math.max(1, Plasmoid.configuration.refreshIntervalMinutes) * 60000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }

    Timer {
        id: clockTimer
        interval: 30000
        running: popup.visible || !root.inPanel
        repeat: true
        onTriggered: root.nowMs = Date.now()
    }

    Component.onCompleted: {
        runFetcher("cache");
        runFetcher("fetch");
    }

    Connections {
        target: Plasmoid
        function onActivated() {
            if (root.inPanel) {
                popup.togglePrepared();
            }
        }
    }

    // Panel representation vs desktop/plasmawindowed representation
    fullRepresentation: RowLayout {
        id: rep
        spacing: 0

        readonly property int padLeft: Math.max(0, Plasmoid.configuration.panelPaddingLeft)
        readonly property int padRight: Math.max(0, Plasmoid.configuration.panelPaddingRight)
        readonly property int innerPad: Math.max(2, Plasmoid.configuration.panelInnerPadding)

        Layout.minimumWidth: root.inPanel ? implicitWidth : 0
        Layout.preferredWidth: implicitWidth
        Layout.maximumWidth: root.inPanel ? implicitWidth : Number.POSITIVE_INFINITY
        Layout.fillWidth: false
        Layout.fillHeight: root.inPanel

        // Outer padding before widget
        Item {
            visible: root.inPanel && rep.padLeft > 0
            Layout.preferredWidth: rep.padLeft
            Layout.minimumWidth: rep.padLeft
            Layout.maximumWidth: rep.padLeft
            Layout.fillHeight: true
        }

        // macOS Tahoe menu bar button
        QQC.AbstractButton {
            id: panelBtn
            visible: root.inPanel
            Layout.preferredWidth: implicitWidth
            Layout.minimumWidth: implicitWidth
            Layout.maximumWidth: implicitWidth
            Layout.fillHeight: true

            readonly property bool inTopBar: Plasmoid.location === PlasmaCore.Types.TopEdge
            readonly property string mode: Plasmoid.configuration.panelDisplayMode
            readonly property bool isBothMode: mode === "both_windows"
            readonly property bool isDualMode: mode === "dual_bars"
            readonly property bool isIconOnly: mode === "icon_only"
            readonly property bool showIcon: isIconOnly || Plasmoid.configuration.showPanelIcon
            readonly property bool showPillBar: !isDualMode && (mode === "icon_percent_bar" || isBothMode)
                && Plasmoid.configuration.showPanelProgressBar
                && Plasmoid.configuration.panelBarStyle === "pill"
            readonly property bool showRingBar: !isDualMode && (mode === "icon_percent_bar" || isBothMode)
                && Plasmoid.configuration.showPanelProgressBar
                && Plasmoid.configuration.panelBarStyle === "ring"
            readonly property bool showPercentText: !isIconOnly && Plasmoid.configuration.showPanelPercent

            readonly property int activePercent: isBothMode ? root.windowPair.lowestPercent : root.primaryPercent
            readonly property color metricColor: root.colorForPercent(activePercent, ink.foreground)
            readonly property color barAccentColor: activePercent >= 0
                ? Style.statusColor(activePercent, Plasmoid.configuration.warningThreshold, Plasmoid.configuration.criticalThreshold)
                : ink.foreground

            implicitWidth: Math.max(30, Math.ceil(panelContent.implicitWidth) + 2 * rep.innerPad)
            implicitHeight: Math.max(24, Math.ceil(panelContent.implicitHeight) + 4)
            activeFocusOnTab: true
            background: null
            contentItem: null
            Accessible.name: i18n("AI Quota")

            Keys.onReturnPressed: clicked()
            onClicked: {
                tip.hideImmediately();
                popup.togglePrepared();
            }

            HoverHandler {
                id: pointer
            }

            Tahoe.WallpaperInk {
                id: ink
                item: panelBtn
                base: Kirigami.Theme.textColor
                active: panelBtn.inTopBar
            }

            // macOS translucent hover / selected pill capsule
            Rectangle {
                readonly property bool lightText: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor) === Kirigami.ColorUtils.Light
                anchors.centerIn: parent
                width: parent.width
                height: Math.min(parent.height, 24)
                radius: height / 2
                color: lightText ? "white" : "#e3e7ee"
                opacity: panelBtn.pressed ? 0.25 : 0.18
                visible: panelBtn.pressed || pointer.hovered || popup.visible || panelBtn.visualFocus
            }

            PlasmaCore.ToolTipArea {
                id: tip
                anchors.fill: parent
                location: Plasmoid.location ?? PlasmaCore.Types.Floating
                active: panelBtn.inTopBar && !popup.visible
                mainText: Style.buildTooltipSummary(root.groups)
                property Item glassLabel: Tahoe.DockToolTip {
                    text: tip.mainText
                }
                mainItem: panelBtn.inTopBar ? glassLabel : null
            }

            RowLayout {
                id: panelContent
                anchors.centerIn: parent
                spacing: 5

                QuotaGlyph {
                    visible: panelBtn.showIcon
                    iconStyle: Plasmoid.configuration.iconStyle
                    iconSize: Math.max(12, Math.min(24, Plasmoid.configuration.panelIconSize))
                    color: panelBtn.metricColor
                    showRing: panelBtn.showRingBar
                    ringPercent: panelBtn.activePercent >= 0 ? panelBtn.activePercent : 0
                    accentColor: panelBtn.barAccentColor
                }

                // Dual group mini-bars (Gemini top, Claude/GPT bottom)
                Item {
                    visible: panelBtn.isDualMode
                    implicitWidth: 24
                    implicitHeight: 12

                    Column {
                        anchors.centerIn: parent
                        width: parent.width
                        spacing: 3

                        QuotaBar {
                            width: parent.width
                            implicitHeight: 4.5
                            percent: root.firstGroupPercent
                            fillColor: Style.statusColor(root.firstGroupPercent, Plasmoid.configuration.warningThreshold, Plasmoid.configuration.criticalThreshold)
                            inkColor: ink.foreground
                            trackOpacity: 0.24
                        }
                        QuotaBar {
                            width: parent.width
                            implicitHeight: 4.5
                            percent: root.secondGroupPercent
                            fillColor: Style.statusColor(root.secondGroupPercent, Plasmoid.configuration.warningThreshold, Plasmoid.configuration.criticalThreshold)
                            inkColor: ink.foreground
                            trackOpacity: 0.24
                        }
                    }
                }

                // Single-metric pill bar
                QuotaBar {
                    visible: !panelBtn.isBothMode && panelBtn.showPillBar
                    implicitWidth: 28
                    implicitHeight: 5
                    percent: root.primaryPercent >= 0 ? root.primaryPercent : 0
                    fillColor: panelBtn.barAccentColor
                    inkColor: ink.foreground
                    trackOpacity: 0.22
                }

                // Single-metric or dual-group percentage text
                QQC.Label {
                    visible: !panelBtn.isBothMode && panelBtn.showPercentText
                    text: {
                        if (panelBtn.isDualMode && root.groups.length >= 2) {
                            return root.firstGroupPercent + "%/" + root.secondGroupPercent + "%";
                        }
                        return root.primaryPercent >= 0 ? (root.primaryPercent + "%") : (root.loading ? "…" : "--");
                    }
                    font.family: Style.fontFamily
                    font.pixelSize: Style.panelTextSize
                    font.weight: Font.Medium
                    font.features: ({ "tnum": 1 })
                    color: panelBtn.metricColor
                }

                // 5-Hour & Weekly dual display
                RowLayout {
                    visible: panelBtn.isBothMode
                    spacing: 5

                    // 5-Hour cluster
                    RowLayout {
                        spacing: 4

                        QQC.Label {
                            visible: Plasmoid.configuration.showWindowLabels
                            text: "5h"
                            font.family: Style.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            color: ink.foreground
                            opacity: 0.65
                        }

                        QuotaBar {
                            visible: panelBtn.showPillBar
                            implicitWidth: 20
                            implicitHeight: 5
                            percent: root.windowPair.hasFiveHour ? root.windowPair.fiveHourPercent : 0
                            fillColor: root.windowPair.hasFiveHour
                                ? Style.statusColor(root.windowPair.fiveHourPercent, Plasmoid.configuration.warningThreshold, Plasmoid.configuration.criticalThreshold)
                                : ink.foreground
                            inkColor: ink.foreground
                            trackOpacity: 0.22
                        }

                        QQC.Label {
                            visible: panelBtn.showPercentText
                            text: root.windowPair.hasFiveHour
                                ? (root.windowPair.fiveHourPercent + "%")
                                : (root.loading ? "…" : "--")
                            font.family: Style.fontFamily
                            font.pixelSize: Style.panelTextSize
                            font.weight: Font.Medium
                            font.features: ({ "tnum": 1 })
                            color: root.colorForPercent(
                                root.windowPair.hasFiveHour ? root.windowPair.fiveHourPercent : -1,
                                ink.foreground
                            )
                        }
                    }

                    QQC.Label {
                        visible: panelBtn.showPercentText || panelBtn.showPillBar || Plasmoid.configuration.showWindowLabels
                        text: "·"
                        font.family: Style.fontFamily
                        font.pixelSize: Style.panelTextSize
                        color: ink.foreground
                        opacity: 0.42
                    }

                    // Weekly cluster
                    RowLayout {
                        spacing: 4

                        QQC.Label {
                            visible: Plasmoid.configuration.showWindowLabels
                            text: "W"
                            font.family: Style.fontFamily
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            color: ink.foreground
                            opacity: 0.65
                        }

                        QuotaBar {
                            visible: panelBtn.showPillBar
                            implicitWidth: 20
                            implicitHeight: 5
                            percent: root.windowPair.hasWeekly ? root.windowPair.weeklyPercent : 0
                            fillColor: root.windowPair.hasWeekly
                                ? Style.statusColor(root.windowPair.weeklyPercent, Plasmoid.configuration.warningThreshold, Plasmoid.configuration.criticalThreshold)
                                : ink.foreground
                            inkColor: ink.foreground
                            trackOpacity: 0.22
                        }

                        QQC.Label {
                            visible: panelBtn.showPercentText
                            text: root.windowPair.hasWeekly
                                ? (root.windowPair.weeklyPercent + "%")
                                : (root.loading ? "…" : "--")
                            font.family: Style.fontFamily
                            font.pixelSize: Style.panelTextSize
                            font.weight: Font.Medium
                            font.features: ({ "tnum": 1 })
                            color: root.colorForPercent(
                                root.windowPair.hasWeekly ? root.windowPair.weeklyPercent : -1,
                                ink.foreground
                            )
                        }
                    }
                }
            }
        }

        // Outer padding after widget
        Item {
            visible: root.inPanel && rep.padRight > 0
            Layout.preferredWidth: rep.padRight
            Layout.minimumWidth: rep.padRight
            Layout.maximumWidth: rep.padRight
            Layout.fillHeight: true
        }

        // Inline card when placed on desktop or opened via plasmawindowed
        Rectangle {
            id: inlineSurface
            visible: !root.inPanel
            Layout.alignment: Qt.AlignCenter
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight
            implicitWidth: inlineView.implicitWidth + 28
            implicitHeight: inlineView.implicitHeight + 24
            radius: 16
            color: Qt.rgba(0.08, 0.08, 0.10, 0.82)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.16)

            QuotaView {
                id: inlineView
                anchors.fill: parent
                anchors.margins: 12
                groups: root.groups
                loading: root.loading
                errorText: root.errorText
                stale: root.stale
                fetchedAt: root.fetchedAt
                nowMs: root.nowMs
                inkColor: "white"
                onRefreshRequested: root.refresh()
                onConfigureRequested: Plasmoid.internalAction("configure").trigger()
            }
        }
    }

    // Floating macOS Tahoe Liquid Glass popover
    PlasmaCore.Dialog {
        id: popup
        type: PlasmaCore.Dialog.AppletPopup
        flags: Qt.WindowStaysOnTopHint
        backgroundHints: PlasmaCore.Dialog.NoBackground
        hideOnWindowDeactivate: true
        visible: false
        visualParent: root
        location: PlasmaCore.Types.Floating

        readonly property Tahoe.GlassSettings glassSettings: Tahoe.GlassSettings {
            window: popup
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
            window: popup
            surfaces: popoverWrapper.surfaces
            maskWindow: true
            onOpeningPrepared: popup.visible = true
        }

        onVisibleChanged: {
            if (visible) {
                root.nowMs = Date.now();
                if (Plasmoid.configuration.refreshOnOpen && (Date.now() - root.fetchedAt) > 60000) {
                    root.refresh();
                }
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
                ? Qt.rgba(1, 1, 1, popup.glassSettings.lightOpacity >= 0 ? popup.glassSettings.lightOpacity : 0.62)
                : Qt.rgba(0.06, 0.06, 0.08, popup.glassSettings.darkOpacity >= 0 ? popup.glassSettings.darkOpacity : 0.56)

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
                    groups: root.groups
                    loading: root.loading
                    errorText: root.errorText
                    stale: root.stale
                    fetchedAt: root.fetchedAt
                    nowMs: root.nowMs
                    inkColor: popoverWrapper.inkColor
                    onRefreshRequested: root.refresh()
                    onConfigureRequested: {
                        popup.visible = false;
                        Plasmoid.internalAction("configure").trigger();
                    }
                }
            }
        }
    }
}
