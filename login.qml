import QtCore
import QtQuick
import QtQuick.Controls

Window {
    id: root
    width: 360
    height: 480
    visible: true
    flags: Qt.FramelessWindowHint | Qt.Window
    color: "transparent"
    Rectangle {
        id: rootBack
        anchors.fill: parent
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
        height: 36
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
                top: topMenu.top
                right: topMenu.right
            }
            width: 48
            height: 36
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
                font.pixelSize: 20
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
        x: 0
        y: rootBack.height / 3
        width: parent.width
        height: parent.height - y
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
            x: 32
            y: 72
            width: parent.width - 32 * 2
            height: 32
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
                    leftPadding: 8
                    rightPadding: 8
                    clip: true
                    color: {
                        return themeConfig.value("textColor", themeConfig.textColor);
                    }
                    font.pixelSize: 24
                    Text {
                        id: srcInputPlaceholder
                        anchors.fill: parent
                        leftPadding: 8
                        rightPadding: 8
                        text: qsTr("于此键入服务地址")
                        color: {
                            return themeConfig.value("darkColor", themeConfig.darkColor);
                        }
                        font.pixelSize: 24
                        visible: srcInput.length === 0 && !srcInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: srcTestArea
            x: 32
            y: srcBorder.y + srcBorder.height + 4
            width: parent.width - 32 * 2
            height: 24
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
                width: 96
                radius: {
                    return themeConfig.value("elementRedius", themeConfig.elementRedius);
                }
                color: {
                    return themeConfig.value("mediumColor", themeConfig.mediumColor);
                }
                Text {
                    id: srcTestButtonLabel
                    anchors.fill: parent
                    text: qsTr("测试连接")
                    color: {
                        return themeConfig.value("textColor", themeConfig.textColor);
                    }
                    font.pixelSize: 16
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
                MouseArea {
                    id: srcTestButtonMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: {
                        srcTestButton.color = themeConfig.value("brightColor", themeConfig.brightColor);
                        srcTestButtonLabel.color = themeConfig.value("lightColor", themeConfig.lightColor)
                    }
                    onExited: {
                        srcTestButton.color = themeConfig.value("mediumColor", themeConfig.mediumColor);
                        srcTestButtonLabel.color = themeConfig.value("textColor", themeConfig.textColor);
                    }
                    onClicked: {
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
                    return themeConfig.value("textColor", themeConfig.textColor);
                }
                font.pixelSize: 16
            }
        }
        Rectangle {
            id: loginUserBorder
            x: 32
            y: srcTestArea.y + srcTestArea.height + 16
            width: parent.width - 32 * 2
            height: 32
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
                    leftPadding: 8
                    rightPadding: 8
                    clip: true
                    color: {
                        return themeConfig.value("textColor", themeConfig.textColor);
                    }
                    font.pixelSize: 20
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginUserInputPlaceholder
                        anchors.fill: parent
                        leftPadding: 8
                        rightPadding: 8
                        text: qsTr("于此键入账户")
                        color: {
                            return themeConfig.value("darkColor", themeConfig.darkColor);
                        }
                        font.pixelSize: 20
                        verticalAlignment: Text.AlignVCenter
                        visible: loginUserInput.length === 0 && !loginUserInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: loginPasswordBorder
            x: 32
            y: loginUserBorder.y + loginUserBorder.height + 8
            width: parent.width - 32 * 2
            height: 32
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
                    leftPadding: 8
                    rightPadding: 8
                    clip: true
                    echoMode: TextInput.Password
                    color: {
                        return themeConfig.value("textColor", themeConfig.textColor);
                    }
                    font.pixelSize: 20
                    verticalAlignment: Text.AlignVCenter
                    Text {
                        id: loginPasswordInputPlaceholder
                        anchors.fill: parent
                        leftPadding: 8
                        rightPadding: 8
                        text: qsTr("于此键入密码")
                        color: {
                            return themeConfig.value("darkColor", themeConfig.darkColor);
                        }
                        font.pixelSize: 20
                        verticalAlignment: Text.AlignVCenter
                        visible: loginPasswordInput.length === 0 && !loginPasswordInput.activeFocus
                    }
                }
            }
        }
        Rectangle {
            id: loginButton
            x: 32
            y: loginPasswordBorder.y + loginPasswordBorder.height + 16
            width: parent.width - 32 * 2
            height: 36
            radius: {
                return themeConfig.value("elementRedius", themeConfig.elementRedius);
            }
            color: {
                return themeConfig.value("mediumColor", themeConfig.mediumColor);
            }
            Text {
                id: loginButtonLabel
                anchors.fill: parent
                text: qsTr("登录")
                color: {
                    return themeConfig.value("textColor", themeConfig.textColor);
                }
                font.pixelSize: 24
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            MouseArea {
                id: loginButtonArea
                anchors.fill: parent
                hoverEnabled: true
                onEntered: {
                    loginButton.color = themeConfig.value("brightColor", themeConfig.brightColor);
                    loginButtonLabel.color = themeConfig.value("lightColor", themeConfig.lightColor)
                }
                onExited: {
                    loginButton.color = themeConfig.value("mediumColor", themeConfig.mediumColor);
                    loginButtonLabel.color = themeConfig.value("textColor", themeConfig.textColor);
                }
                onClicked: {
                }
            }
        }
    }

    Component.onCompleted: {
        if (themeConfig.value("mediumColor", "NULL") === "NULL") {
            themeConfig.setValue("windowRadius", "24");
            themeConfig.setValue("elementRedius", "8");
            themeConfig.setValue("darkColor", "#222831");
            themeConfig.setValue("mediumColor", "#393e46");
            themeConfig.setValue("brightColor", "#00adb5");
            themeConfig.setValue("lightColor", "#cbedde");
            themeConfig.setValue("textColor", "#687286");
            themeConfig.sync();
        }
    }

    Settings {
        id: themeConfig
        category: "themeProfile"
        property int windowRadius: 24
        property int elementRedius: 8
        property string darkColor: "#222831"
        property string mediumColor: "#393e46"
        property string brightColor: "#00adb5"
        property string lightColor: "#cbedde"
        property string textColor: "#687286"
    }
}
