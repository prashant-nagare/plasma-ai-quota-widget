import QtQuick
import QtQuick.Controls as QQC
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: page

    property string cfg_panelDisplayMode
    property string cfg_bothWindowsScope
    property alias cfg_showWindowLabels: showWindowLabelsBox.checked
    property alias cfg_showPanelIcon: showPanelIconBox.checked
    property string cfg_iconStyle
    property alias cfg_panelIconSize: iconSizeSpin.value
    property alias cfg_showPanelPercent: showPanelPercentBox.checked
    property alias cfg_showPanelProgressBar: showPanelProgressBarBox.checked
    property string cfg_panelBarStyle
    property string cfg_primaryMetric
    property string cfg_panelColorMode
    property alias cfg_panelPaddingLeft: padLeftSpin.value
    property alias cfg_panelPaddingRight: padRightSpin.value
    property alias cfg_panelInnerPadding: innerPadSpin.value

    readonly property bool isBothMode: cfg_panelDisplayMode === "both_windows"
    readonly property bool supportsProgressBar: cfg_panelDisplayMode === "both_windows"
        || cfg_panelDisplayMode === "icon_percent_bar"

    Kirigami.FormLayout {
        QQC.ComboBox {
            id: displayModeCombo
            Kirigami.FormData.label: i18n("Menu bar layout:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("5-Hour & Weekly (Both)"), value: "both_windows" },
                { text: i18n("Icon + Percentage + Progress Bar"), value: "icon_percent_bar" },
                { text: i18n("Icon + Percentage"), value: "icon_percent" },
                { text: i18n("Icon Only"), value: "icon_only" },
                { text: i18n("Dual Group Mini-Bars"), value: "dual_bars" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_panelDisplayMode))
            onActivated: page.cfg_panelDisplayMode = currentValue
            Connections {
                target: page
                function onCfg_panelDisplayModeChanged() {
                    const idx = displayModeCombo.indexOfValue(page.cfg_panelDisplayMode);
                    if (idx >= 0 && displayModeCombo.currentIndex !== idx) {
                        displayModeCombo.currentIndex = idx;
                    }
                }
            }
        }

        QQC.CheckBox {
            id: showPanelIconBox
            Kirigami.FormData.label: i18n("Elements:")
            text: i18n("Show AI icon")
            enabled: page.cfg_panelDisplayMode !== "icon_only"
        }

        QQC.ComboBox {
            id: iconStyleCombo
            Kirigami.FormData.label: i18n("AI icon style:")
            enabled: page.cfg_panelDisplayMode === "icon_only" || showPanelIconBox.checked
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("AI Sparkles (Liquid Gradient)"), value: "sparkles_gradient" },
                { text: i18n("AI Sparkles (Monochrome)"), value: "sparkles_mono" },
                { text: i18n("AI Neural Chip (Monochrome)"), value: "chip_mono" },
                { text: i18n("AI Liquid Orb (Gradient)"), value: "orb_gradient" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_iconStyle))
            onActivated: page.cfg_iconStyle = currentValue
            Connections {
                target: page
                function onCfg_iconStyleChanged() {
                    const idx = iconStyleCombo.indexOfValue(page.cfg_iconStyle);
                    if (idx >= 0 && iconStyleCombo.currentIndex !== idx) {
                        iconStyleCombo.currentIndex = idx;
                    }
                }
            }
        }

        QQC.SpinBox {
            id: iconSizeSpin
            Kirigami.FormData.label: i18n("Icon size (px):")
            enabled: page.cfg_panelDisplayMode === "icon_only" || showPanelIconBox.checked
            from: 12
            to: 24
        }

        QQC.CheckBox {
            id: showPanelPercentBox
            text: i18n("Show percentage numbers")
            enabled: page.cfg_panelDisplayMode !== "icon_only"
        }

        QQC.CheckBox {
            id: showWindowLabelsBox
            text: i18n("Show 5h / W labels")
            enabled: page.isBothMode
        }

        QQC.CheckBox {
            id: showPanelProgressBarBox
            text: i18n("Show progress indicator")
            enabled: page.supportsProgressBar
        }

        QQC.ComboBox {
            id: barStyleCombo
            Kirigami.FormData.label: i18n("Progress style:")
            enabled: page.supportsProgressBar && showPanelProgressBarBox.checked
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Horizontal Pill Bar"), value: "pill" },
                { text: i18n("Circular Ring Around Icon"), value: "ring" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_panelBarStyle))
            onActivated: page.cfg_panelBarStyle = currentValue
            Connections {
                target: page
                function onCfg_panelBarStyleChanged() {
                    const idx = barStyleCombo.indexOfValue(page.cfg_panelBarStyle);
                    if (idx >= 0 && barStyleCombo.currentIndex !== idx) {
                        barStyleCombo.currentIndex = idx;
                    }
                }
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Metric & Colors")
        }

        QQC.ComboBox {
            id: bothScopeCombo
            Kirigami.FormData.label: i18n("5h & Weekly source:")
            visible: page.isBothMode
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Lowest across all groups"), value: "lowest" },
                { text: i18n("Gemini Models"), value: "gemini" },
                { text: i18n("Claude & GPT models"), value: "claude" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_bothWindowsScope))
            onActivated: page.cfg_bothWindowsScope = currentValue
            Connections {
                target: page
                function onCfg_bothWindowsScopeChanged() {
                    const idx = bothScopeCombo.indexOfValue(page.cfg_bothWindowsScope);
                    if (idx >= 0 && bothScopeCombo.currentIndex !== idx) {
                        bothScopeCombo.currentIndex = idx;
                    }
                }
            }
        }

        QQC.ComboBox {
            id: primaryMetricCombo
            Kirigami.FormData.label: i18n("Primary metric:")
            visible: !page.isBothMode
            enabled: page.cfg_panelDisplayMode !== "dual_bars"
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Lowest Remaining (Auto)"), value: "lowest" },
                { text: i18n("Lowest 5-Hour Limit"), value: "5h" },
                { text: i18n("Lowest Weekly Limit"), value: "weekly" },
                { text: i18n("Gemini — 5-Hour"), value: "gemini_5h" },
                { text: i18n("Gemini — Weekly"), value: "gemini_weekly" },
                { text: i18n("Claude & GPT — 5-Hour"), value: "claude_5h" },
                { text: i18n("Claude & GPT — Weekly"), value: "claude_weekly" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_primaryMetric))
            onActivated: page.cfg_primaryMetric = currentValue
            Connections {
                target: page
                function onCfg_primaryMetricChanged() {
                    const idx = primaryMetricCombo.indexOfValue(page.cfg_primaryMetric);
                    if (idx >= 0 && primaryMetricCombo.currentIndex !== idx) {
                        primaryMetricCombo.currentIndex = idx;
                    }
                }
            }
        }

        QQC.ComboBox {
            id: colorModeCombo
            Kirigami.FormData.label: i18n("Menu bar color:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("macOS Adaptive (Accent when low)"), value: "semantic_low" },
                { text: i18n("Always Semantic (Green / Amber / Red)"), value: "always_semantic" },
                { text: i18n("Always Monochrome"), value: "monochrome" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_panelColorMode))
            onActivated: page.cfg_panelColorMode = currentValue
            Connections {
                target: page
                function onCfg_panelColorModeChanged() {
                    const idx = colorModeCombo.indexOfValue(page.cfg_panelColorMode);
                    if (idx >= 0 && colorModeCombo.currentIndex !== idx) {
                        colorModeCombo.currentIndex = idx;
                    }
                }
            }
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Spacing & Padding")
        }

        QQC.SpinBox {
            id: padLeftSpin
            Kirigami.FormData.label: i18n("Padding before widget (px):")
            from: 0
            to: 48
        }

        QQC.SpinBox {
            id: padRightSpin
            Kirigami.FormData.label: i18n("Padding after widget (px):")
            from: 0
            to: 48
        }

        QQC.SpinBox {
            id: innerPadSpin
            Kirigami.FormData.label: i18n("Inner capsule padding (px):")
            from: 2
            to: 24
        }
    }
}
