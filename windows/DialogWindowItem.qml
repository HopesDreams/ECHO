import QtCore
import QtQuick
import Qt5Compat.GraphicalEffects
import com.xml
import "qrc:/"

Window {
    id: dialogWindow

    property var idMap: ({dialogWindow, dialogWindowShadow, dialogWindowBackground, dialogWindowTopMenu, quited})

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
        id: dialogWindowTopMenu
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

    XML {
        id: dialogWindowItemXML
    }

    Component.onCompleted: {
        let items = ["dialogWindow", "dialogWindowShadow", "dialogWindowBackground", "dialogWindowTopMenu", "quited"]
        if (userSetting.value("themePackagePath", "") !== "")
            for (let item in items) {
                let xml = dialogWindowItemXML.getXmlByTagName(userSetting.value("themePackagePath"), items[item])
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