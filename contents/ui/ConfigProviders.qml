import QtQuick
import QtQuick.Controls as QQC
import org.kde.kcmutils as KCM
import org.kde.kirigami as Kirigami

KCM.SimpleKCM {
    id: page

    property alias cfg_providerAntigravity: agyEnabledBox.checked
    property alias cfg_agyCommand: agyCommandField.text
    property alias cfg_providerOpenRouter: openRouterEnabledBox.checked
    property alias cfg_openRouterApiKey: openRouterKeyField.text
    property alias cfg_providerCustom: customEnabledBox.checked
    property alias cfg_customProviderName: customNameField.text
    property alias cfg_customProviderCommand: customCmdField.text

    Kirigami.FormLayout {
        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Antigravity (agy)")
        }

        QQC.CheckBox {
            id: agyEnabledBox
            Kirigami.FormData.label: i18n("Status:")
            text: i18n("Enable Antigravity quota tracking")
        }

        QQC.TextField {
            id: agyCommandField
            Kirigami.FormData.label: i18n("CLI command:")
            enabled: agyEnabledBox.checked
            placeholderText: "agy"
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("OpenRouter API")
        }

        QQC.CheckBox {
            id: openRouterEnabledBox
            Kirigami.FormData.label: i18n("Status:")
            text: i18n("Enable OpenRouter credit tracking")
        }

        QQC.TextField {
            id: openRouterKeyField
            Kirigami.FormData.label: i18n("API key:")
            enabled: openRouterEnabledBox.checked
            echoMode: TextInput.Password
            placeholderText: i18n("Optional if OPENROUTER_API_KEY is set")
        }

        Kirigami.Separator {
            Kirigami.FormData.isSection: true
            Kirigami.FormData.label: i18n("Custom Provider Command")
        }

        QQC.CheckBox {
            id: customEnabledBox
            Kirigami.FormData.label: i18n("Status:")
            text: i18n("Enable custom shell command provider")
        }

        QQC.TextField {
            id: customNameField
            Kirigami.FormData.label: i18n("Display name:")
            enabled: customEnabledBox.checked
            placeholderText: "Custom Agent"
        }

        QQC.TextField {
            id: customCmdField
            Kirigami.FormData.label: i18n("Shell command:")
            enabled: customEnabledBox.checked
            placeholderText: "e.g. ~/.local/bin/my-agent-quota.sh"
        }

        QQC.Label {
            text: i18n("Command should print JSON on stdout: {\"percent\": 82, \"window\": \"5h\", \"reset_time\": \"...\"}")
            font: Kirigami.Theme.smallFont
            opacity: 0.65
            wrapMode: Text.WordWrap
        }
    }
}
