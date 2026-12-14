import QtQuick
import QtQuick.Controls as QQC
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: page

    property alias cfg_showPopoverBars: showPopoverBarsBox.checked
    property alias cfg_showPopoverNumbers: showPopoverNumbersBox.checked
    property alias cfg_showFiveHour: showFiveHourBox.checked
    property alias cfg_showWeekly: showWeeklyBox.checked
    property alias cfg_showResetTime: showResetTimeBox.checked
    property string cfg_resetTimeFormat
    property alias cfg_showModelList: showModelListBox.checked
    property alias cfg_popoverWidth: popoverWidthSpin.value
    property alias cfg_refreshIntervalMinutes: refreshIntervalSpin.value
    property alias cfg_refreshOnOpen: refreshOnOpenBox.checked
    property alias cfg_warningThreshold: warningSpin.value
    property alias cfg_criticalThreshold: criticalSpin.value
    property alias cfg_agyCommand: agyCommandField.text

    Kirigami.FormLayout {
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

        QQC.TextField {
            id: agyCommandField
            Kirigami.FormData.label: i18n("agy CLI command:")
            placeholderText: "agy"
        }
    }
}
