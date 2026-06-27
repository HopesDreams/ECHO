import QtCore
import QtQuick
import Qt5Compat.GraphicalEffects
import "qrc:/components"
import "qrc:/pages"

Window {
    id: emailVerify
    signal sendEmail()
    signal verifyEmail()
    signal closeVerify()
    width: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 20
    height: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 16
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

    DropShadow {
        anchors.fill: emailVerifyWindowBack
        radius: 12
        samples: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
        color: themeConfig.value("shaodwColor", themeConfig.shadowColor)
        source: emailVerifyWindowBack
    }

    Rectangle {
        id: emailVerifyWindowBack
        anchors {
            fill: parent
            margins: themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2
        }
        radius: themeConfig.value("windowRadius", themeConfig.windowRadius)
        color: themeConfig.value("backColor", themeConfig.backColor)
        MouseArea {
            anchors.fill: parent
            onPressed: (mouse) => {
                if (mouse.button === Qt.LeftButton) emailVerify.startSystemMove()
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
                onClicked: {
                    emailVerify.closeVerify();
                    emailVerify.destroy();
                }
            }
        }
    }

    TextInputItem {
        id: emailInput
        textInputItemRadius: themeConfig.value("componentRadius", themeConfig.componentRadius)
        textInputItemFocusBorderColor: themeConfig.value("brightColor", themeConfig.brightColor)
        textInputItemDefaultBorderColor: themeConfig.value("backColor", themeConfig.backColor)
        textInputItemBackgroundColor: themeConfig.value("foreColor", themeConfig.foreColor)
        textInputItemTextColor: themeConfig.value("lightColor", themeConfig.lightColor)
        textInputItemTextSize: themeConfig.value("regularFontSize", themeConfig.regularFontSize)
        textInputItemPlaceholderText: qsTr("于此键入电子邮箱")
        textInputItemPlaceholderColor: themeConfig.value("textColor", themeConfig.textColor)
        textInput.validator: RegularExpressionValidator {
            regularExpression: /[0-9a-zA-Z]*@(([0-9a-zA-Z]+-*)+\.)+[a-zA-Z]+/
        }
        x: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
        y: exit.y + exit.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
        width: parent.width - x * 2
        height: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
    }

    Rectangle {
        id: emailVerifyGetArea
        x: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
        y: emailInput.y + emailInput.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2
        width: parent.width - x * 2
        height: themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2 * 3
        color: themeConfig.value("backColor", themeConfig.backColor)
        TextInputItem {
            id: emailVerifyCode
            textInputItemRadius: themeConfig.value("componentRadius", themeConfig.componentRadius)
            textInputItemFocusBorderColor: themeConfig.value("brightColor", themeConfig.brightColor)
            textInputItemDefaultBorderColor: themeConfig.value("backColor", themeConfig.backColor)
            textInputItemBackgroundColor: themeConfig.value("foreColor", themeConfig.foreColor)
            textInputItemTextColor: themeConfig.value("lightColor", themeConfig.lightColor)
            textInputItemTextSize: Math.floor(themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 4 * 3)
            textInputItemPlaceholderText: qsTr("验证码")
            textInputItemPlaceholderColor: themeConfig.value("textColor", themeConfig.textColor)
            anchors {
                top: parent.top
                left: parent.left
                bottom: parent.bottom
            }
            width: parent.width / 2
        }
        ButtonItem {
            id: emailVerifyGetButton
            buttonItemRadius: themeConfig.value("componentRadius", themeConfig.componentRadius)
            buttonItemBackgroundColor: themeConfig.value("brightColor", themeConfig.brightColor)
            buttonItemAnimationTime: themeConfig.value("animationTime", themeConfig.animationTime)
            buttonItemLabelText: qsTr("获取验证码")
            buttonItemLabelColor: themeConfig.value("lightColor", themeConfig.lightColor)
            buttonItemLabelSize: Math.floor(themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 4 * 3)
            function buttonItemClick() {
                let alterObject = Qt.createComponent("/components/Alter.qml").createObject(emailVerify, {
                    alterLabelSize: themeConfig.value("regularFontSize", themeConfig.regularFontSize),
                    alterRadius: themeConfig.value("componentRadius", themeConfig.componentRadius),
                    alterBackgroundColor: themeConfig.value("foreColor", themeConfig.foreColor),
                    alterAnimationTime: themeConfig.value("animationTime", themeConfig.animationTime),
                    alterPauseTime: themeConfig.value("alterPauseTime", themeConfig.alterPauseTime),
                    alterLabelColor: themeConfig.value("lightColor", themeConfig.lightColor)
                });
                if (emailInput.textInput.length === 0) {
                    emailInput.textInput.focus = true;
                    alterObject.alterLabelText = "请输入电子邮箱";
                } else if (!new RegExp(/[0-9a-zA-Z]*@(([0-9a-zA-Z]+-*)+\.)+[a-zA-Z]+/).test(emailInput.textInput.text)) {
                    emailInput.textInput.focus = true;
                    alterObject.alterLabelText = "电子邮箱格式异常";
                } else {
                    alterObject.alterLabelText = "已请求验证码";
                    emailVerify.sendEmail();
                }
            }
            x: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
            anchors {
                top: parent.top
                right: parent.right
                bottom: parent.bottom
            }
            width: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 6
        }
    }

    ButtonItem {
        id: emailVerifyButton
        buttonItemRadius: themeConfig.value("componentRadius", themeConfig.componentRadius)
        buttonItemBackgroundColor: themeConfig.value("brightColor", themeConfig.brightColor)
        buttonItemAnimationTime: themeConfig.value("animationTime", themeConfig.animationTime)
        buttonItemLabelText: qsTr("注册")
        buttonItemLabelColor: themeConfig.value("lightColor", themeConfig.lightColor)
        buttonItemLabelSize: Math.floor(themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 4 * 5)
        function buttonItemClick() {
            let alterObject = Qt.createComponent("/components/Alter.qml").createObject(emailVerify, {
                alterLabelSize: themeConfig.value("regularFontSize", themeConfig.regularFontSize),
                alterRadius: themeConfig.value("componentRadius", themeConfig.componentRadius),
                alterBackgroundColor: themeConfig.value("foreColor", themeConfig.foreColor),
                alterAnimationTime: themeConfig.value("animationTime", themeConfig.animationTime),
                alterPauseTime: themeConfig.value("alterPauseTime", themeConfig.alterPauseTime),
                alterLabelColor: themeConfig.value("lightColor", themeConfig.lightColor)
            });
            if (emailInput.textInput.length === 0) {
                emailInput.textInput.focus = true;
                alterObject.alterLabelText = "请输入电子邮箱";
            } else if (!new RegExp(/[0-9a-zA-Z]*@(([0-9a-zA-Z]+-*)+\.)+[a-zA-Z]+/).test(emailInput.textInput.text)) {
                emailInput.textInput.focus = true;
                alterObject.alterLabelText = "电子邮箱格式异常";
            } else if (emailVerifyCode.textInput.length === 0) {
                emailVerifyCode.textInput.focus = true;
                alterObject.alterLabelText = "请输入验证码";
            } else {
                alterObject.alterLabelText = "已发送验证码";
                emailVerify.verifyEmail();
            }
        }
        x: themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2
        y: emailVerifyGetArea.y + emailVerifyGetArea.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 1
        width: parent.width - x * 2
        height: themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2 * 5
    }

    Settings {
        id: themeConfig
        category: "themeConfig"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/themeConfig.conf"
        property int windowRadius: 24
        property int componentRadius: 8
        property int regularFontSize: 16
        property int animationTime: 100
        property int alterPauseTime: 100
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

        let alterObject = Qt.createComponent("/components/Alter.qml").createObject(emailVerify, {
           alterLabelText: qsTr("该服务器要求完成邮箱验证"),
           alterLabelSize: regularFontSizeSetting.sliderBody.value,
           alterRadius: componentRadiusSetting.sliderBody.value,
           alterBackgroundColor: foreColorSettingInput.colorInput.text,
           alterAnimationTime: animationTimeSetting.sliderBody.value,
           alterPauseTime: alterPauseTimeSetting.sliderBody.value,
           alterLabelColor: lightColorSettingInput.colorInput.text
        });
    }
    property TextInputItem emailTextInput: emailInput
    property TextInputItem verifyCodeInput: emailVerifyCode
    property ButtonItem verifyCodeButton: emailVerifyGetButton
}
