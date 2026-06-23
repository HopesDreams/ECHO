import QtQuick
import "qrc:/dialogWindowItem"
import "qrc:/pages"

Rectangle {
    id: textInputItem
    property int textInputItemRadius
    property string textInputItemFocusBorderColor
    property string textInputItemDefaultBorderColor
    property string textInputItemBackgroundColor
    property string textInputItemText
    property string textInputItemTextColor
    property int textInputItemTextSize
    property string textInputItemPlaceholderText
    property string textInputItemPlaceholderColor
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
            leftPadding: textInputItem.textInputItemTextSize / 2
            rightPadding: textInputItem.textInputItemTextSize / 2
            clip: true
            text: textInputItemText
            color: textInputItem.textInputItemTextColor
            font.pixelSize: textInputItem.textInputItemTextSize
            verticalAlignment: Text.AlignVCenter
            Text {
                id: textInputPlaceholder
                anchors.fill: textInput
                leftPadding: textInputItem.textInputItemTextSize / 2
                rightPadding: textInputItem.textInputItemTextSize / 2
                text: textInputItem.textInputItemPlaceholderText
                color: textInputItem.textInputItemPlaceholderColor
                font.pixelSize: textInputItem.textInputItemTextSize
                verticalAlignment: Text.AlignVCenter
                visible: textInput.length === 0 && !textInput.activeFocus
            }
        }
    }
    property TextInput textInput: textInput
}