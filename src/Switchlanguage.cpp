#include "../include/Switchlanguage.h"

SwitchLanguage::SwitchLanguage(QGuiApplication *app, QQmlApplicationEngine *engine, QObject *parent)
    : QObject{parent}
{
    this->app = app;
    this->engine = engine;
}

const QStringList languageList = {"zh_CN", "zh_TW"};

void SwitchLanguage::switchLanguage(int languageIndex) {
    if (qTranslator) {
        app->removeTranslator(qTranslator);
        delete qTranslator;
        qTranslator = nullptr;
    }
    qTranslator = new QTranslator(this);
    if (qTranslator->load(QCoreApplication::applicationDirPath() + QString("/ECHO_") + languageList[languageIndex] + QString(".qm"))) {
        app->installTranslator(qTranslator);
        engine->retranslate();
    }
    else {
        delete qTranslator;
        qTranslator = nullptr;
    }
}
