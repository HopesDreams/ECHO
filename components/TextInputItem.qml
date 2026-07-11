import QtCore
import QtQuick

Rectangle {
    id: textInputItem
    property int textInputItemLabelSize
    property int textInputItemRadius
    property string textInputItemBackgroundColor
    property string textInputItemDefaultBorderColor
    property string textInputItemFocusBorderColor
    property string textInputItemLabelColor
    property string textInputItemPlaceholderColor
    property string textInputItemPlaceholderText
    radius: textInputItemRadius
    color: textInput.activeFocus ? textInputItemFocusBorderColor : textInputItemDefaultBorderColor
    Rectangle {
        id: textInputBody
        anchors{
            fill: textInputItem
            margins: 1
        }
        radius: textInputItem.textInputItemRadius
        color: textInputItem.textInputItemBackgroundColor
        TextInput {
            id: textInput
            anchors.fill: textInputBody
            leftPadding: textInputItem.textInputItemLabelSize / 2
            rightPadding: textInputItem.textInputItemLabelSize / 2
            clip: true
            color: textInputItem.textInputItemLabelColor
            font.pixelSize: textInputItem.textInputItemLabelSize
            verticalAlignment: Text.AlignVCenter
            Text {
                id: textInputPlaceholder
                anchors.fill: textInput
                leftPadding: textInputItem.textInputItemLabelSize / 2
                rightPadding: textInputItem.textInputItemLabelSize / 2
                text: textInputItem.textInputItemPlaceholderText
                color: textInputItem.textInputItemPlaceholderColor
                font.pixelSize: textInputItem.textInputItemLabelSize
                verticalAlignment: Text.AlignVCenter
                visible: textInput.length === 0 && !textInput.activeFocus
            }
        }
    }
    property TextInput textInput: textInput

    Component.onCompleted: {
        let items = ["textInputItemLabelSize", "textInputItemRadius", "textInputItemBackgroundColor", "textInputItemDefaultBorderColor", "textInputItemFocusBorderColor", "textInputItemLabelColor", "textInputItemPlaceholderColor"]
        for (let item in items)
            if (XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item]) !== "")
                textInputItem[items[item]] = XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item])
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackages/Default.xml"
    }
}