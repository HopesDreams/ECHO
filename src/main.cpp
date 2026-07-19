#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QFont>
#include <QFontDatabase>
#include <QQmlContext>
#include <QSettings>

#include "../include/TcpClient.h"
#include "../include/Switchlanguage.h"
#include "../include/XML.h"
#include "../include/HASH.h"
#include "../include/SQLite.h"
#include "../include/SystemTrayIcon.h"
#include "../include/JSON.h"

int main(int argc, char *argv[])
{
#if QT_VERSION < QT_VERSION_CHECK(6, 0, 0)
    QCoreApplication::setAttribute(Qt::AA_EnableHighDpiScaling);
#endif
    QApplication app(argc, argv);

    QFontDatabase::addApplicationFont(":/fonts/fonts/0xProtoNerdFontMono-Regular.ttf");
    QFontDatabase::addApplicationFont(":/fonts/fonts/NotoSansCJK-Regular.ttc");
    QFont notoSansCJKJP;
    notoSansCJKJP.setFamily("Noto Sans CJK JP");
    app.setFont(notoSansCJKJP);

    qmlRegisterType<TcpClient>("com.tcpclient", 1, 0, "TcpClient");
    qmlRegisterType<SystemTrayIcon>("com.systemtrayicon", 1, 0, "SystemTrayIcon");

    app.setOrganizationName("ECHO");
    QQmlApplicationEngine engine;

    SwitchLanguage *switchLanguage = new SwitchLanguage(&app, &engine);
    engine.rootContext()->setContextProperty("SwitchLanguage", switchLanguage);

    XML *xml = new XML();
    engine.rootContext()->setContextProperty("XML", xml);

    HASH *hash = new HASH();
    engine.rootContext()->setContextProperty("HASH", hash);

    SQLite *sqlite = new SQLite;
    engine.rootContext()->setContextProperty("Sqlite", sqlite);

    JSON *json = new JSON;
    engine.rootContext()->setContextProperty("JSON", json);

    QSettings userSetting(QCoreApplication::applicationDirPath() + "/config/userSetting.conf", QSettings::IniFormat);
    switchLanguage->switchLanguage(userSetting.value("userSetting/language", 0).toInt());

    engine.rootContext()->setContextProperty("appDirPath", QCoreApplication::applicationDirPath());

    const QUrl url(QStringLiteral("qrc:/main.qml"));
    QObject::connect(
        &engine,
        &QQmlApplicationEngine::objectCreated,
        &app,
        [url](QObject *obj, const QUrl &objUrl) {
            if (!obj && url == objUrl)
                QCoreApplication::exit(-1);
        },
        Qt::QueuedConnection);
    engine.load(url);

    return app.exec();
}