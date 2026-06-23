import QtCore
import QtQuick
import Qt5Compat.GraphicalEffects
import "qrc:/components"
import "qrc:/pages"

Window {
    id: colorDialogWindowItem
    property string selectedColor
    signal returnColor(string returnColorString)
    width: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 24
    height: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 32
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

    DropShadow {
        anchors.fill: colorDialogWindowBack
        radius: 12
        samples: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
        color: themeConfig.value("shaodwColor", themeConfig.shadowColor)
        source: colorDialogWindowBack
    }

    Rectangle {
        id: colorDialogWindowBack
        anchors {
            fill: parent
            margins: themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2
        }
        radius: themeConfig.value("windowRadius", themeConfig.windowRadius)
        color: themeConfig.value("backColor", themeConfig.backColor)
        MouseArea {
            anchors.fill: parent
            onPressed: (mouse) => {
                if (mouse.button === Qt.LeftButton) colorDialogWindowItem.startSystemMove()
            }
        }
        Rectangle {
            id: exit
            anchors {
                top: parent.top
                right: parent.right
            }
            width: exitLabel.font.pixelSize * 3
            height: exitLabel.font.pixelSize * 2
            radius: themeConfig.value("componentRadius", themeConfig.componentRadius)
            topRightRadius: themeConfig.value("windowRadius", themeConfig.windowRadius)
            color: themeConfig.value("backColor", themeConfig.backColor)
            ColorAnimation {
                id: exitParallelAnimation
                target: exit
                property: "color"
                to: themeConfig.value("brightColor", themeConfig.brightColor)
                duration: themeConfig.value("animationTime", themeConfig.animationTime)
            }
            ColorAnimation {
                id: exitParallelAnimationReverse
                target: exit
                property: "color"
                to: themeConfig.value("backColor", themeConfig.backColor)
                duration: themeConfig.value("animationTime", themeConfig.animationTime)
            }
            Text {
                id: exitLabel
                anchors {
                    top: parent.top
                    right: parent.right
                    bottom: parent.bottom
                }
                width: {
                    return parent.width;
                }
                text: qsTr("")
                color: themeConfig.value("textColor", themeConfig.textColor)
                font.bold: true
                font.pixelSize: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 3 / 2
                ColorAnimation {
                    id: exitLabelParallelAnimation
                    target: exitLabel
                    property: "color"
                    to: themeConfig.value("lightColor", themeConfig.lightColor)
                    duration: themeConfig.value("animationTime", themeConfig.animationTime)
                }
                ColorAnimation {
                    id: exitLabelParallelAnimationReverse
                    target: exitLabel
                    property: "color"
                    to: themeConfig.value("textColor", themeConfig.textColor)
                    duration: themeConfig.value("animationTime", themeConfig.animationTime)
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: exitMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    exitParallelAnimationReverse.stop();
                    exitLabelParallelAnimationReverse.stop();
                    exitParallelAnimation.start();
                    exitLabelParallelAnimation.start();
                }
                onExited: {
                    exitParallelAnimation.stop();
                    exitLabelParallelAnimation.stop();
                    exitParallelAnimationReverse.start();
                    exitLabelParallelAnimationReverse.start();
                }
                onClicked: colorDialogWindowItem.destroy()
            }
        }
    }

    Canvas {
        id: colorArea
        anchors {
            left: colorDialogWindowBack.left
            right: colorDialogWindowBack.right
            margins: exit.height
        }
        y: exit.height * 3 / 2
        height: width
        onPaint: {
            let ctx = getContext("2d");
            let gradX = ctx.createLinearGradient(0, 0, width, 0);
            gradX.addColorStop(0, Qt.rgba(redColorSetting.sliderBody.value / 510, 0, 0, 1));
            gradX.addColorStop(1, Qt.rgba(redColorSetting.sliderBody.value / 510, 1, 0, 1));
            ctx.fillStyle = gradX;
            ctx.fillRect(0, 0, width, height);
            let gradY = ctx.createLinearGradient(0, 0, 0, height);
            gradY.addColorStop(0, Qt.rgba(redColorSetting.sliderBody.value / 510, 0, 1, 1));
            gradY.addColorStop(1, Qt.rgba(redColorSetting.sliderBody.value / 510, 0, 0, 1));
            ctx.globalCompositeOperation = "lighter";
            ctx.fillStyle = gradY;
            ctx.fillRect(0, 0, width, height);
        }
        Rectangle {
            id: colorPointBorder
            visible: RegExp(/^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$/).test(colorInput.textInput.text)
            x: RegExp(/^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$/).test(colorInput.textInput.text) ? colorInput.textInput.text.length === 4 ? parseInt("0x" + colorInput.textInput.text.substring(2, 3) + colorInput.textInput.text.substring(2, 3), 16) * (colorArea.width - colorPointBorder.width) / 255 : parseInt("0x" + colorInput.textInput.text.substring(3, 5), 16) * (colorArea.width - colorPointBorder.width) / 255 : 0
            y: RegExp(/^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$/).test(colorInput.textInput.text) ? colorInput.textInput.text.length === 4 ? 255 - parseInt("0x" + colorInput.textInput.text.substring(3, 4) + colorInput.textInput.text.substring(3, 4), 16) * (colorArea.height - colorPointBorder.height) / 255 : 255 - parseInt("0x" + colorInput.textInput.text.substring(5, 7), 16) * (colorArea.height - colorPointBorder.height) / 255 : 0
            width: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
            height: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
            radius: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
            color: themeConfig.value("backColor", themeConfig.backColor)
            Rectangle {
                id: colorPointDot
                anchors {
                    fill: parent
                    margins: themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 4
                }
                radius: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
                color: themeConfig.value("lightColor", themeConfig.lightColor)
            }
        }
        MouseArea {
            id: colorMouseArea
            anchors.fill: parent
            onPositionChanged: {
                if (pressed) {
                    colorPointBorder.x = mouseX - colorPointBorder.width / 2 < 0 ? 0 : mouseX - colorPointBorder.width / 2 > colorArea.width - colorPointBorder.width ? colorArea.width - colorPointBorder.width : mouseX - colorPointBorder.width / 2;
                    colorPointBorder.y = mouseY - colorPointBorder.height / 2 < 0 ? 0 : mouseY - colorPointBorder.height / 2 > colorArea.height - colorPointBorder.height ? colorArea.height - colorPointBorder.height : mouseY - colorPointBorder.height / 2;
                }
                if (!colorPointBorder.visible) colorPointBorder.visible = true;
                colorInput.textInput.text = "#" + redColorSetting.sliderBody.value.toString(16).padStart(2, '0') + Math.floor(colorPointBorder.x / (colorArea.width - colorPointBorder.width) * 255).toString(16).padStart(2, '0') + Math.floor(255 - (colorPointBorder.y / (colorArea.height - colorPointBorder.height) * 255)).toString(16).padStart(2, '0');
                colorDialogWindowItem.returnColor(colorInput.textInput.text);
            }
        }
    }

    SliderItem {
        id: redColorSetting
        sliderItemRadius: themeConfig.value("componentRadius", themeConfig.componentRadius)
        sliderItemBackgroundColor: themeConfig.value("backColor", themeConfig.backColor)
        sliderItemFrom: 0
        sliderItemTo: 255
        sliderItemValue: RegExp(/^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$/).test(colorInput.textInput.text) ? colorInput.textInput.text.length === 4 ? parseInt("0x" + colorInput.textInput.text.substring(1, 2) + colorInput.textInput.text.substring(1, 2), 16) : parseInt("0x" + colorInput.textInput.text.substring(1, 3), 16) : 0
        sliderItemStepSize: 1
        sliderItemColor: themeConfig.value("foreColor", themeConfig.foreColor)
        sliderItemHandleColor: themeConfig.value("textColor", themeConfig.textColor)
        sliderItemLabelText: qsTr("红色值")
        sliderItemLabelColor: themeConfig.value("textColor", themeConfig.textColor)
        sliderItemLabelSize: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
        x: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
        y: colorArea.y + colorArea.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 1
        width: parent.width - x * 2
        height: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
        sliderBody.onMoved: {
            let ctx = colorArea.getContext("2d");
            ctx.clearRect(0, 0, colorArea.width,colorArea.height);
            colorArea.requestPaint();
            colorInput.textInput.text = "#" + redColorSetting.sliderBody.value.toString(16).padStart(2, '0') + Math.floor(colorPointBorder.x / (colorArea.width - colorPointBorder.width) * 255).toString(16).padStart(2, '0') + Math.floor(255 - (colorPointBorder.y / (colorArea.height - colorPointBorder.height) * 255)).toString(16).padStart(2, '0');
            colorDialogWindowItem.returnColor(colorInput.textInput.text);
        }
    }

    Rectangle {
        id: colorPrintRect
        x: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 3
        y: redColorSetting.y + redColorSetting.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 1
        width: parent.width / 2 - x * 3 / 2
        height: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
        color: colorInput.textInput.text
    }

    TextInputItem {
        id: colorInput
        textInputItemRadius: themeConfig.value("componentRadius", themeConfig.componentRadius)
        textInputItemFocusBorderColor: themeConfig.value("brightColor", themeConfig.brightColor)
        textInputItemDefaultBorderColor: themeConfig.value("backColor", themeConfig.backColor)
        textInputItemBackgroundColor: themeConfig.value("foreColor", themeConfig.foreColor)
        textInputItemTextColor: themeConfig.value("lightColor", themeConfig.lightColor)
        textInputItemTextSize: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
        textInputItemPlaceholderText: qsTr("#xxxxxx")
        textInputItemPlaceholderColor: themeConfig.value("textColor", themeConfig.textColor)
        x: parent.width / 2 + colorPrintRect.x / 2
        y: redColorSetting.y + redColorSetting.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 1
        width: colorPrintRect.width
        height: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
        textInput.text: colorDialogWindowItem.selectedColor
        textInput.validator: RegularExpressionValidator {
            regularExpression: /^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$/
        }
        textInput.onAccepted: colorDialogWindowItem.destroy()
        textInput.onTextEdited: {
            colorPointBorder.visible = RegExp(/^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$/).test(colorInput.textInput.text);
            if (RegExp(/^#([A-Fa-f0-9]{6}|[A-Fa-f0-9]{3})$/).test(colorInput.textInput.text)) {
                if (colorInput.textInput.text.length === 4) {
                    redColorSetting.sliderBody.value = parseInt("0x" + colorInput.textInput.text.substring(1, 2) + colorInput.textInput.text.substring(1, 2), 16);
                    colorPointBorder.x = parseInt("0x" + colorInput.textInput.text.substring(2, 3) + colorInput.textInput.text.substring(2, 3), 16) * (colorArea.width - colorPointBorder.width) / 255;
                    colorPointBorder.y = 255 - parseInt("0x" + colorInput.textInput.text.substring(3, 4) + colorInput.textInput.text.substring(3, 4), 16) * (colorArea.height - colorPointBorder.height) / 255;
                } else {
                    redColorSetting.sliderBody.value = parseInt("0x" + colorInput.textInput.text.substring(1, 3), 16);
                    colorPointBorder.x = parseInt("0x" + colorInput.textInput.text.substring(3, 5), 16) * (colorArea.width - colorPointBorder.width) / 255;
                    colorPointBorder.y = 255 - parseInt("0x" + colorInput.textInput.text.substring(5, 7), 16) * (colorArea.height - colorPointBorder.height) / 255;
                }
                let ctx = colorArea.getContext("2d");
                ctx.clearRect(0, 0, colorArea.width,colorArea.height);
                colorArea.requestPaint();
                colorDialogWindowItem.returnColor(colorInput.textInput.text);
            }
        }
    }

    Settings {
        id: themeConfig
        category: "themeConfig"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/themeConfig.conf"
        property int windowRadius: 24
        property int componentRadius: 8
        property int regularFontSize: 16
        property int animationTime: 100
        property int alterPauseTime: 1000
        property string backColor: "#222831"
        property string foreColor: "#393e46"
        property string brightColor: "#00adb5"
        property string lightColor: "#cbedde"
        property string textColor: "#687286"
        property string shadowColor: "#161821"
        property string nerdFont: "0xProto Nerd Font"
    }

    Component.onCompleted: {
        let keys = ["windowRadius", "componentRadius", "regularFontSize", "animationTime", "alterPauseTime", "backColor", "foreColor", "brightColor", "lightColor", "textColor", "shadowColor", "nerdFont"];
        let res = false;
        for (let key of keys)
            if (themeConfig.value(key, "NULL") === "NULL") {
                themeConfig.setValue(key, themeConfig[key]);
                res = true;
            }
        if (res) themeConfig.sync();
    }
}
