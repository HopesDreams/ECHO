#ifndef SWITCHLANGUAGE_H
#define SWITCHLANGUAGE_H

#include <QObject>
#include <QTranslator>
#include <QGuiApplication>
#include <QQmlApplicationEngine>

class SwitchLanguage : public QObject
{
    Q_OBJECT

public:
    explicit SwitchLanguage(QGuiApplication *app, QQmlApplicationEngine *engine, QObject *parent = nullptr);

public slots:
    void switchLanguage(int languageIndex);

private:
    QGuiApplication *app;
    QQmlApplicationEngine *engine;
    QTranslator *qTranslator = new QTranslator(this);
};

#endif // SWITCHLANGUAGE_H
