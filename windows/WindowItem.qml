import QtCore
import QtQuick
import Qt5Compat.GraphicalEffects
import com.xml
import "qrc:/"

Window {
    id: window

    property var idMap: ({window, windowShadow, windowBackground, topMenu, topMenuMouseArea, quited, maximize,minimize,windowTopLeftMouseArea,windowTopRightMouseArea,windowBottomLeftMouseArea,windowBottomRightMouseArea,windowTopMouseArea,windowLeftMouseArea,windowRightMouseArea,windowBottomMouseArea})

    width: 960
    height: 720
    minimumWidth: 540
    minimumHeight: 420
    maximumWidth: screen.width
    maximumHeight: screen.height
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

    DropShadow {
        id: windowShadow
        anchors.fill: windowBackground
        radius: 12
        samples: 16
        color: "#aa000000"
        source: windowBackground
    }

    Rectangle {
        id: windowBackground
        anchors {
            fill: parent
            margins: window.visibility === Window.Windowed ? 16 : 0
        }
        radius: window.visibility === Window.Windowed ? 16 : 0
        color: "#444"
    }

    Rectangle {
        id: topMenu
        anchors {
            top: windowBackground.top
            left: windowBackground.left
            right: windowBackground.right
        }
        height: 32
        topLeftRadius: window.visibility === Window.Windowed ? 16 : 0
        topRightRadius: window.visibility === Window.Windowed ? 16 : 0
        color: "#222"

        MouseArea {
            id: topMenuMouseArea
            anchors.fill: parent
            onPressed: if (window.visibility === Window.Windowed) {
                window.startSystemMove()
                cursorShape = Qt.SizeAllCursor
            }
            onReleased: cursorShape = Qt.ArrowCursor
            onDoubleClicked:  if (window.visibility === Window.Windowed) window.visibility = Window.Maximized
                else window.visibility = Window.Windowed
        }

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
                Qt.quit()
            }
            anchors {
                top: parent.top
                right: parent.right
                bottom: parent.bottom
            }
            width: iconButtonItemIconSize * 3
            topRightRadius: window.visibility === Window.Windowed ? 16 : iconButtonItemRadius
        }

        IconButtonItem {
            id: maximize
            iconButtonItemAnimationTime: 100
            iconButtonItemIconSize: 16
            iconButtonItemRadius: 8
            iconButtonItemBackgroundColor: "transparent"
            iconButtonItemBackgroundHoverColor: "#888"
            iconButtonItemIconColor: "#aaa"
            iconButtonItemIconFontFamily: "0xProto Nerd Font Mono"
            iconButtonItemIconHoverColor: "#fff"
            iconButtonItemIconText: window.visibility === Window.Windowed ? "" : ""
            function iconButtonItemClick() {
                if (window.visibility === Window.Windowed) window.visibility = Window.Maximized
                else window.visibility = Window.Windowed
            }
            anchors {
                top: parent.top
                right: quited.left
                bottom: parent.bottom
            }
            width: iconButtonItemIconSize * 3
        }

        IconButtonItem {
            id: minimize
            iconButtonItemAnimationTime: 100
            iconButtonItemIconSize: 16
            iconButtonItemRadius: 8
            iconButtonItemBackgroundColor: "transparent"
            iconButtonItemBackgroundHoverColor: "#888"
            iconButtonItemIconColor: "#aaa"
            iconButtonItemIconFontFamily: "0xProto Nerd Font Mono"
            iconButtonItemIconHoverColor: "#fff"
            iconButtonItemIconText: ""
            function iconButtonItemClick() {
                window.visibility = Window.Minimized
            }
            anchors {
                top: parent.top
                right: maximize.left
                bottom: parent.bottom
            }
            width: iconButtonItemIconSize * 3
        }
    }

    MouseArea {
        id: windowTopLeftMouseArea
        anchors {
            top: parent.top
            left: parent.left
            margins: 16
        }
        width: 16
        height: 16
        cursorShape: Qt.SizeFDiagCursor
        onPositionChanged: if (window.visibility === Window.Windowed) startSystemResize(Qt.TopEdge | Qt.LeftEdge)
    }

    MouseArea {
        id: windowTopRightMouseArea
        anchors {
            top: parent.top
            right: parent.right
            margins: 16
        }
        width: 16
        height: 16
        cursorShape: Qt.SizeBDiagCursor
        onPositionChanged: if (window.visibility === Window.Windowed) startSystemResize(Qt.TopEdge | Qt.RightEdge)
    }

    MouseArea {
        id: windowBottomLeftMouseArea
        anchors {
            bottom: parent.bottom
            left: parent.left
            margins: 16
        }
        width: 16
        height: 16
        cursorShape: Qt.SizeBDiagCursor
        onPositionChanged: if (window.visibility === Window.Windowed) startSystemResize(Qt.BottomEdge | Qt.LeftEdge)
    }

    MouseArea {
        id: windowBottomRightMouseArea
        anchors {
            bottom: parent.bottom
            right: parent.right
            margins: 16
        }
        width: 16
        height: 16
        cursorShape: Qt.SizeFDiagCursor
        onPositionChanged: if (window.visibility === Window.Windowed) startSystemResize(Qt.BottomEdge | Qt.RightEdge)
    }

    MouseArea {
        id: windowTopMouseArea
        anchors {
            top: parent.top
            left: windowTopLeftMouseArea.right
            right: windowTopRightMouseArea.left
        }
        height: 16
        cursorShape: Qt.SizeVerCursor
        onPositionChanged: if (window.visibility === Window.Windowed) startSystemResize(Qt.TopEdge)
    }

    MouseArea {
        id: windowLeftMouseArea
        anchors {
            top: windowTopLeftMouseArea.bottom
            left: parent.left
            bottom: windowBottomLeftMouseArea.top
        }
        width: 16
        cursorShape: Qt.SizeHorCursor
        onPositionChanged: if (window.visibility === Window.Windowed) startSystemResize(Qt.LeftEdge)
    }

    MouseArea {
        id: windowRightMouseArea
        anchors {
            top: windowTopRightMouseArea.bottom
            right: parent.right
            bottom: windowBottomRightMouseArea.top
        }
        width: 16
        cursorShape: Qt.SizeHorCursor
        onPositionChanged: if (window.visibility === Window.Windowed) startSystemResize(Qt.RightEdge)
    }

    MouseArea {
        id: windowBottomMouseArea
        anchors {
            left: windowBottomLeftMouseArea.left
            right: windowBottomRightMouseArea.right
            bottom: parent.bottom
        }
        height: 16
        cursorShape: Qt.SizeVerCursor
        onPositionChanged: if (window.visibility === Window.Windowed) startSystemResize(Qt.BottomEdge)
    }

    XML {
        id: windowItemXML
    }

    Component.onCompleted: {
        let items = ["window", "windowShadow", "windowBackground", "topMenu", "topMenuMouseArea", "quited", "maximize", "minimize", "windowTopLeftMouseArea", "windowTopRightMouseArea", "windowBottomLeftMouseArea", "windowBottomRightMouseArea", "windowTopMouseArea", "windowLeftMouseArea", "windowRightMouseArea", "windowBottomMouseArea"]
        if (userSetting.value("themePackagePath", "") !== "")
            for (let item in items) {
                let xml = windowItemXML.getXmlByTagName(userSetting.value("themePackagePath"), items[item])
                for (let style in xml) {
                    idMap[items[item]][xml[style][0]] = xml[style][1]
                }
            }
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackage/Default.xml"
    }
}
