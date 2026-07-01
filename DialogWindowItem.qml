import QtQuick
import Qt5Compat.GraphicalEffects
import "qrc:/components"

Window {
    id: dialogWindow

    function onClose() {}

    width: 540
    height: 420
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

    DropShadow {
        id: dialogWindowShadow
        anchors.fill: dialogWindowBackground
        radius: 12
        samples: 16
        color: "#aa000000"
        source: dialogWindowBackground
    }

    Rectangle {
        id: dialogWindowBackground
        anchors {
            fill: parent
            margins: dialogWindow.visibility === Window.Windowed ? 16 : 0
        }
        radius: dialogWindow.visibility === Window.Windowed ? 16 : 0
        color: "#444"
    }

    Rectangle {
        id: topMenu
        anchors {
            top: dialogWindowBackground.top
            left: dialogWindowBackground.left
            right: dialogWindowBackground.right
        }
        height: 32
        topLeftRadius: dialogWindow.visibility === Window.Windowed ? 16 : 0
        topRightRadius: dialogWindow.visibility === Window.Windowed ? 16 : 0
        color: "#222"

        IconButtonItem {
            id: quited
            iconButtonItemAnimationTime: 100
            iconButtonItemIconSize: 16
            iconButtonItemRadius: 8
            iconButtonItemBackgroundColor: "transparent"
            iconButtonItemBackgroundHoverColor: "#888"
            iconButtonItemIconColor: "#aaa"
            iconButtonItemIconFontFamily: "0xProto Nerd Font Mono"
            iconButtonItemIconHoverColor: "#fff"
            iconButtonItemIconText: ""
            function iconButtonItemClick() {
                dialogWindow.onClose()
                dialogWindow.destroy()
            }
            anchors {
                top: parent.top
                right: parent.right
                bottom: parent.bottom
            }
            width: iconButtonItemIconSize * 3
            topRightRadius: dialogWindow.visibility === Window.Windowed ? 16 : iconButtonItemRadius
        }
    }
}