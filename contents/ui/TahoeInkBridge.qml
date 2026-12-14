import QtQuick
import org.kde.mac.tahoe.launcher as Tahoe

Item {
    id: bridge
    property Item targetItem: null
    property color baseColor: "white"
    property bool active: false
    readonly property color foreground: ink.foreground

    Tahoe.WallpaperInk {
        id: ink
        item: bridge.targetItem
        base: bridge.baseColor
        active: bridge.active
    }
}
