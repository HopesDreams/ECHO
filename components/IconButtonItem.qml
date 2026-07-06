import QtCore
import QtQuick
import com.xml

Rectangle {
    id: iconButtonItem
    property int iconButtonItemAnimationTime
    property int iconButtonItemIconSize
    property int iconButtonItemRadius
    property string iconButtonItemBackgroundColor
    property string iconButtonItemBackgroundHoverColor
    property string iconButtonItemIconColor
    property string iconButtonItemIconFontFamily
    property string iconButtonItemIconHoverColor
    property string iconButtonItemIconText
    function iconButtonItemClick() {}
    radius: iconButtonItemRadius
    color: iconButtonItemBackgroundColor
    TextMetrics {
        id: iconButtonIconMetrics
        font {
            bold: true
            family: iconButtonItem.iconButtonItemIconFontFamily
            pixelSize: iconButtonItem.iconButtonItemIconSize
        }
        text: iconButtonItem.iconButtonItemIconText
    }
    ParallelAnimation {
        id: iconButtonItemParallelAnimation
        ColorAnimation {
            target: iconButtonItem
            property: "color"
            to: iconButtonItem.iconButtonItemBackgroundHoverColor
            duration: iconButtonItem.iconButtonItemAnimationTime
        }
    }
    ParallelAnimation {
        id: iconButtonItemParallelAnimationReverse
        ColorAnimation {
            target: iconButtonItem
            property: "color"
            to: iconButtonItem.iconButtonItemBackgroundColor
            duration: iconButtonItem.iconButtonItemAnimationTime
        }
    }
    Text {
        id: iconButtonIcon
        anchors.centerIn: parent
        width: iconButtonIconMetrics.width
        height: iconButtonIconMetrics.height
        text: iconButtonItem.iconButtonItemIconText
        color: iconButtonItem.iconButtonItemIconColor
        font.bold: true
        font.family: iconButtonItem.iconButtonItemIconFontFamily
        font.pixelSize: iconButtonItem.iconButtonItemIconSize
        ParallelAnimation {
            id: iconButtonIconParallelAnimation
            ColorAnimation {
                target: iconButtonIcon
                property: "color"
                to: iconButtonItem.iconButtonItemIconHoverColor
                duration: iconButtonItem.iconButtonItemAnimationTime
            }
        }
        ParallelAnimation {
            id: iconButtonIconParallelAnimationReverse
            ColorAnimation {
                target: iconButtonIcon
                property: "color"
                to: iconButtonItem.iconButtonItemIconColor
                duration: iconButtonItem.iconButtonItemAnimationTime
            }
        }
    }
    MouseArea {
        id: iconButtonItemMouseArea
        anchors.fill: iconButtonItem
        hoverEnabled: true
        onEntered: {
            iconButtonItemParallelAnimationReverse.stop()
            iconButtonIconParallelAnimationReverse.stop()
            iconButtonItemParallelAnimation.start()
            iconButtonIconParallelAnimation.start()
        }
        onExited: {
            iconButtonItemParallelAnimation.stop()
            iconButtonIconParallelAnimation.stop()
            iconButtonItemParallelAnimationReverse.start()
            iconButtonIconParallelAnimationReverse.start()
        }
        onClicked: iconButtonItemClick()
    }

    XML {
        id: iconButtonItemXML
    }

    Component.onCompleted: {
        let items = ["iconButtonItemAnimationTime", "iconButtonItemIconSize", "iconButtonItemRadius", "iconButtonItemBackgroundColor", "iconButtonItemBackgroundHoverColor", "iconButtonItemIconColor", "iconButtonItemIconFontFamily", "iconButtonItemIconHoverColor"]
        if (userSetting.value("themePackagePath", "") !== "") {
            for (let item in items)
                if (iconButtonItemXML.getXmlByAttribute(userSetting.value("themePackagePath"), items[item]) !== "")
                    iconButtonItem[items[item]] = iconButtonItemXML.getXmlByAttribute(userSetting.value("themePackagePath"), items[item])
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