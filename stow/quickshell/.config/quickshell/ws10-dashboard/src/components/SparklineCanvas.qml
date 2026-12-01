import QtQuick
import ".."

Canvas {
    id: canvas
    property var values: []

    onValuesChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()

    onPaint: {
        let ctx = getContext("2d");
        ctx.reset();
        if (!values || values.length < 2 || width <= 0 || height <= 0) return;

        let n = values.length;
        let padY = 3;
        let usableH = height - padY * 2;
        let stepX = width / (n - 1);

        let pts = [];
        for (let i = 0; i < n; i++) {
            let v = Math.max(0, Math.min(100, Number(values[i]) || 0));
            let px = i * stepX;
            let py = padY + usableH * (1 - v / 100.0);
            pts.push({ x: px, y: py });
        }

        let grad = ctx.createLinearGradient(0, 0, 0, height);
        grad.addColorStop(0.0, "rgba(148, 163, 184, 0.24)");
        grad.addColorStop(1.0, "rgba(148, 163, 184, 0.01)");

        ctx.beginPath();
        ctx.moveTo(pts[0].x, height);
        ctx.lineTo(pts[0].x, pts[0].y);
        for (let i = 1; i < pts.length; i++) {
            ctx.lineTo(pts[i].x, pts[i].y);
        }
        ctx.lineTo(pts[pts.length - 1].x, height);
        ctx.closePath();
        ctx.fillStyle = grad;
        ctx.fill();

        ctx.beginPath();
        ctx.moveTo(pts[0].x, pts[0].y);
        for (let i = 1; i < pts.length; i++) {
            ctx.lineTo(pts[i].x, pts[i].y);
        }
        ctx.strokeStyle = "#94A3B8";
        ctx.lineWidth = 1.6;
        ctx.stroke();
    }
}
