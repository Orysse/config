import QtQuick

// The fil at the bottom edge of a sheet that comes down from the top (feuille, launcher). While
// the sheet travels it is an oscilloscope trace, shaped by the music when levels are given (cava
// bars, 0-100) and by a plain wave otherwise; it lands flat. progress: 0 hidden, 1 in place.
Canvas {
    id: string
    property real progress: 1
    property var levels: []
    property color accent: "white"
    property real u: 1
    property real phase: 0
    readonly property bool moving: progress > 0 && progress < 1
    height: 32 * u

    onProgressChanged: requestPaint()
    onPhaseChanged: requestPaint()
    onAccentChanged: requestPaint()
    onWidthChanged: requestPaint()
    FrameAnimation {
        running: string.moving
        onTriggered: string.phase += frameTime * 14
    }

    onPaint: {
        const ctx = getContext("2d");
        ctx.reset();
        const mid = height / 2;
        // Calm at the start and on arrival, full swing halfway: the trace never pops in.
        const amp = (moving ? Math.sin(Math.PI * Math.min(1, progress)) : 0) * 13 * u;
        ctx.lineWidth = 4;
        ctx.lineJoin = "round";
        ctx.strokeStyle = accent;
        ctx.beginPath();
        const n = levels.length;
        for (let x = 0; x <= width; x += 6) {
            let y;
            if (n > 1) {
                // The spectrum read as a trace: each band one half-wave, alternating up and down.
                const f = x / width * (n - 1), i = Math.floor(f), k = f - i;
                const level = (levels[i] * (1 - k) + levels[Math.min(n - 1, i + 1)] * k) / 100;
                y = Math.sin(f * Math.PI + phase) * level;
            } else {
                y = 0.6 * Math.sin(x * 0.03 + phase) + 0.4 * Math.sin(x * 0.083 - phase * 0.7);
            }
            if (x === 0)
                ctx.moveTo(x, mid + y * amp);
            else
                ctx.lineTo(x, mid + y * amp);
        }
        ctx.stroke();
    }
}
