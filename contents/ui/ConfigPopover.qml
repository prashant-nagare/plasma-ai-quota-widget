import QtQuick
import QtQuick.Controls as QQC
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: page

    property string cfg_themeAppearance
    property string cfg_desktopTheme
    property alias cfg_glassCornerRadius: cornerRadiusSpin.value
    property alias cfg_glassBlurStrength: blurStrengthSpin.value
    property alias cfg_glassTintOpacity: tintOpacitySpin.value
    property string cfg_glassStyle
    property alias cfg_showPopoverBars: showPopoverBarsBox.checked
    property alias cfg_showPopoverNumbers: showPopoverNumbersBox.checked
    property alias cfg_showFiveHour: showFiveHourBox.checked
    property alias cfg_showWeekly: showWeeklyBox.checked
    property alias cfg_showSparkline: showSparklineBox.checked
    property alias cfg_showPace: showPaceBox.checked
    property alias cfg_showResetTime: showResetTimeBox.checked
    property string cfg_resetTimeFormat
    property alias cfg_showModelList: showModelListBox.checked
    property alias cfg_popoverWidth: popoverWidthSpin.value
    property alias cfg_refreshIntervalMinutes: refreshIntervalSpin.value
    property alias cfg_refreshOnOpen: refreshOnOpenBox.checked
    property alias cfg_warningThreshold: warningSpin.value
    property alias cfg_criticalThreshold: criticalSpin.value
    property alias cfg_enableNotifications: enableNotificationsBox.checked
    property alias cfg_notifyOnWarning: notifyOnWarningBox.checked
    property alias cfg_notifyOnCritical: notifyOnCriticalBox.checked

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("macOS Theme & Liquid Glass")
        }

        QQC.ComboBox {
            id: appearanceCombo
            Kirigami.FormData.label: i18n("Appearance:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Follow System"), value: "auto" },
                { text: i18n("macOS Dark"), value: "dark" },
                { text: i18n("macOS Light"), value: "light" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_themeAppearance))
            onActivated: page.cfg_themeAppearance = currentValue
            Connections {
                target: page
                function onCfg_themeAppearanceChanged() {
                    const idx = appearanceCombo.indexOfValue(page.cfg_themeAppearance);
                    if (idx >= 0 && appearanceCombo.currentIndex !== idx) {
                        appearanceCombo.currentIndex = idx;
                    }
                }
            }
        }

        QQC.ComboBox {
            id: desktopThemeCombo
            Kirigami.FormData.label: i18n("Desktop glass style:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("macOS Auto (Glass behind apps, Solid on desktop)"), value: "auto" },
                { text: i18n("Always Liquid Glass"), value: "liquid_glass" },
                { text: i18n("Always Tinted Frosted Glass"), value: "tinted_glass" },
                { text: i18n("Always Solid Card"), value: "solid" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_desktopTheme))
            onActivated: page.cfg_desktopTheme = currentValue
            Connections {
                target: page
                function onCfg_desktopThemeChanged() {
                    const idx = desktopThemeCombo.indexOfValue(page.cfg_desktopTheme);
                    if (idx >= 0 && desktopThemeCombo.currentIndex !== idx) {
                        desktopThemeCombo.currentIndex = idx;
                    }
                }
            }
        }

        QQC.ComboBox {
            id: glassStyleCombo
            Kirigami.FormData.label: i18n("Popover surface:")
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Auto (Tahoe Glass / Plasma Native)"), value: "auto" },
                { text: i18n("macOS Tahoe Liquid Glass"), value: "tahoe" },
                { text: i18n("Stock Plasma 6 Native"), value: "plasma" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_glassStyle))
            onActivated: page.cfg_glassStyle = currentValue
            Connections {
                target: page
                function onCfg_glassStyleChanged() {
                    const idx = glassStyleCombo.indexOfValue(page.cfg_glassStyle);
                    if (idx >= 0 && glassStyleCombo.currentIndex !== idx) {
                        glassStyleCombo.currentIndex = idx;
                    }
                }
            }
        }

        QQC.SpinBox {
            id: cornerRadiusSpin
            Kirigami.FormData.label: i18n("Corner radius (px):")
            from: 10
            to: 32
        }

        QQC.SpinBox {
            id: blurStrengthSpin
            Kirigami.FormData.label: i18n("Glass blur strength (%):")
            enabled: page.cfg_desktopTheme !== "solid"
            from: 0
            to: 100
            stepSize: 5
        }

        QQC.SpinBox {
            id: tintOpacitySpin
            Kirigami.FormData.label: i18n("Glass tint opacity (%):")
            enabled: page.cfg_desktopTheme !== "solid"
            from: 5
            to: 90
            stepSize: 5
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Popover Display")
        }

        QQC.CheckBox {
            id: showPopoverBarsBox
            Kirigami.FormData.label: i18n("Quota details:")
            text: i18n("Show progress bars")
        }

        QQC.CheckBox {
            id: showPopoverNumbersBox
            text: i18n("Show percentage numbers")
        }

        QQC.CheckBox {
            id: showFiveHourBox
            text: i18n("Show 5-hour rolling limits")
        }

        QQC.CheckBox {
            id: showWeeklyBox
            text: i18n("Show weekly limits")
        }

        QQC.CheckBox {
            id: showSparklineBox
            text: i18n("Show history sparkline")
        }

        QQC.CheckBox {
            id: showPaceBox
            text: i18n("Show burn-rate pace estimate")
        }

        QQC.CheckBox {
            id: showModelListBox
            text: i18n("Show included model names")
        }

        QQC.CheckBox {
            id: showResetTimeBox
            Kirigami.FormData.label: i18n("Reset schedule:")
            text: i18n("Show reset countdown / time")
        }

        QQC.ComboBox {
            id: resetFormatCombo
            Kirigami.FormData.label: i18n("Reset format:")
            enabled: showResetTimeBox.checked
            textRole: "text"
            valueRole: "value"
            model: [
                { text: i18n("Relative countdown (e.g. 4h 47m)"), value: "relative" },
                { text: i18n("Clock time (e.g. Dec 20, 21:45)"), value: "clock" },
                { text: i18n("Both countdown and clock time"), value: "both" }
            ]
            Component.onCompleted: currentIndex = Math.max(0, indexOfValue(page.cfg_resetTimeFormat))
            onActivated: page.cfg_resetTimeFormat = currentValue
            Connections {
                target: page
                function onCfg_resetTimeFormatChanged() {
                    const idx = resetFormatCombo.indexOfValue(page.cfg_resetTimeFormat);
                    if (idx >= 0 && resetFormatCombo.currentIndex !== idx) {
                        resetFormatCombo.currentIndex = idx;
                    }
                }
            }
        }

        QQC.SpinBox {
            id: popoverWidthSpin
            Kirigami.FormData.label: i18n("Popover width (px):")
            from: 260
            to: 460
            stepSize: 10
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Polling & Thresholds")
        }

        QQC.SpinBox {
            id: refreshIntervalSpin
            Kirigami.FormData.label: i18n("Refresh every (min):")
            from: 1
            to: 120
        }

        QQC.CheckBox {
            id: refreshOnOpenBox
            text: i18n("Auto-refresh when opening popover (if >1m old)")
        }

        QQC.SpinBox {
            id: warningSpin
            Kirigami.FormData.label: i18n("Amber warning at (%):")
            from: 5
            to: 80
        }

        QQC.SpinBox {
            id: criticalSpin
            Kirigami.FormData.label: i18n("Red critical at (%):")
            from: 1
            to: 50
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Desktop Notifications")
        }

        QQC.CheckBox {
            id: enableNotificationsBox
            Kirigami.FormData.label: i18n("Alerts:")
            text: i18n("Send desktop notification when quota is low")
        }

        QQC.CheckBox {
            id: notifyOnWarningBox
            text: i18n("Notify at warning threshold")
            enabled: enableNotificationsBox.checked
        }

        QQC.CheckBox {
            id: notifyOnCriticalBox
            text: i18n("Notify at critical threshold")
            enabled: enableNotificationsBox.checked
        }
    }
}
