import QtCore
import QtQuick
import com.xml

Text {
    id: linkItem
    property string linkItemText
    property string linkItemColor
    property string linkItemHoverColor
    property int linkItemSize
    property int linkItemAnimationTime
    function linkItemClick() {}
    text: linkItemText
    color: linkItemColor
    font.pixelSize: linkItemSize
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    ParallelAnimation {
        id: linkItemParallelAnimation
        ColorAnimation {
            target: linkItem
            property: "color"
            to: linkItem.linkItemHoverColor
            duration: linkItem.linkItemAnimationTime
        }
    }
    ParallelAnimation {
        id: linkItemParallelAnimationReverse
        ColorAnimation {
            target: linkItem
            property: "color"
            to: linkItem.linkItemColor
            duration: linkItem.linkItemAnimationTime
        }
    }
    MouseArea {
        id: linkItemMouseArea
        anchors.fill: parent
        hoverEnabled: true
        onEntered: {
            linkItemParallelAnimationReverse.stop()
            linkItemParallelAnimation.start()
        }
        onExited: {
            linkItemParallelAnimation.stop()
            linkItemParallelAnimationReverse.start()
        }
        onClicked: linkItemClick()
    }

    XML {
        id: linkItemXML
    }

    Component.onCompleted: {
        let items = ["linkItemAnimationTime", "linkItemSize", "linkItemColor", "linkItemHoverColor"]
        if (userSetting.value("themePackagePath", "") !== "") {
            for (let item in items)
                if (linkItemXML.getXmlByAttribute(userSetting.value("themePackagePath"), items[item]) !== "")
                    linkItem[items[item]] = linkItemXML.getXmlByAttribute(userSetting.value("themePackagePath"), items[item])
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