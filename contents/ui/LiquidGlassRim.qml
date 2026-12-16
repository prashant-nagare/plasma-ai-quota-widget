import QtQuick

// Multi-layered macOS Liquid Glass specular outline drawn along a rounded card edge.
Canvas {
    id: rim

    property real cornerRadius: 22
    property real lineWidth: 1.2
    property bool lightMode: false
    property real glowStrength: 1.0
    property bool subtle: false

    antialiasing: true

    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onCornerRadiusChanged: requestPaint()
    onLineWidthChanged: requestPaint()
    onLightModeChanged: requestPaint()
    onGlowStrengthChanged: requestPaint()
    onSubtleChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();

        const inset = rim.lineWidth / 2;
        const w = width - 2 * inset;
        const h = height - 2 * inset;
        if (w <= 0 || h <= 0) {
            return;
        }

        const r = Math.max(0, Math.min(cornerRadius - inset, w / 2, h / 2));
        const x = inset;
        const y = inset;

        function traceRoundedRect() {
            ctx.beginPath();
            ctx.moveTo(x + r, y);
            ctx.lineTo(x + w - r, y);
            ctx.arcTo(x + w, y, x + w, y + r, r);
            ctx.lineTo(x + w, y + h - r);
            ctx.arcTo(x + w, y + h, x + w - r, y + h, r);
            ctx.lineTo(x + r, y + h);
            ctx.arcTo(x, y + h, x, y + h - r, r);
            ctx.lineTo(x, y + r);
            ctx.arcTo(x, y, x + r, y, r);
            ctx.closePath();
        }

        // Outer dark keyline so bright glass specular stays crisp on light wallpapers
        traceRoundedRect();
        ctx.lineWidth = rim.lineWidth;
        ctx.strokeStyle = rim.subtle ? "rgba(0, 0, 0, 0.22)" : "rgba(0, 0, 0, 0.34)";
        ctx.stroke();

        // Diagonal specular highlight + opposing refraction glint
        const edge = ctx.createLinearGradient(0, 0, width * 0.35, height);
        if (rim.subtle) {
            edge.addColorStop(0.0, rim.lightMode ? "rgba(255, 255, 255, 0.45)" : "rgba(255, 255, 255, 0.22)");
            edge.addColorStop(0.5, "rgba(255, 255, 255, 0.04)");
            edge.addColorStop(1.0, rim.lightMode ? "rgba(0, 0, 0, 0.08)" : "rgba(255, 255, 255, 0.12)");
        } else {
            edge.addColorStop(0.0, rim.lightMode ? "rgba(255, 255, 255, 0.90)" : "rgba(255, 255, 255, 0.80)");
            edge.addColorStop(0.32, rim.lightMode ? "rgba(232, 244, 255, 0.44)" : "rgba(220, 238, 255, 0.34)");
            edge.addColorStop(0.55, "rgba(255, 255, 255, 0.08)");
            edge.addColorStop(0.76, "rgba(240, 232, 255, 0.22)");
            edge.addColorStop(1.0, rim.lightMode ? "rgba(255, 255, 255, 0.62)" : "rgba(255, 255, 255, 0.56)");
        }
        traceRoundedRect();
        ctx.lineWidth = rim.lineWidth;
        ctx.strokeStyle = edge;
        ctx.stroke();

        if (rim.subtle || rim.glowStrength <= 0) {
            return;
        }

        // Clipped inner top/bottom glass rim glow
        const reach = Math.max(1, Math.min(h / 2, r * 0.72));
        const stop = Math.min(0.48, reach / height);
        const ends = ctx.createLinearGradient(0, 0, 0, height);
        ends.addColorStop(0.0, "rgba(255, 255, 255, 0.85)");
        ends.addColorStop(stop, "rgba(255, 255, 255, 0.0)");
        ends.addColorStop(1.0 - stop, "rgba(255, 255, 255, 0.0)");
        ends.addColorStop(1.0, "rgba(255, 255, 255, 0.65)");

        ctx.save();
        traceRoundedRect();
        ctx.clip();
        ctx.strokeStyle = ends;
        ctx.globalAlpha = 0.09 * rim.glowStrength;
        ctx.lineWidth = rim.lineWidth + 4.0;
        ctx.stroke();
        ctx.globalAlpha = 0.16 * rim.glowStrength;
        ctx.lineWidth = rim.lineWidth + 1.8;
        ctx.stroke();
        ctx.restore();
    }
}
