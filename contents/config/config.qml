import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Menu Bar")
        icon: "configure"
        source: "ConfigGeneral.qml"
    }
    ConfigCategory {
        name: i18n("Popover & Polling")
        icon: "preferences-system-time"
        source: "ConfigPopover.qml"
    }
    ConfigCategory {
        name: i18n("Providers")
        icon: "network-connect"
        source: "ConfigProviders.qml"
    }
}
