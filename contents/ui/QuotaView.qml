pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasmoid
import "QuotaStyle.js" as Style

ColumnLayout {
    id: view

    property var groups: []
    property bool loading: false
    property string errorText: ""
    property bool stale: false
    property double fetchedAt: 0
    property double nowMs: Date.now()
    property color inkColor: "white"
    property bool desktopMode: false

    signal refreshRequested()
    signal configureRequested()

    readonly property bool isLightInk: Kirigami.ColorUtils.brightnessForColor(view.inkColor) === Kirigami.ColorUtils.Light
    readonly property bool compactWidth: desktopMode && width > 0 && width < 265
    readonly property int gridColumns: (desktopMode && width >= 500 && groups.length > 1) ? 2 : 1

    readonly property int warningThreshold: Plasmoid.configuration.warningThreshold
    readonly property int criticalThreshold: Plasmoid.configuration.criticalThreshold
    readonly property bool showBars: Plasmoid.configuration.showPopoverBars
    readonly property bool showNumbers: Plasmoid.configuration.showPopoverNumbers
    readonly property bool showFiveHour: Plasmoid.configuration.showFiveHour
    readonly property bool showWeekly: Plasmoid.configuration.showWeekly
    readonly property bool showResetTime: Plasmoid.configuration.showResetTime
    readonly property string resetTimeFormat: Plasmoid.configuration.resetTimeFormat
    readonly property bool showModelList: Plasmoid.configuration.showModelList
    readonly property bool showSparkline: Plasmoid.configuration.showSparkline
    readonly property bool showPace: Plasmoid.configuration.showPace

    Layout.preferredWidth: desktopMode ? -1 : Math.max(260, Math.min(460, Plasmoid.configuration.popoverWidth))
    spacing: 4

    HoverHandler {
        id: widgetHover
    }

    Timer {
        id: scrollActivityTimer
        interval: 1000
        repeat: false
    }

    // Header
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 4
        Layout.topMargin: 2
        Layout.bottomMargin: 4
        spacing: 6

        QuotaGlyph {
            iconStyle: Plasmoid.configuration.iconStyle
            iconSize: 20
            color: view.inkColor
            showRing: false
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 1

            QQC.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: i18n("AI Quota")
                font.family: Style.fontFamily
                font.pixelSize: Style.titleSize
                font.weight: Font.DemiBold
                color: view.inkColor
            }

            QQC.Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: {
                    if (view.loading && view.groups.length === 0) {
                        return i18n("Fetching quota…");
                    }
                    if (view.loading) {
                        return i18n("Refreshing…");
                    }
                    if (view.errorText.length > 0 && view.stale) {
                        return i18n("Cached · %1", Style.formatUpdatedAgo(view.fetchedAt, view.nowMs));
                    }
                    if (view.errorText.length > 0) {
                        return i18n("Unavailable");
                    }
                    return Style.formatUpdatedAgo(view.fetchedAt, view.nowMs);
                }
                font.family: Style.fontFamily
                font.pixelSize: Style.captionSize
                color: view.inkColor
                opacity: 0.62
            }
        }

        QQC.AbstractButton {
            id: refreshBtn
            padding: 0
            leftPadding: view.compactWidth ? 6 : 12
            rightPadding: view.compactWidth ? 6 : 12
            topPadding: 4
            bottomPadding: 4
            implicitWidth: Math.ceil(refreshContent.implicitWidth) + leftPadding + rightPadding
            implicitHeight: 26
            enabled: !view.loading
            Accessible.name: i18n("Refresh Now")
            onClicked: view.refreshRequested()
            QQC.ToolTip.visible: hovered && view.compactWidth
            QQC.ToolTip.text: i18n("Refresh Now")

            background: Rectangle {
                radius: height / 2
                color: refreshBtn.down
                    ? Qt.rgba(view.inkColor.r, view.inkColor.g, view.inkColor.b, 0.24)
                    : refreshBtn.hovered
                        ? Qt.rgba(view.inkColor.r, view.inkColor.g, view.inkColor.b, 0.15)
                        : Qt.rgba(view.inkColor.r, view.inkColor.g, view.inkColor.b, 0.08)
            }

            contentItem: RowLayout {
                id: refreshContent
                spacing: 6

                Kirigami.Icon {
                    id: refreshIcon
                    implicitWidth: 13
                    implicitHeight: 13
                    source: "view-refresh"
                    isMask: true
                    color: view.inkColor
                    opacity: refreshBtn.enabled ? 0.9 : 0.6

                    RotationAnimator on rotation {
                        from: 0
                        to: 360
                        duration: 900
                        loops: Animation.Infinite
                        running: view.loading
                    }
                }

                QQC.Label {
                    visible: !view.compactWidth
                    text: view.loading ? i18n("Refreshing…") : i18n("Refresh Now")
                    font.family: Style.fontFamily
                    font.pixelSize: Style.captionSize
                    font.weight: Font.Medium
                    color: view.inkColor
                    opacity: refreshBtn.enabled ? 0.92 : 0.6
                }
            }
        }

        QQC.AbstractButton {
            id: settingsBtn
            padding: 0
            implicitWidth: 26
            implicitHeight: 26
            Accessible.name: i18n("Quota Settings")
            onClicked: view.configureRequested()
            QQC.ToolTip.visible: hovered
            QQC.ToolTip.text: i18n("Quota Settings…")

            background: Rectangle {
                radius: height / 2
                color: settingsBtn.down
                    ? Qt.rgba(view.inkColor.r, view.inkColor.g, view.inkColor.b, 0.24)
                    : settingsBtn.hovered
                        ? Qt.rgba(view.inkColor.r, view.inkColor.g, view.inkColor.b, 0.15)
                        : Qt.rgba(view.inkColor.r, view.inkColor.g, view.inkColor.b, 0.08)
            }

            contentItem: Item {
                Kirigami.Icon {
                    anchors.centerIn: parent
                    implicitWidth: 14
                    implicitHeight: 14
                    source: "configure"
                    isMask: true
                    color: view.inkColor
                    opacity: 0.9
                }
            }
        }
    }

    // Inline error notice (subtle macOS banner)
    Rectangle {
        visible: view.errorText.length > 0
        Layout.fillWidth: true
        Layout.leftMargin: 6
        Layout.rightMargin: 6
        Layout.bottomMargin: 2
        implicitHeight: errLabel.implicitHeight + 10
        radius: 8
        color: Qt.rgba(1.0, 0.62, 0.04, 0.16)
        border.width: 1
        border.color: Qt.rgba(1.0, 0.62, 0.04, 0.32)

        QQC.Label {
            id: errLabel
            anchors.fill: parent
            anchors.margins: 6
            text: view.errorText
            wrapMode: Text.WordWrap
            font.family: Style.fontFamily
            font.pixelSize: Style.captionSize
            color: view.inkColor
            opacity: 0.9
        }
    }

    // Scrollable quota groups region (scrolls smoothly when desktop widget is short)
    Flickable {
        id: scrollArea
        Layout.fillWidth: true
        Layout.fillHeight: view.desktopMode
        Layout.minimumHeight: view.desktopMode ? 48 : 0
        Layout.preferredHeight: view.desktopMode ? groupsContainer.implicitHeight : Math.min(groupsContainer.implicitHeight, 560)
        implicitWidth: view.desktopMode ? 240 : Math.max(260, Math.min(460, Plasmoid.configuration.popoverWidth))
        implicitHeight: view.desktopMode ? groupsContainer.implicitHeight : Math.min(groupsContainer.implicitHeight, 560)
        contentWidth: width
        contentHeight: groupsContainer.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        interactive: contentHeight > height + 1
        onContentYChanged: {
            if (interactive) {
                scrollActivityTimer.restart();
            }
        }

        QQC.ScrollBar.vertical: QQC.ScrollBar {
            id: vScroll
            readonly property bool showBar: scrollArea.interactive
                && (widgetHover.hovered || scrollArea.moving || vScroll.hovered || vScroll.pressed || scrollActivityTimer.running)

            policy: scrollArea.interactive ? QQC.ScrollBar.AsNeeded : QQC.ScrollBar.AlwaysOff
            implicitWidth: 6
            padding: 1
            opacity: showBar ? 1.0 : 0.0
            visible: opacity > 0.01
            background: null

            contentItem: Rectangle {
                implicitWidth: 4
                radius: 2
                color: view.inkColor
                opacity: vScroll.pressed ? 0.52 : vScroll.hovered ? 0.42 : 0.28
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.InOutQuad
                }
            }
        }

        ColumnLayout {
            id: groupsContainer
            width: scrollArea.width
            spacing: 4

            // Empty / initial loading state
            Item {
                visible: view.groups.length === 0
                Layout.fillWidth: true
                Layout.leftMargin: 6
                Layout.rightMargin: 6
                implicitHeight: emptyCol.implicitHeight + 20

                ColumnLayout {
                    id: emptyCol
                    anchors.centerIn: parent
                    width: parent.width
                    spacing: 6

                    QQC.Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: view.loading ? i18n("Loading Antigravity quota…") : i18n("No quota data available")
                        font.family: Style.fontFamily
                        font.pixelSize: Style.bodySize
                        font.weight: Font.Medium
                        color: view.inkColor
                        opacity: 0.85
                    }

                    QQC.Label {
                        visible: !view.loading && view.errorText.length === 0
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: i18n("Check that agy is signed in and accessible.")
                        wrapMode: Text.WordWrap
                        font.family: Style.fontFamily
                        font.pixelSize: Style.captionSize
                        color: view.inkColor
                        opacity: 0.58
                    }
                }
            }

            // Model Group Sections (auto-reflows to 2 columns on wide desktop widgets)
            GridLayout {
                id: groupsGrid
                Layout.fillWidth: true
                columns: view.gridColumns
                columnSpacing: 10
                rowSpacing: 8

                Repeater {
                    model: view.groups

                    delegate: Rectangle {
                        id: groupBox
                        required property var modelData
                        required property int index

                        readonly property var visibleBuckets: {
                            const arr = [];
                            const buckets = modelData.buckets || [];
                            for (let i = 0; i < buckets.length; i++) {
                                const b = buckets[i];
                                const w = b.window || "";
                                if (w === "5h") {
                                    if (view.showFiveHour) {
                                        arr.push({ label: i18n("5-Hour"), data: b });
                                    }
                                } else if (w === "weekly") {
                                    if (view.showWeekly) {
                                        arr.push({ label: i18n("Weekly"), data: b });
                                    }
                                } else if (w === "daily") {
                                    arr.push({ label: i18n("Daily"), data: b });
                                } else if (w === "monthly") {
                                    arr.push({ label: i18n("Monthly"), data: b });
                                } else if (w === "credit") {
                                    arr.push({ label: i18n("Credits"), data: b });
                                } else {
                                    arr.push({ label: b.name || w || i18n("Quota"), data: b });
                                }
                            }
                            return arr;
                        }

                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignTop
                        implicitHeight: groupCard.implicitHeight + 20
                        radius: 12
                        color: view.isLightInk ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.045)
                        border.width: 0.75
                        border.color: view.isLightInk ? Qt.rgba(1, 1, 1, 0.11) : Qt.rgba(0, 0, 0, 0.08)

                        ColumnLayout {
                            id: groupCard
                            anchors.fill: parent
                            anchors.margins: 10
                            spacing: 5

                            // Group Title Row
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                QQC.Label {
                                    Layout.fillWidth: true
                                    text: groupBox.modelData.name || i18n("Models")
                                    elide: Text.ElideRight
                                    font.family: Style.fontFamily
                                    font.pixelSize: Style.bodySize
                                    font.weight: Font.DemiBold
                                    color: view.inkColor
                                }

                                // Subtle low-quota indicator dot if either bucket is below warning threshold
                                Rectangle {
                                    readonly property int lowPct: Style.groupLowestPercent(groupBox.modelData)
                                    visible: lowPct <= view.warningThreshold
                                    implicitWidth: 7
                                    implicitHeight: 7
                                    radius: 3.5
                                    color: Style.statusColor(lowPct, view.warningThreshold, view.criticalThreshold)
                                }
                            }

                            // Optional included models caption
                            QQC.Label {
                                visible: view.showModelList && (groupBox.modelData.models_summary || "").length > 0
                                Layout.fillWidth: true
                                Layout.bottomMargin: 2
                                text: groupBox.modelData.models_summary || ""
                                wrapMode: Text.WordWrap
                                maximumLineCount: 2
                                elide: Text.ElideRight
                                font.family: Style.fontFamily
                                font.pixelSize: Style.captionSize - 1
                                color: view.inkColor
                                opacity: 0.54
                            }

                            // Bucket rows (5-Hour & Weekly)
                            Repeater {
                                model: groupBox.visibleBuckets

                                delegate: ColumnLayout {
                                    id: bucketRow
                                    required property var modelData

                                    readonly property int pct: Number(modelData.data.percent) || 0
                                    readonly property color barColor: Style.statusColor(pct, view.warningThreshold, view.criticalThreshold)
                                    readonly property string resetLabel: Style.formatReset(modelData.data.reset_time, view.resetTimeFormat, view.nowMs)
                                    readonly property var paceObj: modelData.data.pace || ({})
                                    readonly property string paceStatus: paceObj.status || "idle"
                                    readonly property string paceLabel: paceObj.label || ""
                                    readonly property var historyPoints: Array.isArray(modelData.data.history) ? modelData.data.history : []

                                    Layout.fillWidth: true
                                    Layout.topMargin: 1
                                    Layout.bottomMargin: 2
                                    spacing: 2

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: view.compactWidth ? 6 : 8

                                        QQC.Label {
                                            Layout.minimumWidth: view.compactWidth ? 42 : 52
                                            text: bucketRow.modelData.label
                                            font.family: Style.fontFamily
                                            font.pixelSize: Style.bodySize
                                            color: view.inkColor
                                            opacity: 0.86
                                        }

                                        QuotaBar {
                                            visible: view.showBars
                                            Layout.fillWidth: true
                                            implicitWidth: 24
                                            implicitHeight: 6
                                            percent: bucketRow.pct
                                            fillColor: bucketRow.barColor
                                            inkColor: view.inkColor
                                            trackOpacity: 0.18
                                        }

                                        Item {
                                            visible: !view.showBars
                                            Layout.fillWidth: true
                                        }

                                        QQC.Label {
                                            visible: view.showNumbers
                                            Layout.minimumWidth: view.compactWidth ? 30 : 34
                                            horizontalAlignment: Text.AlignRight
                                            text: bucketRow.pct + "%"
                                            font.family: Style.fontFamily
                                            font.pixelSize: Style.bodySize
                                            font.weight: Font.Medium
                                            font.features: ({ "tnum": 1 })
                                            color: bucketRow.pct <= view.warningThreshold ? bucketRow.barColor : view.inkColor
                                            opacity: bucketRow.pct <= view.warningThreshold ? 1.0 : 0.92
                                        }
                                    }

                                    QuotaSparkline {
                                        visible: view.showSparkline && bucketRow.historyPoints.length >= 2
                                        Layout.fillWidth: true
                                        Layout.topMargin: 2
                                        points: bucketRow.historyPoints
                                        lineColor: bucketRow.barColor
                                        inkColor: view.inkColor
                                    }

                                    RowLayout {
                                        visible: (view.showResetTime && bucketRow.resetLabel.length > 0)
                                            || (view.showPace && bucketRow.paceLabel.length > 0)
                                        Layout.fillWidth: true
                                        spacing: 6

                                        QQC.Label {
                                            visible: view.showResetTime && bucketRow.resetLabel.length > 0
                                            text: bucketRow.resetLabel
                                            font.family: Style.fontFamily
                                            font.pixelSize: Style.captionSize - 1
                                            color: view.inkColor
                                            opacity: 0.55
                                        }

                                        QQC.Label {
                                            visible: view.showPace && bucketRow.paceLabel.length > 0
                                            Layout.fillWidth: true
                                            horizontalAlignment: (view.showResetTime && bucketRow.resetLabel.length > 0) ? Text.AlignRight : Text.AlignLeft
                                            elide: Text.ElideRight
                                            text: bucketRow.paceLabel
                                            font.family: Style.fontFamily
                                            font.pixelSize: Style.captionSize - 1
                                            font.weight: bucketRow.paceStatus === "fast" || bucketRow.paceStatus === "exhausted" ? Font.Medium : Font.Normal
                                            color: bucketRow.paceStatus === "exhausted"
                                                ? Style.red
                                                : bucketRow.paceStatus === "fast"
                                                    ? Style.amber
                                                    : view.inkColor
                                            opacity: bucketRow.paceStatus === "fast" || bucketRow.paceStatus === "exhausted" ? 0.95 : 0.55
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
