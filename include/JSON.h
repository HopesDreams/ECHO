#ifndef JSON_H
#define JSON_H

#include <QObject>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>

class JSON : public QObject
{
    Q_OBJECT
public:
    explicit JSON(QObject *parent = nullptr);

public slots:
    QList<QStringList> getJson(QJsonDocument document);
    QList<QStringList> getJson(const QString &json);
    QList<QStringList> getJson(const QByteArray &json);
    QString createJson(QList<QStringList> array);
};

#endif // JSON_H
