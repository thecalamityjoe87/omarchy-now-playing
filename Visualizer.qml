import QtQuick
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Spectrum bars fed by cava (raw ASCII output, see cava.conf). cava runs only
// while `active` is true; when cava is missing the item reports
// `available: false` so the panel can hide it.
Item {
  id: root

  property bool active: false
  property color color: Commons.Color.accent
  readonly property int barCount: 28
  property var levels: []
  property bool available: false

  // Probe once (and again each time the panel shows) so installing cava
  // later works without reloading the shell.
  Process {
    id: probe
    command: ["sh", "-c", "command -v cava"]
    onExited: function(exitCode) { root.available = exitCode === 0 }
  }
  Component.onCompleted: probe.running = true

  readonly property string configPath: decodeURIComponent(Qt.resolvedUrl("cava.conf").toString().substring(7))

  implicitHeight: Style.space(26)

  onActiveChanged: {
    if (!active) decay.restart()
    else if (!available && !probe.running) probe.running = true
  }

  Process {
    id: cava
    running: root.active && root.available
    command: ["cava", "-p", root.configPath]
    stdout: SplitParser {
      splitMarker: "\n"
      onRead: function(line) {
        if (line.length > 512) return
        var parts = line.split(";")
        var next = []
        for (var i = 0; i < parts.length && next.length < root.barCount; i++) {
          if (parts[i] === "") continue
          var v = parseInt(parts[i], 10)
          next.push(isFinite(v) ? Math.max(0, Math.min(100, v)) / 100 : 0)
        }
        root.levels = next
      }
    }
    onExited: function(exitCode) {
      // 127: not installed. Any early failure keeps us from respawning in a loop.
      if (exitCode !== 0 && root.active) root.available = false
    }
  }

  // Let the bars settle when playback stops instead of freezing mid-frame.
  Timer {
    id: decay
    interval: 40
    repeat: true
    onTriggered: {
      var next = []
      var any = false
      for (var i = 0; i < root.levels.length; i++) {
        var v = root.levels[i] * 0.8
        if (v > 0.01) any = true
        next.push(v > 0.01 ? v : 0)
      }
      root.levels = next
      if (!any || root.active) stop()
    }
  }

  Row {
    anchors.fill: parent
    spacing: Style.space(2)
    readonly property real barWidth: (width - spacing * (root.barCount - 1)) / root.barCount

    Repeater {
      model: root.barCount
      Item {
        required property int index
        width: parent.barWidth
        height: parent.height

        Rectangle {
          readonly property real level: index < root.levels.length ? root.levels[index] : 0
          anchors.bottom: parent.bottom
          width: parent.width
          height: Math.max(Style.space(2), parent.height * level)
          radius: Math.min(width / 2, Style.space(2))
          color: root.color
          opacity: 0.45 + 0.55 * level
        }
      }
    }
  }
}
