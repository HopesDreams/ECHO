import QtCore
import QtQuick
import "qrc:/components"
import "qrc:/windows"

WindowItem {
    id: main

    property var pageSelectValue: ["languageSelect.qml", "userSign.qml", "userLogin.qml"]
    property int pageSelectIndex: userInformation.value("uid", "") === "" ? 0 : 2

    Loader {
        id: mainLoader
        anchors.horizontalCenter: parent.horizontalCenter
        y: userInformation.value("uid", "") === "" ? parent.height / 2 - height : main.height / 3
        width: userInformation.value("uid", "") === "" ? 284 : main.width - 96
        height: userInformation.value("uid", "") === "" ? 48 : main.height - y
        source: "qrc:/pages/" + main.pageSelectValue[pageSelectIndex]
    }

    LinkItem {
        id: previousLink
        visible: main.pageSelectIndex > 0 ? true : false
        linkItemText: qsTr("上一步")
        linkItemColor: "#888"
        linkItemHoverColor: "#222"
        linkItemSize: 24
        linkItemAnimationTime: 100
        function linkItemClick() {
            if (main.pageSelectIndex > 0) main.pageSelectIndex--
            switch (main.pageSelectIndex) {
                case 0:
                    mainLoader.y = parent.height / 2 - height
                    mainLoader.width = 284
                    mainLoader.height = 48
                    break;
                default:
                    break;
            }
        }
        anchors {
            left: parent.left
            bottom: parent.bottom
            margins: 48
        }
        width: 72
        height: 24
        font.bold: true
    }

    LinkItem {
        id: nextLink
        visible: main.pageSelectIndex < main.pageSelectValue.length - 1 ? true : false
        linkItemText: qsTr("下一步")
        linkItemColor: "#888"
        linkItemHoverColor: "#222"
        linkItemSize: 24
        linkItemAnimationTime: 100
        function linkItemClick() {
            if (main.pageSelectIndex < main.pageSelectValue.length - 1) main.pageSelectIndex++
            switch (main.pageSelectIndex) {
                case 1:
                    mainLoader.y = main.height / 3
                    mainLoader.width = main.width - 96
                    mainLoader.height = main.height - mainLoader.y
                    break;
                default:
                    break;
            }
        }
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: 48
        }
        width: 72
        height: 24
        font.bold: true
    }

    Settings {
        id: userInformation
        category: "userInformation"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userInformation.conf"
        property string src
        property string uid
        property string userName
        property string headImagePath
    }
}
