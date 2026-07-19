#ifndef SYSTEMTRAYICON_H
#define SYSTEMTRAYICON_H

#include <QObject>
#include <QApplication>
#include <QSystemTrayIcon>
#include <QMenu>
#include <QAction>

class SystemTrayIcon : public QObject
{
    Q_OBJECT

public:
    explicit SystemTrayIcon(QObject *parent = nullptr);

signals:
    void showWindow();

public slots:
    bool setup(const QString &iconPath = ":/images/images/logo.png", const QString &toolTip = "ECHO");
    void show();
    void showMessage(const QString &title, const QString &message, int msecs = 3000);

private:
    QSystemTrayIcon *trayIcon;
    QMenu *trayMenu;
    QAction *quitAction;
};

#endif // SYSTEMTRAYICON_H
