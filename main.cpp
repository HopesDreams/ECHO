#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QFont>
#include <QFontDatabase>
#include <QQmlContext>
#include <QSettings>

#include "TcpSocket.h"
#include "SHA256.h"
#include "Switchlanguage.h"
#include "XML.h"

int main(int argc, char *argv[])
{
#if QT_VERSION < QT_VERSION_CHECK(6, 0, 0)
    QCoreApplication::setAttribute(Qt::AA_EnableHighDpiScaling);
#endif
    QGuiApplication app(argc, argv);

    QFontDatabase::addApplicationFont(":/fonts/fonts/0xProtoNerdFontMono-Regular.ttf");
    QFontDatabase::addApplicationFont(":/fonts/fonts/NotoSansCJK-Regular.ttc");
    QFont notoSansCJKJP;
    notoSansCJKJP.setFamily("Noto Sans CJK JP");
    app.setFont(notoSansCJKJP);

    qmlRegisterType<TcpClient>("com.tcpsocket", 1, 0, "TcpSocket");
    qmlRegisterType<SHA256>("com.sha256", 1, 0, "SHA256");
    qmlRegisterType<XML>("com.xml", 1, 0, "XML");

    app.setOrganizationName("ECHO");
    QQmlApplicationEngine engine;

    SwitchLanguage *switchLanguage = new SwitchLanguage(&app, &engine);
    engine.rootContext()->setContextProperty("switchLanguage", switchLanguage);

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

    return QGuiApplication::exec();
}