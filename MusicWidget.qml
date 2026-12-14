import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris
import qs.Ui
import qs.Commons
import qs.Commons as Commons
import "Playback.js" as Playback

Panel {
  id: root
  moduleName: "omarchy.media"
  ipcTarget: "thecalamityjoe87.now-playing"

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }

  // The cloned media service keeps Omarchy's player selection and hotkeys.
  readonly property var mediaService: bar?.shell?.firstPartyServiceFor("omarchy.media")
  readonly property var activePlayer: mediaService ? mediaService.activePlayer : null
  readonly property var sourcePlayers: mediaService ? mediaService.sourcePlayers : []
  readonly property string title: activePlayer ? (activePlayer.trackTitle || strings.t("unknownTrack")) : strings.t("nothingPlaying")
  readonly property string artist: activePlayer ? (activePlayer.trackArtist || strings.t("unknownArtist")) : strings.t("startMusic")
  readonly property color detailColor: Commons.Color.popups.text

  readonly property string papercraftDir: Quickshell.env("HOME") + "/.local/state/omarchy/current/icons/"

  // Track bar state. MPRIS doesn't push position updates, so poll while visible.
  property real trackPosition: 0
  readonly property real trackLength: activePlayer && activePlayer.lengthSupported ? Math.max(0, activePlayer.length) : 0
  readonly property bool hasLength: trackLength > 0 && !!activePlayer && activePlayer.positionSupported
  readonly property bool seekable: Playback.canSeek(activePlayer)

  function syncPosition() {
    if (!activePlayer || !activePlayer.positionSupported) { trackPosition = 0; return }
    activePlayer.positionChanged()
    trackPosition = Math.max(0, Math.min(trackLength || activePlayer.position, activePlayer.position))
  }
  onActivePlayerChanged: syncPosition()
  onOpenedChanged: if (opened) syncPosition()

  Timer {
    interval: 500
    repeat: true
    running: root.opened && !!root.activePlayer && root.activePlayer.isPlaying
    onTriggered: root.syncPosition()
  }
  Connections {
    target: root.activePlayer
    ignoreUnknownSignals: true
    function onTrackTitleChanged() { root.syncPosition() }
    function onPostTrackChanged() { root.syncPosition() }
  }

  // Icon names to try for a player, best first: the desktop entry's icon,
  // then names Papercraft commonly uses (spotify -> spotify-client).
  function appIconCandidates(player) {
    if (!player) return []
    var raw = []
    var keys = [player.desktopEntry, player.identity]
    for (var i = 0; i < keys.length; i++) {
      if (!keys[i]) continue
      var entry = DesktopEntries.heuristicLookup(String(keys[i]))
      if (entry && entry.icon) raw.push(String(entry.icon))
    }
    var ids = [player.desktopEntry, player.identity]
    for (var j = 0; j < ids.length; j++) {
      var id = String(ids[j] || "").toLowerCase().replace(/\s+/g, "-")
      if (id) { raw.push(id); raw.push(id + "-client") }
    }
    var out = []
    for (var k = 0; k < raw.length; k++) {
      var name = raw[k]
      var ok = name.charAt(0) === "/"
        ? /^\/[^\x00-\x1f]{1,1024}$/.test(name) && name.indexOf("..") === -1
        : /^[A-Za-z0-9._+-]{1,128}$/.test(name)
      if (ok && out.indexOf(name) === -1) out.push(name)
    }
    return out
  }

  // Papercraft (theme-colored) files first, then the system icon theme.
  function appIconSources(player) {
    var names = appIconCandidates(player)
    var out = []
    for (var i = 0; i < names.length; i++) {
      if (names[i].charAt(0) === "/") out.push("file://" + names[i])
      else out.push("file://" + papercraftDir + names[i] + ".svg")
    }
    for (var j = 0; j < names.length; j++) {
      if (names[j].charAt(0) === "/") continue
      var themed = Quickshell.iconPath(names[j], true)
      if (themed) { out.push(themed); break }
    }
    return out
  }

  function sourceName(player) {
    if (!player) return ""
    var entry = player.desktopEntry ? DesktopEntries.heuristicLookup(String(player.desktopEntry)) : null
    return String(player.identity || (entry && entry.name) || player.desktopEntry || strings.t("mediaSource"))
  }

  readonly property bool canShuffle: !!(activePlayer && activePlayer.canControl && activePlayer.shuffleSupported)
  readonly property bool canLoop: !!(activePlayer && activePlayer.canControl && activePlayer.loopSupported)
  readonly property int loopMode: activePlayer && activePlayer.loopSupported ? activePlayer.loopState : MprisLoopState.None

  function toggleShuffle() {
    if (canShuffle) activePlayer.shuffle = !activePlayer.shuffle
  }

  // Off -> repeat all -> repeat one -> off, like most players.
  function cycleLoop() {
    if (!canLoop) return
    activePlayer.loopState = loopMode === MprisLoopState.None ? MprisLoopState.Playlist
      : loopMode === MprisLoopState.Playlist ? MprisLoopState.Track
      : MprisLoopState.None
  }

  function previousOrRestart() {
    Playback.previousOrRestart(root.activePlayer)
  }

  Artwork {
    id: artwork
    url: root.opened && root.activePlayer ? (root.activePlayer.trackArtUrl || "") : ""
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰝚"
    tooltipText: strings.t("music")
    onPressed: function(mouseButton) {
      if (mouseButton === Qt.LeftButton) root.toggle()
    }
  }

  KeyboardPanel {
    id: popup
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.opened
    focusTarget: column
    contentWidth: popup.fittedContentWidth(Style.space(340))
    contentHeight: popup.fittedContentHeight(column.implicitHeight)

    Column {
      id: column
      focus: true
      Keys.onEscapePressed: root.close()
      anchors.fill: parent
      spacing: Style.space(8)

      // Source: which app is playing.
      Row {
        id: sourceHeader
        visible: !!root.activePlayer
        spacing: Style.space(6)
        width: parent.width

        Item {
          width: Style.space(20)
          height: Style.space(20)
          anchors.verticalCenter: parent.verticalCenter

          Image {
            id: sourceIcon
            anchors.fill: parent
            sourceSize.width: 64
            sourceSize.height: 64
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true
            readonly property var candidates: root.appIconSources(root.activePlayer)
            property int attempt: 0
            onCandidatesChanged: attempt = 0
            source: attempt < candidates.length ? candidates[attempt] : ""
            onStatusChanged: if (status === Image.Error) attempt++
            visible: status === Image.Ready
          }

          Text {
            anchors.centerIn: parent
            visible: sourceIcon.status !== Image.Ready
            textFormat: Text.PlainText
            text: "󰝚"
            color: root.detailColor
            font.family: Style.font.family
            font.pixelSize: Style.font.body
          }
        }

        Text {
          textFormat: Text.PlainText
          anchors.verticalCenter: parent.verticalCenter
          width: parent.width - Style.space(26)
          text: root.sourceName(root.activePlayer).slice(0, 256)
          color: root.detailColor
          opacity: 0.7
          font.family: Style.font.family
          font.pixelSize: Style.font.title
          font.bold: true
          elide: Text.ElideRight
        }
      }

      Item {
        width: parent.width
        height: Math.max(artFrame.height, trackInfo.y + trackInfo.implicitHeight)

        FontMetrics {
          id: titleMetrics
          font.family: Style.font.family
          font.pixelSize: Math.round(Style.font.title * 1.4)
          font.bold: true
        }

        BorderSurface {
          id: artFrame
          width: Style.space(104)
          height: Style.space(104)
          radius: Style.space(8)
          color: Style.normalFillFor(root.detailColor, Commons.Color.accent)
          borderSpec: Border.controlSpec("normal", root.detailColor, Commons.Color.accent)

          Image {
            id: albumArt
            anchors.fill: parent
            anchors.margins: Style.space(2)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            source: artwork.source
            sourceSize.width: 512
            sourceSize.height: 512
            cache: false
            visible: false
          }

          // Draws the art clipped to the frame's rounded corners.
          MultiEffect {
            anchors.fill: albumArt
            source: albumArt
            visible: albumArt.status === Image.Ready
            maskEnabled: true
            maskSource: artMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 1.0
          }

          Rectangle {
            id: artMask
            anchors.fill: albumArt
            radius: Math.max(0, artFrame.radius - Style.space(2))
            visible: false
            layer.enabled: true
            layer.smooth: true
          }

          Text {
            anchors.centerIn: parent
            visible: albumArt.status !== Image.Ready
            text: "󰝚"
            color: root.detailColor
            opacity: 0.6
            font.family: Style.font.family
            font.pixelSize: Style.font.displayLarge
          }
        }

        Column {
          id: trackInfo
          spacing: Style.space(2)
          anchors.left: artFrame.right
          anchors.leftMargin: Style.space(12)
          anchors.right: parent.right
          anchors.top: artFrame.top
          // Lift the title by the gap above its capitals so the cap tops meet the art's top edge.
          anchors.topMargin: -Math.max(0, Math.round(titleMetrics.ascent + titleMetrics.tightBoundingRect("H").y))

          Text {
            textFormat: Text.PlainText
            text: root.title.slice(0, 4096)
            color: root.detailColor
            font.family: Style.font.family
            font.pixelSize: Math.round(Style.font.title * 1.4)
            font.bold: true
            lineHeight: 0.95
            maximumLineCount: 2
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            width: parent.width
          }

          Text {
            textFormat: Text.PlainText
            text: root.artist.slice(0, 4096)
            color: root.detailColor
            opacity: 0.75
            font.family: Style.font.family
            font.pixelSize: Math.round(Style.font.title * 1.05)
            maximumLineCount: 1
            elide: Text.ElideRight
            wrapMode: Text.Wrap
            width: parent.width
            visible: text !== ""
          }

          Text {
            textFormat: Text.PlainText
            text: root.activePlayer && root.activePlayer.trackAlbum ? root.activePlayer.trackAlbum.slice(0, 4096) : ""
            color: root.detailColor
            opacity: 0.55
            font.family: Style.font.family
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
            width: parent.width
            visible: text !== ""
          }
        }

        // Fills the room under the track text, down to the art's bottom edge.
        Visualizer {
          id: visualizer
          anchors.left: trackInfo.left
          anchors.right: trackInfo.right
          anchors.bottom: artFrame.bottom
          anchors.bottomMargin: Style.space(2)
          height: Math.min(Style.space(40), artFrame.y + artFrame.height - (trackInfo.y + trackInfo.height) - Style.space(10))
          active: root.opened && !!root.activePlayer && root.activePlayer.isPlaying
          color: Commons.Color.accent
          visible: available && height >= Style.space(12)
        }
      }

      // A little room between the art block and the track bar.
      Item { width: 1; height: Style.space(6) }

      // Track bar: elapsed, seekable position, length.
      Row {
        visible: root.hasLength
        width: parent.width
        spacing: Style.space(8)

        Text {
          id: elapsedLabel
          anchors.verticalCenter: parent.verticalCenter
          width: lengthLabel.implicitWidth
          horizontalAlignment: Text.AlignRight
          textFormat: Text.PlainText
          text: Playback.formatTime(seekBar.dragging ? seekBar.liveValue : root.trackPosition)
          color: root.detailColor
          opacity: 0.65
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.features: { "tnum": 1 }
        }

        PanelSlider {
          id: seekBar
          objectName: "seekBar"
          anchors.verticalCenter: parent.verticalCenter
          bar: root.bar
          width: parent.width - elapsedLabel.width - lengthLabel.width - parent.spacing * 2
          implicitHeight: Style.space(18)
          minimum: 0
          maximum: Math.max(1, root.trackLength)
          step: 1
          value: root.trackPosition
          enabled: root.seekable
          trackColor: Style.selectedFillFor(root.detailColor, Commons.Color.accent)
          fillColor: Commons.Color.accent
          knobColor: root.detailColor
          trackHeight: Math.max(3, Style.space(3))
          knobSize: root.seekable ? Math.max(10, Style.space(11)) : 0
          onReleased: function(v) {
            if (root.seekable) {
              root.activePlayer.position = v
              root.trackPosition = v
            }
          }
        }

        Text {
          id: lengthLabel
          anchors.verticalCenter: parent.verticalCenter
          textFormat: Text.PlainText
          text: Playback.formatTime(root.trackLength)
          color: root.detailColor
          opacity: 0.65
          font.family: Style.font.family
          font.pixelSize: Style.font.body
          font.features: { "tnum": 1 }
        }
      }

      Row {
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: Style.space(14)

        MediaControl {
          objectName: "shuffleButton"
          anchors.verticalCenter: parent.verticalCenter
          visible: root.canShuffle
          iconText: "󰒝"
          active: !!(root.activePlayer && root.activePlayer.shuffle)
          tooltipText: active ? strings.t("shuffleOn") : strings.t("shuffleOff")
          foreground: root.detailColor
          onClicked: root.toggleShuffle()
        }

        MediaControl {
          objectName: "previousButton"
          anchors.verticalCenter: parent.verticalCenter
          iconText: Commons.I18n.rightToLeft ? "󰒭" : "󰒮"
          tooltipText: strings.t("previous")
          foreground: root.detailColor
          enabled: Playback.canGoBack(root.activePlayer)
          onClicked: root.previousOrRestart()
        }

        MediaControl {
          objectName: "playPauseButton"
          anchors.verticalCenter: parent.verticalCenter
          primary: true
          iconText: root.activePlayer && root.activePlayer.isPlaying ? "󰏤" : "󰐊"
          tooltipText: root.activePlayer && root.activePlayer.isPlaying ? strings.t("pause") : strings.t("play")
          foreground: root.detailColor
          enabled: !!(root.activePlayer && (root.activePlayer.canTogglePlaying || (root.activePlayer.isPlaying ? root.activePlayer.canPause : root.activePlayer.canPlay)))
          onClicked: if (root.mediaService) root.mediaService.runAction("playPause", false, root.mediaService.playerKey(root.activePlayer))
        }

        MediaControl {
          objectName: "nextButton"
          anchors.verticalCenter: parent.verticalCenter
          iconText: Commons.I18n.rightToLeft ? "󰒮" : "󰒭"
          tooltipText: strings.t("next")
          foreground: root.detailColor
          enabled: !!(root.activePlayer && root.activePlayer.canGoNext)
          onClicked: if (root.mediaService) root.mediaService.runAction("next", false, root.mediaService.playerKey(root.activePlayer))
        }

        MediaControl {
          objectName: "loopButton"
          anchors.verticalCenter: parent.verticalCenter
          visible: root.canLoop
          iconText: root.loopMode === MprisLoopState.Track ? "󰑘" : "󰑖"
          active: root.loopMode !== MprisLoopState.None
          tooltipText: root.loopMode === MprisLoopState.Track ? strings.t("repeatOne")
            : root.loopMode === MprisLoopState.Playlist ? strings.t("repeatAll")
            : strings.t("repeatOff")
          foreground: root.detailColor
          onClicked: root.cycleLoop()
        }
      }

      PanelSeparator {
        visible: root.sourcePlayers.length > 1
        foreground: root.detailColor
      }

      Column {
        id: sourceList
        visible: root.sourcePlayers.length > 1
        width: parent.width
        spacing: Style.space(4)

        Repeater {
          model: root.sourcePlayers

          BorderSurface {
            id: sourceRow
            required property var modelData

            readonly property var player: modelData
            readonly property bool selected: root.activePlayer && player
              && root.mediaService.playerKey(root.activePlayer) === root.mediaService.playerKey(player)
            readonly property string sourceTitle: player ? (player.trackTitle || player.identity || player.desktopEntry || strings.t("mediaSource")) : strings.t("mediaSource")
            readonly property string sourceDetail: player && player.trackArtist ? player.trackArtist : (player && player.identity ? player.identity : "")

            width: sourceList.width
            height: sourceInner.implicitHeight + Style.space(10)
            radius: Style.cornerRadius
            color: selected ? Style.selectedFillFor(root.detailColor, Commons.Color.accent) : "transparent"
            borderSpec: selected ? Border.controlSpec("normal", root.detailColor, Commons.Color.accent) : Border.none()

            Row {
              id: sourceInner
              anchors.left: parent.left
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              anchors.leftMargin: sourceRow.borderLeft + Style.space(8)
              anchors.rightMargin: sourceRow.borderRight + Style.space(8)
              spacing: Style.space(8)

              Text {
                textFormat: Text.PlainText
                text: sourceRow.player && sourceRow.player.isPlaying ? "󰏤" : "󰐊"
                color: root.detailColor
                font.family: Style.font.family
                font.pixelSize: Style.font.body
                width: Style.space(18)
                horizontalAlignment: Text.AlignHCenter
                anchors.verticalCenter: parent.verticalCenter
              }

              Column {
                width: parent.width - Style.space(26)
                spacing: Style.space(1)
                anchors.verticalCenter: parent.verticalCenter

                Text {
                  textFormat: Text.PlainText
                  text: sourceRow.sourceTitle.slice(0, 4096)
                  color: root.detailColor
                  font.family: Style.font.family
                  font.pixelSize: Style.font.bodySmall
                  font.bold: sourceRow.selected
                  elide: Text.ElideRight
                  width: parent.width
                }

                Text {
                  textFormat: Text.PlainText
                  text: sourceRow.sourceDetail.slice(0, 4096)
                  color: root.detailColor
                  opacity: 0.65
                  font.family: Style.font.family
                  font.pixelSize: Style.font.caption
                  elide: Text.ElideRight
                  width: parent.width
                  visible: text !== ""
                }
              }
            }

            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: if (root.mediaService) root.mediaService.selectPlayer(root.mediaService.playerKey(sourceRow.player))
            }
          }
        }
      }
    }
  }
}
