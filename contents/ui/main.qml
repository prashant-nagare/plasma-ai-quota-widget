pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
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
    readonly property bool useTahoeStyle: Plasmoid.configuration.glassStyle !== "plasma"
    readonly property bool popupVisible: !!(dialogLoader.item && dialogLoader.item["popupVisible"])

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
        const cfg = Plasmoid.configuration;
        const cmd = "python3 " + shellQuote(scriptPath)
            + " --mode " + shellQuote(mode)
            + " --cmd " + shellQuote(cfg.agyCommand || "agy")
            + " --enable-antigravity " + (cfg.providerAntigravity ? "1" : "0")
            + " --enable-openrouter " + (cfg.providerOpenRouter ? "1" : "0")
            + " --openrouter-key " + shellQuote(cfg.openRouterApiKey || "")
            + " --enable-custom " + (cfg.providerCustom ? "1" : "0")
            + " --custom-name " + shellQuote(cfg.customProviderName || "Custom Agent")
            + " --custom-cmd " + shellQuote(cfg.customProviderCommand || "")
            + " --notify " + (mode === "fetch" && cfg.enableNotifications ? "1" : "0")
            + " --notify-warn " + (cfg.notifyOnWarning ? "1" : "0")
            + " --notify-crit " + (cfg.notifyOnCritical ? "1" : "0")
            + " --warn " + String(cfg.warningThreshold)
            + " --crit " + String(cfg.criticalThreshold)
            + " --nonce " + String(fetchSeq);
        execSource.connectSource(cmd);
    }

    function refresh() {
        runFetcher("fetch");
    }

    function togglePopup() {
        const item = dialogLoader.item;
        if (item && typeof item["togglePrepared"] === "function") {
            item["togglePrepared"]();
        }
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
        running: root.popupVisible || !root.inPanel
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
                root.togglePopup();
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

        Layout.minimumWidth: root.inPanel ? implicitWidth : 220
        Layout.minimumHeight: root.inPanel ? implicitHeight : 160
        Layout.preferredWidth: root.inPanel ? implicitWidth : (Math.max(260, Math.min(460, Plasmoid.configuration.popoverWidth)) + 24)
        Layout.preferredHeight: root.inPanel ? implicitHeight : (inlineView.implicitHeight + 24)
        Layout.maximumWidth: root.inPanel ? implicitWidth : Number.POSITIVE_INFINITY
        Layout.maximumHeight: root.inPanel ? implicitHeight : Number.POSITIVE_INFINITY
        Layout.fillWidth: !root.inPanel
        Layout.fillHeight: true

        // Outer padding before widget
        Item {
            visible: root.inPanel && rep.padLeft > 0
            Layout.preferredWidth: rep.padLeft
            Layout.minimumWidth: rep.padLeft
            Layout.maximumWidth: rep.padLeft
            Layout.fillHeight: true
        }

        // macOS Tahoe / Plasma menu bar button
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

            readonly property color inkForeground: (inkLoader.status === Loader.Ready && inkLoader.item)
                ? inkLoader.item["foreground"]
                : Kirigami.Theme.textColor

            readonly property int activePercent: isBothMode ? root.windowPair.lowestPercent : root.primaryPercent
            readonly property color metricColor: root.colorForPercent(activePercent, inkForeground)
            readonly property color barAccentColor: activePercent >= 0
                ? Style.statusColor(activePercent, Plasmoid.configuration.warningThreshold, Plasmoid.configuration.criticalThreshold)
                : inkForeground

            implicitWidth: Math.max(30, Math.ceil(panelContent.implicitWidth) + 2 * rep.innerPad)
            implicitHeight: Math.max(24, Math.ceil(panelContent.implicitHeight) + 4)
            activeFocusOnTab: true
            background: null
            contentItem: null
            Accessible.name: i18n("AI Quota")

            Keys.onReturnPressed: clicked()
            onClicked: {
                tip.hideImmediately();
                root.togglePopup();
            }

            HoverHandler {
                id: pointer
            }

            // Optional Tahoe WallpaperInk bridge (falls back cleanly to Kirigami.Theme.textColor)
            Loader {
                id: inkLoader
                property bool failed: false
                active: root.useTahoeStyle && panelBtn.inTopBar && !failed
                source: Qt.resolvedUrl("TahoeInkBridge.qml")
                onStatusChanged: if (status === Loader.Error) failed = true
            }

            Binding {
                target: inkLoader.item
                property: "targetItem"
                value: panelBtn
                when: inkLoader.item !== null
            }
            Binding {
                target: inkLoader.item
                property: "baseColor"
                value: Kirigami.Theme.textColor
                when: inkLoader.item !== null
            }
            Binding {
                target: inkLoader.item
                property: "active"
                value: panelBtn.inTopBar
                when: inkLoader.item !== null
            }

            // Translucent hover / selected pill capsule
            Rectangle {
                readonly property bool lightText: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor) === Kirigami.ColorUtils.Light
                anchors.centerIn: parent
                width: parent.width
                height: Math.min(parent.height, 24)
                radius: height / 2
                color: lightText ? "white" : "#e3e7ee"
                opacity: panelBtn.pressed ? 0.25 : 0.18
                visible: panelBtn.pressed || pointer.hovered || root.popupVisible || panelBtn.visualFocus
            }

            Loader {
                id: tipLoader
                property bool failed: false
                active: panelBtn.inTopBar && root.useTahoeStyle && !failed
                source: Qt.resolvedUrl("TahoeToolTipBridge.qml")
                onStatusChanged: if (status === Loader.Error) failed = true
            }

            Binding {
                target: tipLoader.item
                property: "tipText"
                value: tip.mainText
                when: tipLoader.item !== null
            }

            PlasmaCore.ToolTipArea {
                id: tip
                anchors.fill: parent
                location: Plasmoid.location ?? PlasmaCore.Types.Floating
                active: panelBtn.inTopBar && !root.popupVisible
                mainText: Style.buildTooltipSummary(root.groups)
                mainItem: (tipLoader.status === Loader.Ready) ? (tipLoader.item as Item) : null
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
                            inkColor: panelBtn.inkForeground
                            trackOpacity: 0.24
                        }
                        QuotaBar {
                            width: parent.width
                            implicitHeight: 4.5
                            percent: root.secondGroupPercent
                            fillColor: Style.statusColor(root.secondGroupPercent, Plasmoid.configuration.warningThreshold, Plasmoid.configuration.criticalThreshold)
                            inkColor: panelBtn.inkForeground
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
                    inkColor: panelBtn.inkForeground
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
                            color: panelBtn.inkForeground
                            opacity: 0.65
                        }

                        QuotaBar {
                            visible: panelBtn.showPillBar
                            implicitWidth: 20
                            implicitHeight: 5
                            percent: root.windowPair.hasFiveHour ? root.windowPair.fiveHourPercent : 0
                            fillColor: root.windowPair.hasFiveHour
                                ? Style.statusColor(root.windowPair.fiveHourPercent, Plasmoid.configuration.warningThreshold, Plasmoid.configuration.criticalThreshold)
                                : panelBtn.inkForeground
                            inkColor: panelBtn.inkForeground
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
                                panelBtn.inkForeground
                            )
                        }
                    }

                    QQC.Label {
                        visible: panelBtn.showPercentText || panelBtn.showPillBar || Plasmoid.configuration.showWindowLabels
                        text: "·"
                        font.family: Style.fontFamily
                        font.pixelSize: Style.panelTextSize
                        color: panelBtn.inkForeground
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
                            color: panelBtn.inkForeground
                            opacity: 0.65
                        }

                        QuotaBar {
                            visible: panelBtn.showPillBar
                            implicitWidth: 20
                            implicitHeight: 5
                            percent: root.windowPair.hasWeekly ? root.windowPair.weeklyPercent : 0
                            fillColor: root.windowPair.hasWeekly
                                ? Style.statusColor(root.windowPair.weeklyPercent, Plasmoid.configuration.warningThreshold, Plasmoid.configuration.criticalThreshold)
                                : panelBtn.inkForeground
                            inkColor: panelBtn.inkForeground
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
                                panelBtn.inkForeground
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
            readonly property bool lightMode: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.textColor) === Kirigami.ColorUtils.Dark
            visible: !root.inPanel
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumWidth: 220
            Layout.minimumHeight: 160
            implicitWidth: inlineView.implicitWidth + 24
            implicitHeight: inlineView.implicitHeight + 24
            radius: 16
            clip: true
            color: lightMode ? Qt.rgba(0.96, 0.97, 0.99, 0.84) : Qt.rgba(0.08, 0.08, 0.10, 0.82)
            border.width: 1
            border.color: lightMode ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.16)

            // Specular top rim highlight
            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                height: 1
                color: Qt.rgba(1, 1, 1, inlineSurface.lightMode ? 0.55 : 0.22)
            }

            QuotaView {
                id: inlineView
                anchors.fill: parent
                anchors.margins: inlineSurface.width < 260 ? 8 : 12
                desktopMode: true
                groups: root.groups
                loading: root.loading
                errorText: root.errorText
                stale: root.stale
                fetchedAt: root.fetchedAt
                nowMs: root.nowMs
                inkColor: inlineSurface.lightMode ? "#111111" : "#ffffff"
                onRefreshRequested: root.refresh()
                onConfigureRequested: Plasmoid.internalAction("configure").trigger()
            }
        }
    }

    // Floating popover loader (Tahoe Liquid Glass when available, stock Plasma 6 fallback otherwise)
    Loader {
        id: dialogLoader
        property bool forceFallback: false

        source: (root.useTahoeStyle && !forceFallback)
            ? Qt.resolvedUrl("TahoeDialogBridge.qml")
            : Qt.resolvedUrl("FallbackDialogBridge.qml")

        onStatusChanged: {
            if (status === Loader.Error && !forceFallback) {
                forceFallback = true;
            }
        }
    }

    Binding {
        target: dialogLoader.item
        property: "visualParentItem"
        value: root
        when: dialogLoader.item !== null
    }
    Binding {
        target: dialogLoader.item
        property: "groups"
        value: root.groups
        when: dialogLoader.item !== null
    }
    Binding {
        target: dialogLoader.item
        property: "loading"
        value: root.loading
        when: dialogLoader.item !== null
    }
    Binding {
        target: dialogLoader.item
        property: "errorText"
        value: root.errorText
        when: dialogLoader.item !== null
    }
    Binding {
        target: dialogLoader.item
        property: "stale"
        value: root.stale
        when: dialogLoader.item !== null
    }
    Binding {
        target: dialogLoader.item
        property: "fetchedAt"
        value: root.fetchedAt
        when: dialogLoader.item !== null
    }
    Binding {
        target: dialogLoader.item
        property: "nowMs"
        value: root.nowMs
        when: dialogLoader.item !== null
    }

    Connections {
        target: dialogLoader.item
        ignoreUnknownSignals: true

        function onRefreshRequested() {
            root.refresh();
        }
        function onConfigureRequested() {
            Plasmoid.internalAction("configure").trigger();
        }
        function onOpened() {
            root.nowMs = Date.now();
            if (Plasmoid.configuration.refreshOnOpen && (Date.now() - root.fetchedAt) > 60000) {
                root.refresh();
            }
        }
    }
}
