import QtCore
import QtQuick
import com.xml

Rectangle {
    id: buttonItem
    property int buttonItemAnimationTime
    property int buttonItemLabelSize
    property int buttonItemRadius
    property string buttonItemBackgroundColor
    property string buttonItemBackgroundHoverColor
    property string buttonItemLabelColor
    property string buttonItemLabelHoverColor
    property string buttonItemLabelText
    function buttonItemClick() {}
    radius: buttonItemRadius
    color: buttonItemBackgroundColor
    ParallelAnimation {
        id: buttonItemParallelAnimation
        ColorAnimation {
            target: buttonItem
            property: "color"
            to: buttonItem.buttonItemBackgroundHoverColor
            duration: buttonItem.buttonItemAnimationTime
        }
    }
    ParallelAnimation {
        id: buttonItemParallelAnimationReverse
        ColorAnimation {
            target: buttonItem
            property: "color"
            to: buttonItem.buttonItemBackgroundColor
            duration: buttonItem.buttonItemAnimationTime
        }
    }
    Text {
        id: buttonItemLabel
        anchors.centerIn: buttonItem
        text: buttonItem.buttonItemLabelText
        color: buttonItem.buttonItemLabelColor
        font.bold: true
        font.pixelSize: buttonItem.buttonItemLabelSize
        ParallelAnimation {
            id: buttonItemLabelParallelAnimation
            ColorAnimation {
                target: buttonItemLabel
                property: "color"
                to: buttonItem.buttonItemLabelHoverColor
                duration: buttonItem.buttonItemAnimationTime
            }
        }
        ParallelAnimation {
            id: buttonItemLabelParallelAnimationReverse
            ColorAnimation {
                target: buttonItemLabel
                property: "color"
                to: buttonItem.buttonItemLabelColor
                duration: buttonItem.buttonItemAnimationTime
            }
        }
    }
    MouseArea {
        id: buttonItemMouseArea
        anchors.fill: buttonItem
        hoverEnabled: true
        onEntered: {
            buttonItemParallelAnimationReverse.stop()
            buttonItemLabelParallelAnimationReverse.stop()
            buttonItemParallelAnimation.start()
            buttonItemLabelParallelAnimation.start()
        }
        onExited: {
            buttonItemParallelAnimation.stop()
            buttonItemLabelParallelAnimation.stop()
            buttonItemParallelAnimationReverse.start()
            buttonItemLabelParallelAnimationReverse.start()
        }
        onClicked: buttonItemClick()
    }

    XML {
        id: buttonItemXML
    }

    Component.onCompleted: {
        let items = ["buttonItemAnimationTime", "buttonItemLabelSize", "buttonItemRadius", "buttonItemBackgroundColor", "buttonItemBackgroundHoverColor", "buttonItemLabelColor", "buttonItemLabelHoverColor"]
        if (userSetting.value("themePackagePath", "") !== "") {
            for (let item in items)
                if (buttonItemXML.getXmlByAttribute(userSetting.value("themePackagePath"), items[item]) !== "")
                    buttonItem[items[item]] = buttonItemXML.getXmlByAttribute(userSetting.value("themePackagePath"), items[item])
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