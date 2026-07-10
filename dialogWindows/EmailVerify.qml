import QtCore
import QtQuick
import com.xml
import ECHO

DialogWindowItem {
    id: emailVerify
    property var idMap: ({emailVerify, emailInput, emailVerifyGetArea, emailVerifyCode, emailVerifyGetButton, emailVerifyButton})
    property int alterItemAnimationTime: 100
    property int alterItemLabelSize: 24
    property int alterItemPauseTime: 150
    property int alterItemRadius: 8
    property string alterItemBackgroundColor: "#888"
    property string alterItemLabelColor: emailVerify.alterItemLabelColor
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
                let alterObject = Qt.createComponent("/AlterItem.qml").createObject(emailVerify, {
                    alterItemAnimationTime: emailVerify.alterItemAnimationTime,
                    alterItemLabelSize: emailVerify.alterItemLabelSize,
                    alterItemPauseTime: emailVerify.alterItemPauseTime,
                    alterItemRadius: emailVerify.alterItemRadius,
                    alterItemBackgroundColor: emailVerify.alterItemBackgroundColor,
                    alterItemLabelColor: emailVerify.alterItemLabelColor
                })
                if (emailInput.textInput.length === 0) {
                    emailInput.textInput.focus = true
                    alterObject.alterItemLabelText = qsTr("请输入电子邮箱")
                } else if (!new RegExp(/[0-9a-zA-Z]*@(([0-9a-zA-Z]+-*)+\.)+[a-zA-Z]+/).test(emailInput.textInput.text)) {
                    emailInput.textInput.focus = true
                    alterObject.alterItemLabelText = qsTr("电子邮箱格式异常")
                } else {
                    alterObject.alterItemLabelText = qsTr("已请求验证码")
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
            let alterObject = Qt.createComponent("/AlterItem.qml").createObject(emailVerify, {
                alterItemAnimationTime: emailVerify.alterItemAnimationTime,
                alterItemLabelSize: emailVerify.alterItemLabelSize,
                alterItemPauseTime: emailVerify.alterItemPauseTime,
                alterItemRadius: emailVerify.alterItemRadius,
                alterItemBackgroundColor: emailVerify.alterItemBackgroundColor,
                alterItemLabelColor: emailVerify.alterItemLabelColor
            })
            if (emailInput.textInput.length === 0) {
                emailInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请输入电子邮箱")
            } else if (!new RegExp(/[0-9a-zA-Z]*@(([0-9a-zA-Z]+-*)+\.)+[a-zA-Z]+/).test(emailInput.textInput.text)) {
                emailInput.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("电子邮箱格式异常")
            } else if (emailVerifyCode.textInput.length === 0) {
                emailVerifyCode.textInput.focus = true
                alterObject.alterItemLabelText = qsTr("请输入验证码")
            } else {
                alterObject.alterItemLabelText = qsTr("已发送验证码")
                emailVerify.verifyEmail()
            }
        }
        x: 24 * 2
        y: emailVerifyGetArea.y + emailVerifyGetArea.height + 24 * 1
        width: parent.width - x * 2
        height: 24 / 2 * 5
    }

    Component.onCompleted: {
        let items = ["emailVerify", "emailInput", "emailVerifyGetArea", "emailVerifyCode", "emailVerifyGetButton", "emailVerifyButton"]
        let alterItems = ["alterItemAnimationTime", "alterItemLabelSize", "alterItemPauseTime", "alterItemRadius", "alterItemBackgroundColor", "alterItemLabelColor", "alterItemLabelText"]
        for (let item in items) {
            let xml = emailVerifyXML.getXmlByTagName(userSetting.value("themePackagePath", userSetting.themePackagePath), items[item])
            for (let style in xml) {
                idMap[items[item]][xml[style][0]] = xml[style][1]
            }
        }
        for (let alterItem in alterItems)
        if (emailVerifyXML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), alterItems[alterItem]) !== "")
            emailVerify[alterItems[alterItem]] = emailVerifyXML.getXmlByAttribute(userSetting.value("themePackagePath", userSetting.themePackagePath), alterItems[alterItem])

        let alterObject = Qt.createComponent("/AlterItem.qml").createObject(emailVerify, {
            alterItemAnimationTime: emailVerify.alterItemAnimationTime,
            alterItemLabelSize: emailVerify.alterItemLabelSize,
            alterItemPauseTime: emailVerify.alterItemPauseTime,
            alterItemRadius: emailVerify.alterItemRadius,
            alterItemBackgroundColor: emailVerify.alterItemBackgroundColor,
            alterItemLabelColor: emailVerify.alterItemLabelColor,
            alterItemLabelText: qsTr("该服务器要求完成邮箱验证")
        })
    }

    property TextInputItem emailTextInput: emailInput
    property TextInputItem verifyCodeInput: emailVerifyCode
    property ButtonItem verifyCodeButton: emailVerifyGetButton

    XML {
        id: emailVerifyXML
    }

    Settings {
        id: userSetting
        category: "userSetting"
        location: "file:///" + appDirPath.replace(/\\/g, "/") + "/config/userSetting.conf"
        property int language: 0
        property string themePackagePath: appDirPath.replace(/\\/g, "/") + "/themePackage/Default.xml"
    }
}
