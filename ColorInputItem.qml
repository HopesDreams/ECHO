import QtQuick
import QtQuick.Dialogs

Rectangle {
    id: colorInputItem
    property int colorInputItemRadius
    property string colorInputItemFocusBorderColor
    property string colorInputItemDefaultBorderColor
    property string colorInputItemBackgroundColor
    property string colorInputItemText
    property string colorInputItemTextColor
    property int colorInputItemTextSize
    property string colorInputItemPlaceholderText
    property string colorInputItemPlaceholderColor
    radius: colorInputItemRadius
    color: colorInput.activeFocus ? colorInputItemFocusBorderColor : colorInputItemDefaultBorderColor
    Rectangle {
        id: colorInputBody
        anchors{
            fill: colorInputItem
            margins: 1
        }
        radius: colorInputItem.colorInputItemRadius
        color: colorInputItem.colorInputItemBackgroundColor
        TextInput {
            id: colorInput
            anchors.fill: colorInputBody
            leftPadding: colorInputItem.colorInputItemTextSize / 2
            rightPadding: colorInputItem.colorInputItemTextSize / 2
            clip: true
            text: colorInputItemText
            color: colorInputItem.colorInputItemTextColor
            font.pixelSize: colorInputItem.colorInputItemTextSize
            verticalAlignment: Text.AlignVCenter
            Text {
                id: colorInputPlaceholder
                anchors.fill: colorInput
                leftPadding: colorInputItem.colorInputItemTextSize / 2
                rightPadding: colorInputItem.colorInputItemTextSize / 2
                text: colorInputItem.colorInputItemPlaceholderText
                color: colorInputItem.colorInputItemPlaceholderColor
                font.pixelSize: colorInputItem.colorInputItemTextSize
                verticalAlignment: Text.AlignVCenter
                visible: colorInput.length === 0 && !colorInput.activeFocus
            }
        }
    }
    MouseArea {
        id: colorInputMouseArea
        anchors.fill: colorInputItem
        onClicked: {
            let colorDialog = Qt.createComponent("ColorDialogWindowItem.qml");
            if (colorDialog.status === Component.Ready) {
                let window = colorDialog.createObject(null);
                window.selectedColor = colorInput.text;
                window.returnColor.connect(function(returnColorString) {
                    colorInput.text = returnColorString;
                })
                window.visible = true;
            }
        }
    }
    property TextInput colorInput: colorInput
}