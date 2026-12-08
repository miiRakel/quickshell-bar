// Media.qml
// Bar icon for the media controller. Shows a music note glyph when at
// least one MPRIS player exists; entirely hidden otherwise.
//
//   Left click  -> toggle the media popup
//   Middle click-> toggle play/pause without opening the popup

import QtQuick
import Quickshell
import qs

MouseArea {
    id: root

    // For the minimal bar: Spotify's track and artist beside the icon. The
    // widget is then tied to Spotify and hidden while it is not running.
    property bool spotifyTitle: false
    readonly property var _player: spotifyTitle
        ? MediaService.spotifyPlayer : MediaService.currentPlayer
    readonly property string trackLine: {
        const p = root._player;
        if (!p) return "";
        const title = p.trackTitle || "";
        const artist = p.trackArtist || "";
        if (title && artist) return title + " · " + artist;
        return title || artist;
    }
    readonly property bool _titled: spotifyTitle && trackLine !== ""

    visible: spotifyTitle ? MediaService.spotifyPlayer !== null : MediaService.hasPlayers
    implicitWidth: !visible ? 0 : (_titled ? titleText.width + 28 : 22)
    implicitHeight: 22
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined

    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton

    onClicked: mouse => {
        if (mouse.button === Qt.LeftButton) {
            if (root.spotifyTitle) MediaService.pinPlayer(root._player);
            popup.toggle();
        } else if (mouse.button === Qt.MiddleButton) {
            if (!root.spotifyTitle) MediaService.togglePlay();
            else if (root._player && root._player.canTogglePlaying) root._player.togglePlaying();
        }
    }

    // Hover / active background pill
    Rectangle {
        anchors.fill: parent
        radius: Theme.radiusSmall
        color: popup.visible
            ? Theme.surfaceHi
            : (root.containsMouse ? Theme.surface : "transparent")
        Behavior on color { ColorAnimation { duration: Theme.animFast } }
    }

    // Music note glyph — Font Awesome 7 Solid \uf001. Always rendered;
    // the playback state is signalled by the popup's transport icons,
    // not by changing the bar glyph (Theme.accent and Theme.text are
    // visually indistinguishable on this palette anyway).
    BarIcon {
        id: noteIcon
        anchors.verticalCenter: parent.verticalCenter
        x: root._titled ? 4 : (root.width - width) / 2
        glyph: "\uf001"
    }

    Text {
        id: titleText
        visible: root._titled
        anchors.left: noteIcon.right
        anchors.leftMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, 260)
        elide: Text.ElideRight
        text: root.trackLine
        color: Theme.text
        font.family: Theme.fontMono
        font.pixelSize: Theme.fontSizeSmall
    }

    MediaPopup {
        id: popup
        anchorItem: root
    }

    BarTooltip {
        anchorItem: root
        show: root.containsMouse && !popup.visible
        text: root.trackLine || "Media"
    }
}
