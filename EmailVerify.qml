import QtCore
import QtQuick
import "qrc:/components"
import "qrc:/windows"

DialogWindowItem {
    id: emailVerify
    signal sendEmail()
    signal verifyEmail()
    signal closeVerify()
    function onClose() {
        closeVerify()
    }
    height: emailVerifyButton.y + emailVerifyButton.height + 24 * 3
    TextInputItem {
        id: emailInput
        textInputItemLabelSize: 24
        textInputItemRadius: 8
        textInputItemBackgroundColor: "#888"
        textInputItemDefaultBorderColor: "#444"
        textInputItemFocusBorderColor: "#888"
        textInputItemLabelColor: "#222"
        textInputItemPlaceholderColor: "#222"
        textInputItemPlaceholderText: qsTr("于此键入电子邮箱")
        textInput.validator: RegularExpressionValidator {
            regularExpression: /[0-9a-zA-Z]*@(([0-9a-zA-Z]+-*)+\.)+[a-zA-Z]+/
        }
        x: 24 * 2
        y: 24 * 3
        width: parent.width - x * 2
        height: 24 * 2
    }

    Rectangle {
        id: emailVerifyGetArea
        x: 24 * 2
        y: emailInput.y + emailInput.height + 24 / 2
        width: parent.width - x * 2
        height: 24 / 2 * 3
        color: "transparent"
        TextInputItem {
            id: emailVerifyCode
            textInputItemLabelSize: 24
            textInputItemRadius: 8
            textInputItemBackgroundColor: "#888"
            textInputItemDefaultBorderColor: "#444"
            textInputItemFocusBorderColor: "#888"
            textInputItemLabelColor: "#222"
            textInputItemPlaceholderColor: "#222"
            textInputItemPlaceholderText: qsTr("验证码")
            anchors {
                top: parent.top
                left: parent.left
                bottom: parent.bottom
            }
            width: parent.width / 2
        }
        ButtonItem {
            id: emailVerifyGetButton
            buttonItemAnimationTime: 100
            buttonItemLabelSize: Math.floor(24 / 4 * 3)
            buttonItemRadius: 8
            buttonItemBackgroundColor: "#888"
            buttonItemBackgroundHoverColor: "#222"
            buttonItemLabelColor: "#222"
            buttonItemLabelHoverColor: "#888"
            buttonItemLabelText: qsTr("获取验证码")
            function buttonItemClick() {
                let alterObject = Qt.createComponent("/components/AlterItem.qml").createObject(emailVerify, {
                    alterItemAnimationTime: 100,
                    alterItemLabelSize: 24,
                    alterItemPauseTime: 100,
                    alterItemRadius: 8,
                    alterItemBackgroundColor: "#888",
                    alterItemLabelColor: "#222"
                })
                if (emailInput.textInput.length === 0) {
                    emailInput.textInput.focus = true
                    alterObject.alterItemLabelText = "请输入电子邮箱"
                } else if (!new RegExp(/[0-9a-zA-Z]*@(([0-9a-zA-Z]+-*)+\.)+[a-zA-Z]+/).test(emailInput.textInput.text)) {
                    emailInput.textInput.focus = true
                    alterObject.alterItemLabelText = "电子邮箱格式异常"
                } else {
                    alterObject.alterItemLabelText = "已请求验证码"
                    emailVerify.sendEmail()
                }
            }
            x: 24 * 2
            anchors {
                top: parent.top
                right: parent.right
                bottom: parent.bottom
            }
            width: 24 * 6
        }
    }

    ButtonItem {
        id: emailVerifyButton
        buttonItemAnimationTime: 100
        buttonItemLabelSize: Math.floor(24 / 4 * 5)
        buttonItemRadius: 8
        buttonItemBackgroundColor: "#888"
        buttonItemBackgroundHoverColor: "#222"
        buttonItemLabelColor: "#222"
        buttonItemLabelHoverColor: "#888"
        buttonItemLabelText: qsTr("注册")
        function buttonItemClick() {
            let alterObject = Qt.createComponent("/components/AlterItem.qml").createObject(emailVerify, {
                alterItemAnimationTime: 100,
                alterItemLabelSize: 24,
                alterItemPauseTime: 100,
                alterItemRadius: 8,
                alterItemBackgroundColor: "#888",
                alterItemLabelColor: "#222"
            })
            if (emailInput.textInput.length === 0) {
                emailInput.textInput.focus = true
                alterObject.alterItemLabelText = "请输入电子邮箱"
            } else if (!new RegExp(/[0-9a-zA-Z]*@(([0-9a-zA-Z]+-*)+\.)+[a-zA-Z]+/).test(emailInput.textInput.text)) {
                emailInput.textInput.focus = true
                alterObject.alterItemLabelText = "电子邮箱格式异常"
            } else if (emailVerifyCode.textInput.length === 0) {
                emailVerifyCode.textInput.focus = true
                alterObject.alterItemLabelText = "请输入验证码"
            } else {
                alterObject.alterItemLabelText = "已发送验证码"
                emailVerify.verifyEmail()
            }
        }
        x: 24 * 2
        y: emailVerifyGetArea.y + emailVerifyGetArea.height + 24 * 1
        width: parent.width - x * 2
        height: 24 / 2 * 5
    }

    Component.onCompleted: {
        let alterObject = Qt.createComponent("/components/AlterItem.qml").createObject(emailVerify, {
            alterItemAnimationTime: 100,
            alterItemLabelSize: 24,
            alterItemPauseTime: 100,
            alterItemRadius: 8,
            alterItemBackgroundColor: "#888",
            alterItemLabelColor: "#222",
            alterItemLabelText: qsTr("该服务器要求完成邮箱验证")
        })
    }
    property TextInputItem emailTextInput: emailInput
    property TextInputItem verifyCodeInput: emailVerifyCode
    property ButtonItem verifyCodeButton: emailVerifyGetButton
}
