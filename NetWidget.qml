import QtQuick
import QtQuick.Layouts
import qs.sdk

Widget {
    id: root

    property bool sineWave: true
    property real lineThickness: 8
    property real updatesPerMinute: 30
    property var history: []

    readonly property string face: variant || "default"
    readonly property bool isCircle: face === "circle"
    readonly property bool isGraph: face === "graph"
    readonly property bool hasSystem: !!(plugin && plugin.system && plugin.permissions.has("system"))

    readonly property real rxRate: previewMode ? 5242880 : (hasSystem ? Number(plugin.system.netRx) : 0)
    readonly property real txRate: previewMode ? 1048576 : (hasSystem ? Number(plugin.system.netTx) : 0)
    readonly property real totalRate: (Number(rxRate) || 0) + (Number(txRate) || 0)
    readonly property real peakRateValue: Math.max(1024, history.reduce((p, s) => Math.max(p, s), totalRate))
    readonly property real fillRatio: Math.max(0, Math.min(1, totalRate / Math.max(1048576, peakRateValue)))
    readonly property real avgRateValue: history.length > 0 ? history.reduce((a, b) => a + b, 0) / history.length : 0

    readonly property color colorBase: plugin ? plugin.theme.surface0 : "#313244"
    readonly property color colorFill: plugin ? plugin.theme.mauve : "#cba6f7"
    readonly property color baseText: plugin ? plugin.theme.text : "#cdd6f4"
    readonly property color baseSubtext: plugin ? plugin.theme.subtext0 : "#a6adc8"
    readonly property color chipColor: plugin ? Qt.alpha(plugin.theme.surface1, 0.65) : Qt.rgba(0.27, 0.28, 0.35, 0.65)

    function s(v) {
        return plugin ? plugin.s(v) : v;
    }

    function t(key, fallback) {
        return (plugin && typeof plugin.t === "function") ? plugin.t(key, fallback) : fallback;
    }

    function formatRate(bps) {
        const b = Number(bps);
        if (!Number.isFinite(b) || b < 0) return "0 B/s";
        if (b >= 1024 * 1024) return (b / (1024 * 1024)).toFixed(1) + " MB/s";
        if (b >= 1024) return (b / 1024).toFixed(1) + " KB/s";
        return Math.round(b) + " B/s";
    }

    function sample() {
        if (!hasSystem && !previewMode) return;
        let next = history.slice(-59);
        next.push(totalRate);
        history = next;
    }

    function seedPreview() {
        let next = [];
        for (let i = 0; i < 60; i++) {
            next.push(Math.max(0, 3200000 + Math.sin(i * 0.25) * 1800000));
        }
        history = next;
    }

    Timer {
        interval: Math.max(1000, Math.round(60000 / Math.max(1, root.updatesPerMinute)))
        running: root.visible && !root.previewMode
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }

    Component.onCompleted: if (previewMode) seedPreview()
    onPreviewModeChanged: {
        if (previewMode) seedPreview();
        else history = [];
    }

    Loader {
        anchors.fill: parent
        sourceComponent: root.isCircle ? circleFace : (root.isGraph ? graphFace : defaultFace)
    }

    Component {
        id: defaultFace

        PluginCard {
            anchors.fill: parent
            baseColor: Qt.alpha(root.colorBase, 0.85)
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(12)
                spacing: root.s(4)

                RowLayout {
                    Layout.fillWidth: true

                    PluginIcon {
                        text: "󰖩"
                        color: root.baseSubtext
                        font.pixelSize: root.s(16)
                    }

                    Item { Layout.fillWidth: true }

                    PluginText {
                        text: root.t("widget_name", "NET")
                        color: root.baseSubtext
                        font.pixelSize: root.s(12)
                        font.weight: Font.DemiBold
                    }
                }

                Item { Layout.fillHeight: true }

                RowLayout {
                    Layout.fillWidth: true

                    PluginText {
                        text: "↓ " + root.formatRate(root.rxRate) + "  ↑ " + root.formatRate(root.txRate)
                        color: root.baseSubtext
                        font.pixelSize: root.s(10)
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    PluginText {
                        text: root.formatRate(root.totalRate)
                        color: root.baseText
                        font.pixelSize: root.s(20)
                        font.weight: Font.Black
                    }
                }
            }
        }
    }

    Component {
        id: circleFace

        Item {
            anchors.fill: parent

            readonly property real diameter: Math.min(width, height)

            Canvas {
                id: gaugeCanvas
                anchors.centerIn: parent
                width: parent.diameter
                height: parent.diameter
                antialiasing: true

                function buildPath(ctx, cx, cy, baseR, amp, lobes, a0, a1) {
                    const span = Math.max(0.001, a1 - a0);
                    const steps = Math.max(32, Math.ceil(span * 28));
                    ctx.beginPath();
                    for (let i = 0; i <= steps; i++) {
                        const a = a0 + span * (i / steps);
                        const r = baseR + (root.sineWave ? Math.sin(a * lobes) * amp : 0);
                        const x = cx + Math.cos(a) * r;
                        const y = cy + Math.sin(a) * r;
                        if (i === 0) ctx.moveTo(x, y);
                        else ctx.lineTo(x, y);
                    }
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.clearRect(0, 0, width, height);

                    const d = Math.min(width, height);
                    const lw = Math.max(root.s(4), d * Math.max(3, Math.min(16, root.lineThickness)) / root.s(135));
                    const amp = root.sineWave ? lw * 0.4 : 0;
                    const r = d / 2 - lw / 2 - amp - root.s(2);
                    const cx = width / 2;
                    const cy = height / 2;

                    buildPath(ctx, cx, cy, r, amp, 12, 0, Math.PI * 2);
                    ctx.closePath();
                    ctx.lineWidth = lw;
                    ctx.lineJoin = "round";
                    ctx.strokeStyle = Qt.alpha(root.colorBase, 0.85);
                    ctx.stroke();

                    if (root.fillRatio > 0.005) {
                        const start = -Math.PI / 2;
                        buildPath(ctx, cx, cy, r, amp, 12, start, start + Math.PI * 2 * root.fillRatio);
                        ctx.lineWidth = lw;
                        ctx.lineCap = "round";
                        ctx.lineJoin = "round";
                        ctx.strokeStyle = root.colorFill;
                        ctx.stroke();
                    }
                }

                Connections {
                    target: root
                    function onFillRatioChanged() { gaugeCanvas.requestPaint(); }
                    function onLineThicknessChanged() { gaugeCanvas.requestPaint(); }
                    function onSineWaveChanged() { gaugeCanvas.requestPaint(); }
                }
            }

            Column {
                anchors.centerIn: parent
                width: parent.diameter * 0.62
                spacing: root.s(1)

                PluginIcon {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: parent.width >= root.s(50)
                    text: "󰖩"
                    color: root.baseText
                    font.pixelSize: Math.round(parent.parent.diameter * 0.14)
                }

                PluginText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: root.formatRate(root.totalRate)
                    color: root.baseText
                    font.pixelSize: Math.round(parent.parent.diameter * 0.13)
                    font.weight: Font.Black
                    elide: Text.ElideRight
                }

                PluginText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: parent.parent.diameter >= root.s(88)
                    text: root.t("widget_name", "NET")
                    color: root.baseSubtext
                    font.pixelSize: Math.round(parent.parent.diameter * 0.09)
                    font.weight: Font.DemiBold
                }
            }
        }
    }

    Component {
        id: graphFace

        PluginCard {
            anchors.fill: parent
            baseColor: Qt.alpha(root.colorBase, 0.85)
            clip: true

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: root.s(10)
                spacing: root.s(4)

                PluginText {
                    text: root.t("network", "Network")
                    color: root.baseSubtext
                    font.pixelSize: root.s(12)
                    font.weight: Font.DemiBold
                }

                PluginText {
                    text: root.formatRate(root.totalRate)
                    color: root.baseText
                    font.pixelSize: root.height >= root.s(120) ? root.s(20) : root.s(16)
                    font.weight: Font.Black
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                PluginText {
                    text: "↓ " + root.formatRate(root.rxRate) + "  ↑ " + root.formatRate(root.txRate)
                    color: root.baseSubtext
                    font.pixelSize: root.s(10)
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Canvas {
                    id: graphCanvas
                    visible: root.height >= root.s(85)
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.minimumHeight: root.s(16)
                    antialiasing: true

                    onPaint: {
                        const ctx = getContext("2d");
                        ctx.clearRect(0, 0, width, height);
                        if (root.history.length < 2) return;

                        const maxV = Math.max(1024, root.peakRateValue);
                        const stepX = width / Math.max(1, root.history.length - 1);
                        const padY = root.s(2);
                        const drawH = Math.max(1, height - padY * 2);

                        ctx.beginPath();
                        ctx.lineWidth = root.s(2);
                        ctx.lineJoin = "round";
                        ctx.lineCap = "round";
                        ctx.strokeStyle = root.colorFill;

                        for (let i = 0; i < root.history.length; i++) {
                            const x = i * stepX;
                            const norm = Math.max(0, Math.min(1, root.history[i] / maxV));
                            const y = padY + drawH * (1 - norm);
                            if (i === 0) ctx.moveTo(x, y);
                            else ctx.lineTo(x, y);
                        }
                        ctx.stroke();
                    }

                    Connections {
                        target: root
                        function onHistoryChanged() { graphCanvas.requestPaint(); }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.s(6)
                    visible: root.height >= root.s(115)

                    Rectangle {
                        radius: height / 2
                        color: root.chipColor
                        implicitWidth: avgTxt.implicitWidth + root.s(12)
                        implicitHeight: avgTxt.implicitHeight + root.s(6)

                        PluginText {
                            id: avgTxt
                            anchors.centerIn: parent
                            text: root.t("avg", "Avg") + " " + root.formatRate(root.avgRateValue)
                            color: root.baseSubtext
                            font.pixelSize: root.s(9)
                            font.weight: Font.DemiBold
                        }
                    }

                    Rectangle {
                        radius: height / 2
                        color: root.chipColor
                        implicitWidth: peakTxt.implicitWidth + root.s(12)
                        implicitHeight: peakTxt.implicitHeight + root.s(6)

                        PluginText {
                            id: peakTxt
                            anchors.centerIn: parent
                            text: root.t("peak", "Peak") + " " + root.formatRate(root.peakRateValue)
                            color: root.baseSubtext
                            font.pixelSize: root.s(9)
                            font.weight: Font.DemiBold
                        }
                    }
                }
            }
        }
    }
}
