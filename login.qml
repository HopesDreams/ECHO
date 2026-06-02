import QtCore
import QtQuick
import QtQuick.Controls
import Qt5Compat.GraphicalEffects

Window {
    id: root
    width: {
        return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 24;
    }
    height: {
        return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 32;
    }
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"

    DropShadow {
        anchors.fill: rootBack
        radius: {
            return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 4 * 3;
        }
        samples: {
            return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
        }
        color: {
            return themeConfig.value("shadowColor", themeConfig.shadowColor);
        }
        source: rootBack
    }

    Rectangle {
        id: rootBack
        anchors {
            fill: parent
            margins: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
            }
        }
        radius: {
            return themeConfig.value("windowRadius", themeConfig.windowRadius);
        }
        color: {
            return themeConfig.value("darkColor", themeConfig.darkColor);
        }
    }

    Rectangle {
        id: topMenu
        anchors {
            top: rootBack.top
            left: rootBack.left
            right: rootBack.right
        }
        height: {
            return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2 * 5;
        }
        topLeftRadius: {
            return themeConfig.value("windowRadius", themeConfig.windowRadius);
        }
        topRightRadius: {
            return themeConfig.value("windowRadius", themeConfig.windowRadius);
        }
        color: {
            return themeConfig.value("darkColor", themeConfig.darkColor);
        }
        MouseArea {
            anchors.fill: parent
            onPressed: (mouse) => {
                if (mouse.button === Qt.LeftButton) root.startSystemMove()
            }
        }
        Rectangle {
            id: exit
            anchors {
                top: parent.top
                right: parent.right
                bottom: parent.bottom
            }
            width: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 3;
            }
            radius: {
                return themeConfig.value("elementRedius", themeConfig.elementRedius);
            }
            topRightRadius: {
                return themeConfig.value("windowRadius", themeConfig.windowRadius);
            }
            color: {
                return themeConfig.value("darkColor", themeConfig.darkColor);
            }
            Text {
                id: exitLabel
                anchors.fill: parent
                text: qsTr("X")
                color: {
                    return themeConfig.value("textColor", themeConfig.textColor);
                }
                font.bold: true
                font.pixelSize: {
                    return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2 * 3;
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: exitMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    exit.color = themeConfig.value("brightColor", themeConfig.brightColor);
                    exitLabel.color = themeConfig.value("lightColor", themeConfig.lightColor)
                }
                onExited: {
                    exit.color = themeConfig.value("darkColor", themeConfig.darkColor);
                    exitLabel.color = themeConfig.value("textColor", themeConfig.textColor);
                }
                onClicked: {
                    Qt.quit();
                }
            }
        }
    }

    Rectangle {
        id: loginArea
        x: rootBack.anchors.margins
        y: rootBack.height / 3
        width: parent.width - rootBack.anchors.margins * 2
        height: parent.height - y - rootBack.anchors.margins
        bottomLeftRadius: {
            return themeConfig.value("windowRadius", themeConfig.windowRadius);
        }
        bottomRightRadius: {
            return themeConfig.value("windowRadius", themeConfig.windowRadius);
        }
        color: {
            return themeConfig.value("darkColor", themeConfig.darkColor);
        }
        Rectangle {
            id: srcBorder
            x: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            y: 0
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            radius: {
                return themeConfig.value("elementRedius", themeConfig.elementRedius);
            }
            color: {
                return srcInput.activeFocus ? themeConfig.value("brightColor", themeConfig.brightColor) : themeConfig.value("darkColor", themeConfig.darkColor);
            }
            Rectangle {
                id: srcArea
                anchors{
                    fill: parent
                    margins: 1
                }
                radius: {
                    return themeConfig.value("elementRedius", themeConfig.elementRedius);
                }
                color: {
                    return themeConfig.value("mediumColor", themeConfig.mediumColor);
                }
                TextInput {
                    id: srcInput
                    anchors.fill: parent
                    leftPadding: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                    }
                    rightPadding: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                    }
                    clip: true
                    color: {
                        return themeConfig.value("lightColor", themeConfig.lightColor);
                    }
                    font.pixelSize: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
                    }
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: srcInputPlaceholder
                        anchors.fill: parent
                        leftPadding: {
                            return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                        }
                        rightPadding: {
                            return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                        }
                        text: qsTr("于此键入服务地址")
                        color: {
                            return themeConfig.value("textColor", themeConfig.textColor);
                        }
                        font.pixelSize: {
                            return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
                        }
                        verticalAlignment: Text.AlignVCenter
                        visible: srcInput.length === 0 && !srcInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: srcTestArea
            x: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            y: {
                return srcBorder.y + srcBorder.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2 * 3;
            }
            color: {
                return themeConfig.value("darkColor", themeConfig.darkColor);
            }
            Rectangle {
                id: srcTestButton
                anchors {
                    top: parent.top
                    left: parent.left
                    bottom: parent.bottom
                }
                width: {
                    return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 5;
                }
                radius: {
                    return themeConfig.value("elementRedius", themeConfig.elementRedius);
                }
                color: {
                    return themeConfig.value("brightColor", themeConfig.brightColor);
                }
                opacity: .7
                Text {
                    id: srcTestButtonLabel
                    anchors.fill: parent
                    text: qsTr("测试连接")
                    color: {
                        return themeConfig.value("lightColor", themeConfig.lightColor);
                    }
                    font.pixelSize: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 4 * 3;
                    }
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                MouseArea {
                    id: srcTestButtonMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                        srcTestButton.opacity = 1
                    }
                    onExited: {
                        srcTestButton.opacity = .7
                    }
                    onClicked: {
                        if (srcInput.length === 0) srcInput.focus = true;
                        else {
                        }
                    }
                }
            }
            Text {
                id: srcTestValue
                anchors {
                    top: parent.top
                    right: parent.right
                    bottom: parent.bottom
                }
                text: qsTr("尚未测试")
                color: {
                    return themeConfig.value("lightColor", themeConfig.lightColor);
                }
                font.pixelSize: {
                    return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 4 * 3;
                }
                verticalAlignment: Text.AlignVCenter
            }
        }
        Rectangle {
            id: loginUserBorder
            x: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            y: {
                return srcTestArea.y + srcTestArea.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            radius: {
                return themeConfig.value("elementRedius", themeConfig.elementRedius);
            }
            color: {
                return loginUserInput.activeFocus ? themeConfig.value("brightColor", themeConfig.brightColor) : themeConfig.value("darkColor", themeConfig.darkColor);
            }
            Rectangle {
                id: loginUser
                anchors{
                    fill: parent
                    margins: 1
                }
                radius: {
                    return themeConfig.value("elementRedius", themeConfig.elementRedius);
                }
                color: {
                    return themeConfig.value("mediumColor", themeConfig.mediumColor);
                }
                TextInput {
                    id: loginUserInput
                    anchors.fill: parent
                    leftPadding: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                    }
                    rightPadding: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                    }
                    clip: true
                    color: {
                        return themeConfig.value("lightColor", themeConfig.lightColor);
                    }
                    font.pixelSize: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
                    }
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginUserInputPlaceholder
                        anchors.fill: parent
                        leftPadding: {
                            return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                        }
                        rightPadding: {
                            return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                        }
                        text: qsTr("于此键入账户")
                        color: {
                            return themeConfig.value("textColor", themeConfig.textColor);
                        }
                        font.pixelSize: {
                            return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
                        }
                        verticalAlignment: Text.AlignVCenter
                        visible: loginUserInput.length === 0 && !loginUserInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: loginPasswordBorder
            x: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            y: {
                return loginUserBorder.y + loginUserBorder.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            radius: {
                return themeConfig.value("elementRedius", themeConfig.elementRedius);
            }
            color: {
                return loginPasswordInput.activeFocus ? themeConfig.value("brightColor", themeConfig.brightColor) : themeConfig.value("darkColor", themeConfig.darkColor);
            }
            Rectangle {
                id: loginPassword
                anchors{
                    fill: parent
                    margins: 1
                }
                radius: {
                    return themeConfig.value("elementRedius", themeConfig.elementRedius);
                }
                color: {
                    return themeConfig.value("mediumColor", themeConfig.mediumColor);
                }
                TextInput {
                    id: loginPasswordInput
                    anchors.fill: parent
                    leftPadding: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                    }
                    rightPadding: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                    }
                    clip: true
                    echoMode: TextInput.Password
                    color: {
                        return themeConfig.value("lightColor", themeConfig.lightColor);
                    }
                    font.pixelSize: {
                        return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
                    }
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginPasswordInputPlaceholder
                        anchors.fill: parent
                        leftPadding: {
                            return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                        }
                        rightPadding: {
                            return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2;
                        }
                        text: qsTr("于此键入密码")
                        color: {
                            return themeConfig.value("textColor", themeConfig.textColor);
                        }
                        font.pixelSize: {
                            return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
                        }
                        verticalAlignment: Text.AlignVCenter
                        visible: loginPasswordInput.length === 0 && !loginPasswordInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: loginButton
            x: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            y: {
                return loginPasswordBorder.y + loginPasswordBorder.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize);
            }
            width: parent.width - x * 2
            height: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 2 * 5;
            }
            radius: {
                return themeConfig.value("elementRedius", themeConfig.elementRedius);
            }
            color: {
                return themeConfig.value("brightColor", themeConfig.brightColor);
            }
            opacity: .7
            Text {
                id: loginButtonLabel
                anchors.fill: parent
                text: qsTr("登录")
                color: {
                    return themeConfig.value("lightColor", themeConfig.lightColor);
                }
                font.pixelSize: {
                    return themeConfig.value("regularFontSize", themeConfig.regularFontSize) / 4 * 5;
                }
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: loginButtonMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    loginButton.opacity = 1
                }
                onExited: {
                    loginButton.opacity = .7
                }
                onClicked: {
                    if (srcInput.length === 0) srcInput.focus = true;
                    else if (loginUserInput.length === 0) loginUserInput.focus = true;
                    else if (loginPasswordInput.length === 0) loginPasswordInput.focus = true;
                    else {
                    }
                }
            }
        }
        Text {
            id: leftLink
            x: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            y: {
                return loginButton.y + loginButton.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            width: parent.width / 2 - x
            height: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
            }
            text: qsTr("扫码登录")
            color: {
                return themeConfig.value("brightColor", themeConfig.brightColor);
            }
            font.pixelSize: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
            }
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: .7
            MouseArea {
                id: leftLinkMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    leftLink.opacity = 1;
                }
                onExited: {
                    leftLink.opacity = .7;
                }
                onClicked: {
                    themeConfig.setValue("windowRadius", 24);
                }
            }
        }
        Text {
            id: rightLink
            x: parent.width / 2
            y: {
                return loginButton.y + loginButton.height + themeConfig.value("regularFontSize", themeConfig.regularFontSize) * 2;
            }
            width: x - leftLink.x
            height: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
            }
            text: qsTr("注册账户")
            color: {
                return themeConfig.value("brightColor", themeConfig.brightColor);
            }
            font.pixelSize: {
                return themeConfig.value("regularFontSize", themeConfig.regularFontSize);
            }
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            opacity: .7
            MouseArea {
                id: rightLinkMouseArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    rightLink.opacity = 1;
                }
                onExited: {
                    rightLink.opacity = .7;
                }
                onClicked: {
                }
            }
        }
    }

    Component.onCompleted: {
        if (themeConfig.value("windowRadius", "NULL") === "NULL")
            themeConfig.setValue("windowRadius", 24);
        if (themeConfig.value("elementRedius", "NULL") === "NULL")
            themeConfig.setValue("elementRedius", 8);
        if (themeConfig.value("regularFontSize", "NULL") === "NULL")
            themeConfig.setValue("regularFontSize", 16);
        if (themeConfig.value("darkColor", "NULL") === "NULL")
            themeConfig.setValue("darkColor", "#222831");
        if (themeConfig.value("mediumColor", "NULL") === "NULL")
            themeConfig.setValue("mediumColor", "#393e46");
        if (themeConfig.value("brightColor", "NULL") === "NULL")
            themeConfig.setValue("brightColor", "#00adb5");
        if (themeConfig.value("lightColor", "NULL") === "NULL")
            themeConfig.setValue("lightColor", "#cbedde");
        if (themeConfig.value("textColor", "NULL") === "NULL")
            themeConfig.setValue("textColor", "#687286");
        if (themeConfig.value("shadowColor", "NULL") === "NULL")
            themeConfig.setValue("shadowColor", "#161821");
        themeConfig.sync();
    }

    Settings {
        id: themeConfig
        category: "themeProfile"
        property int windowRadius: 24
        property int elementRedius: 8
        property int regularFontSize: 16
        property string darkColor: "#222831"
        property string mediumColor: "#393e46"
        property string brightColor: "#00adb5"
        property string lightColor: "#cbedde"
        property string textColor: "#687286"
        property string shadowColor: "#161821"
    }
}
