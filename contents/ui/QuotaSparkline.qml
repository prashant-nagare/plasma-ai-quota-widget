import QtQuick

Canvas {
    id: canvas

    property var points: []
    property color lineColor: "#34c759"
    property color inkColor: "#ffffff"

    implicitWidth: 120
    implicitHeight: 16
    antialiasing: true

    onPointsChanged: requestPaint()
    onLineColorChanged: requestPaint()
    onInkColorChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);

        const pts = Array.isArray(points) ? points : [];
        if (pts.length < 2 || width <= 4 || height <= 4) {
            return;
        }

        const padX = 2;
        const padY = 2.5;
        const plotW = width - padX * 2;
        const plotH = height - padY * 2;
        const stepX = plotW / Math.max(1, pts.length - 1);

        function yFor(val) {
            const clamped = Math.max(0, Math.min(100, Number(val) || 0));
            return padY + (1.0 - clamped / 100.0) * plotH;
        }

        // Subtle baseline
        ctx.strokeStyle = Qt.rgba(inkColor.r, inkColor.g, inkColor.b, 0.12);
        ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(padX, height - padY);
        ctx.lineTo(width - padX, height - padY);
        ctx.stroke();

        // Area gradient fill under curve
        const grad = ctx.createLinearGradient(0, padY, 0, height - padY);
        grad.addColorStop(0.0, Qt.rgba(lineColor.r, lineColor.g, lineColor.b, 0.22));
        grad.addColorStop(1.0, Qt.rgba(lineColor.r, lineColor.g, lineColor.b, 0.0));

        ctx.beginPath();
        ctx.moveTo(padX, height - padY);
        for (let i = 0; i < pts.length; i++) {
            ctx.lineTo(padX + i * stepX, yFor(pts[i]));
        }
        ctx.lineTo(padX + (pts.length - 1) * stepX, height - padY);
        ctx.closePath();
        ctx.fillStyle = grad;
        ctx.fill();

        // Crisp sparkline stroke
        ctx.beginPath();
        for (let j = 0; j < pts.length; j++) {
            const px = padX + j * stepX;
            const py = yFor(pts[j]);
            if (j === 0) {
                ctx.moveTo(px, py);
            } else {
                ctx.lineTo(px, py);
            }
        }
        ctx.strokeStyle = lineColor;
        ctx.lineWidth = 1.4;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        ctx.stroke();

        // Latest point dot
        const lastX = padX + (pts.length - 1) * stepX;
        const lastY = yFor(pts[pts.length - 1]);
        ctx.beginPath();
        ctx.arc(lastX, lastY, 2.0, 0, Math.PI * 2);
        ctx.fillStyle = lineColor;
        ctx.fill();
    }
}
