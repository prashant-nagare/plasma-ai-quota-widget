import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.kwindowsystem
import org.kde.plasma.plasmoid
import org.kde.taskmanager as TaskManager

// Desktop macOS Tahoe Liquid Glass container:
// In "auto" mode (matching macOS desktop widgets), renders Liquid Glass when an
// app window is active and smoothly transitions to a solid macOS card when on
// an empty desktop / Showing Desktop, while also honoring Tahoe's dimMode.
Item {
    id: glass

    property string materialStyle: "auto" // "auto" | "liquid_glass" | "tinted_glass" | "solid"
    property string appearance: "auto"    // "auto" | "dark" | "light"
    property real cornerRadius: 22
    property int blurStrength: 64         // 0..100
    property int tintOpacity: 28          // 5..90

    TaskManager.TasksModel {
        id: taskWindows
        groupMode: TaskManager.TasksModel.GroupDisabled
    }

    Loader {
        id: tahoeDesktopLoader
        property bool failed: false
        active: !failed
        source: Qt.resolvedUrl("TahoeDesktopBridge.qml")
        onStatusChanged: if (status === Loader.Error) failed = true
    }

    readonly property string systemDimMode: (tahoeDesktopLoader.status === Loader.Ready && tahoeDesktopLoader.item)
        ? String(tahoeDesktopLoader.item["dimMode"] || "auto")
        : "auto"
    readonly property bool hasActiveAppWindow: !KWindowSystem.showingDesktop && taskWindows.activeTask.valid
    readonly property bool autoWantGlass: systemDimMode === "always"
        || (systemDimMode !== "never" && hasActiveAppWindow)

    readonly property bool isGlass: materialStyle === "liquid_glass"
        || materialStyle === "tinted_glass"
        || (materialStyle === "auto" && autoWantGlass)
    readonly property bool isSolid: !isGlass
    readonly property bool isTinted: materialStyle === "tinted_glass"

    readonly property bool systemIsLight: Kirigami.ColorUtils.brightnessForColor(Kirigami.Theme.backgroundColor) === Kirigami.ColorUtils.Light
    readonly property bool lightMode: appearance === "light" || (appearance === "auto" && systemIsLight)
    readonly property color inkColor: lightMode ? "#121216" : "#ffffff"
    readonly property real clampedRadius: Math.max(0, Math.min(cornerRadius, width / 2, height / 2))

    function isLoader(node) {
        return node && node.sourceComponent !== undefined && node.item !== undefined;
    }

    function findRenderableSource(node) {
        if (!node) {
            return null;
        }
        if (isLoader(node)) {
            return findRenderableSource(node.item);
        }
        if (node.width > 0 && node.height > 0) {
            return node;
        }
        if (node.children && node.children.length > 0) {
            for (let i = 0; i < node.children.length; i++) {
                const inner = findRenderableSource(node.children[i]);
                if (inner) {
                    return inner;
                }
            }
        }
        return null;
    }

    function findWallpaperStackView(item) {
        if (!item) {
            return null;
        }
        if (item.currentItem !== undefined && item.busy !== undefined) {
            return item;
        }
        if (item.children) {
            for (let i = 0; i < item.children.length; i++) {
                const stack = findWallpaperStackView(item.children[i]);
                if (stack) {
                    return stack;
                }
            }
        }
        return null;
    }

    readonly property var wallpaperItem: {
        const c = Plasmoid.containment;
        if (!c || !c.wallpaperGraphicsObject) {
            return null;
        }
        return findRenderableSource(c.wallpaperGraphicsObject);
    }
    readonly property var wallpaperStackView: findWallpaperStackView(wallpaperItem)
    readonly property bool hasWallpaper: wallpaperItem !== null
        && wallpaperItem.width > 0 && wallpaperItem.height > 0

    property real offX: 0
    property real offY: 0
    property bool dirtyBurst: false

    function markDirty() {
        dirtyBurst = true;
        settleTimer.restart();
    }

    function updateGeometry() {
        if (!isGlass || !hasWallpaper || !wallpaperItem) {
            return;
        }
        const pt = glass.mapToItem(wallpaperItem, 0, 0);
        if (pt.x !== offX || pt.y !== offY) {
            offX = pt.x;
            offY = pt.y;
        }
        wallCrop.scheduleUpdate();
        markDirty();
    }

    Timer {
        id: settleTimer
        interval: 250
        repeat: false
        onTriggered: glass.dirtyBurst = false
    }

    Connections {
        target: glass.wallpaperStackView
        function onCurrentItemChanged() { glass.updateGeometry(); }
        function onBusyChanged() { glass.updateGeometry(); }
    }

    Connections {
        target: glass.parent
        ignoreUnknownSignals: true
        function onXChanged() { glass.updateGeometry(); }
        function onYChanged() { glass.updateGeometry(); }
    }

    onXChanged: updateGeometry()
    onYChanged: updateGeometry()
    onWidthChanged: updateGeometry()
    onHeightChanged: updateGeometry()
    onVisibleChanged: if (visible) Qt.callLater(updateGeometry)
    onWallpaperItemChanged: Qt.callLater(updateGeometry)
    onIsGlassChanged: if (isGlass) Qt.callLater(updateGeometry)
    Component.onCompleted: Qt.callLater(updateGeometry)

    // Layer 1: Live cropped + blurred + vibrant wallpaper backdrop (fades smoothly)
    ShaderEffectSource {
        id: wallCrop
        visible: false
        sourceItem: (glass.isGlass && glass.hasWallpaper) ? glass.wallpaperItem : null
        sourceRect: Qt.rect(glass.offX, glass.offY, Math.max(1, glass.width), Math.max(1, glass.height))
        live: glass.isGlass && glass.hasWallpaper && (glass.dirtyBurst || (glass.wallpaperStackView && glass.wallpaperStackView.busy))
        recursive: false
    }

    Rectangle {
        id: maskShape
        anchors.fill: parent
        radius: glass.clampedRadius
        color: "white"
        visible: false
        layer.enabled: true
    }

    MultiEffect {
        anchors.fill: parent
        opacity: (glass.isGlass && glass.hasWallpaper) ? 1.0 : 0.0
        visible: opacity > 0.01
        source: wallCrop
        blurEnabled: glass.blurStrength > 0
        blur: Math.max(0, Math.min(1, glass.blurStrength / 100.0))
        blurMax: 64
        saturation: glass.lightMode ? 0.16 : 0.24
        brightness: glass.lightMode ? 0.06 : -0.05
        maskEnabled: true
        maskSource: maskShape
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1.0

        Behavior on opacity {
            NumberAnimation {
                duration: 320
                easing.type: Easing.InOutQuad
            }
        }
    }

    // Layer 2: Glass tint or smooth transition to Solid macOS card
    Rectangle {
        anchors.fill: parent
        radius: glass.clampedRadius
        color: {
            if (glass.isSolid) {
                return glass.lightMode ? "#f5f5f7" : "#1c1c1e";
            }
            const baseOpacity = Math.max(0.05, Math.min(0.90, glass.tintOpacity / 100.0));
            const effectiveOpacity = glass.hasWallpaper
                ? (glass.isTinted ? Math.min(0.88, baseOpacity + 0.24) : baseOpacity)
                : (glass.isTinted ? 0.90 : 0.80);
            return glass.lightMode
                ? Qt.rgba(0.97, 0.98, 1.0, effectiveOpacity)
                : Qt.rgba(0.08, 0.09, 0.13, effectiveOpacity);
        }

        Behavior on color {
            ColorAnimation {
                duration: 320
                easing.type: Easing.InOutQuad
            }
        }
    }

    // Layer 3: Subtle macOS Liquid Glass vertical sheen
    Rectangle {
        anchors.fill: parent
        opacity: glass.isGlass ? 1.0 : 0.0
        visible: opacity > 0.01
        radius: glass.clampedRadius
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop {
                position: 0.0
                color: Qt.rgba(1, 1, 1, glass.lightMode ? 0.34 : 0.14)
            }
            GradientStop {
                position: 0.45
                color: Qt.rgba(1, 1, 1, glass.lightMode ? 0.06 : 0.02)
            }
            GradientStop {
                position: 1.0
                color: Qt.rgba(1, 1, 1, glass.lightMode ? 0.16 : 0.06)
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: 320
                easing.type: Easing.InOutQuad
            }
        }
    }

    // Layer 4: Luminous diagonal specular rim + subtle inner glow
    LiquidGlassRim {
        anchors.fill: parent
        z: 10
        cornerRadius: glass.clampedRadius
        lightMode: glass.lightMode
        subtle: glass.isSolid
        glowStrength: glass.isSolid ? 0.3 : 1.0
    }
}
