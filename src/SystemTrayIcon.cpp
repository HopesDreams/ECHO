#include "../include/SystemTrayIcon.h"

SystemTrayIcon::SystemTrayIcon(QObject *parent)
    : QObject{parent}
{
    trayIcon = new QSystemTrayIcon(this);
    trayMenu = new QMenu();
    quitAction = new QAction("退出", this);
    trayMenu->addAction(quitAction);
    connect(quitAction, &QAction::triggered, this, QApplication::quit);
    trayIcon->setContextMenu(trayMenu);
}

bool SystemTrayIcon::setup(const QString &iconPath, const QString &toolTip) {
    QIcon icon(iconPath);
    if (icon.isNull()) return false;
    trayIcon->setIcon(icon);
    trayIcon->setToolTip(toolTip);
    return true;
}

void SystemTrayIcon::show() {
    if (QSystemTrayIcon::isSystemTrayAvailable()) trayIcon->show();
}

void SystemTrayIcon::showMessage(const QString &title, const QString &message, int msecs) {
    trayIcon->showMessage(title, message, QSystemTrayIcon::Information, msecs);
}