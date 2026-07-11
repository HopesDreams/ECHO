import QtCore
import QtQuick

Rectangle {
    id: comboTextInputItem

    property int comboTextInputItemLabelSize
    property int comboTextInputItemRadius
    property int comboTextInputItemIndex
    property int comboTextInputItemLength
    property var models
    property string comboTextInputItemBackgroundColor
    property string comboTextInputItemBackgroundSelectColor
    property string comboTextInputItemDefaultBorderColor
    property string comboTextInputItemFocusBorderColor
    property string comboTextInputItemLabelColor
    property string comboTextInputItemLabelSelectColor
    property string comboTextInputItemPlaceholderColor
    property string comboTextInputItemPlaceholderText
    function onEdit() {}

    radius: comboTextInputItemRadius
    color: textInput.activeFocus ? comboTextInputItemFocusBorderColor : comboTextInputItemDefaultBorderColor

    Rectangle {
        id: textInputBody
        anchors{
            fill: comboTextInputItem
            margins: 1
        }
        radius: comboTextInputItem.comboTextInputItemRadius
        color: comboTextInputItem.comboTextInputItemBackgroundColor
        TextInput {
            id: textInput
            anchors.fill: textInputBody
            leftPadding: comboTextInputItem.comboTextInputItemLabelSize / 2
            rightPadding: comboTextInputItem.comboTextInputItemLabelSize / 2
            clip: true
            text: comboTextInputItem.models[comboTextInputItem.comboTextInputItemIndex] ? comboTextInputItem.models[comboTextInputItem.comboTextInputItemIndex] : ""
            color: comboTextInputItem.comboTextInputItemLabelColor
            font.pixelSize: comboTextInputItem.comboTextInputItemLabelSize
            verticalAlignment: Text.AlignVCenter
            Text {
                id: textInputPlaceholder
                anchors.fill: textInput
                leftPadding: comboTextInputItem.comboTextInputItemLabelSize / 2
                rightPadding: comboTextInputItem.comboTextInputItemLabelSize / 2
                text: comboTextInputItem.comboTextInputItemPlaceholderText
                color: comboTextInputItem.comboTextInputItemPlaceholderColor
                font.pixelSize: comboTextInputItem.comboTextInputItemLabelSize
                verticalAlignment: Text.AlignVCenter
                visible: textInput.length === 0 && !textInput.activeFocus
            }
            onTextEdited: {
                comboTextInputItem.comboTextInputItemIndex = -1
                comboTextInputItem.onEdit()
            }
        }
    }
    property TextInput textInput: textInput

    ListView {
        id: comboTextInputItemListView
        visible: false
        anchors {
            top: parent.bottom
            left: parent.left
            right: parent.right
        }
        height: comboTextInputItem.height * (comboTextInputItem.models.length < comboTextInputItem.comboTextInputItemLength ? comboTextInputItem.models.length : comboTextInputItem.comboTextInputItemLength)
        clip: true
        model: comboTextInputItem.models.length
        delegate: Rectangle {
            id: comboTextInputItemListViewDelegate
            width: comboTextInputItemListView.width
            height: comboTextInputItem.height
            color: index === comboTextInputItem.comboTextInputItemIndex ? comboTextInputItem.comboTextInputItemBackgroundSelectColor : comboTextInputItem.comboTextInputItemBackgroundColor
            Text {
                id: comboTextInputItemListViewText
                anchors.centerIn: parent
                text: comboTextInputItem.models[index]
                color: index === comboTextInputItem.comboTextInputItemIndex ? comboTextInputItem.comboTextInputItemLabelSelectColor : comboTextInputItem.comboTextInputItemLabelColor
                font.pixelSize: comboTextInputItem.comboTextInputItemLabelSize
            }

            MouseArea {
                id: comboTextInputItemListViewMouseArea
                anchors.fill: parent
                hoverEnabled: true
                propagateComposedEvents: true
                onClicked: if (textInput.text !== comboTextInputItemListViewText.text) {
                    comboTextInputItem.comboTextInputItemIndex = index
                    textInput.text = comboTextInputItemListViewText.text
                    comboTextInputItem.onEdit()
                }
            }
        }
    }

    MouseArea {
        id: comboTextInputItemonExitedMouseArea
        visible: comboTextInputItemListView.visible
        width: parent.width
        height: parent.height + comboTextInputItemListView.height
        hoverEnabled: true
        propagateComposedEvents: true
        onPressed: function(mouse) {
            mouse.accepted = false
        }
        onExited: comboTextInputItemListView.visible = false
    }

    MouseArea {
        id: comboTextInputItemClickedMouseArea
        anchors.fill: parent
        onClicked: {
            if (comboTextInputItem.models.length !== 1 || comboTextInputItem.models[0] !== "")
                comboTextInputItemListView.visible = true
            textInput.forceActiveFocus()
        }
    }

    Component.onCompleted: {
        let items = ["comboTextInputItemLabelSize", "comboTextInputItemRadius", "comboTextInputItemBackgroundColor", "comboTextInputItemBackgroundSelectColor", "comboTextInputItemDefaultBorderColor", "comboTextInputItemFocusBorderColor", "comboTextInputItemLabelColor", "comboTextInputItemLabelSelectColor", "comboTextInputItemPlaceholderColor"]
        for (let item in items)
            if (XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item]) !== "")
                comboTextInputItem[items[item]] = XML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item])
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackages/Default.xml"
    }
}