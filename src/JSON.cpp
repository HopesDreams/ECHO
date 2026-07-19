#include "../include/JSON.h"

JSON::JSON(QObject *parent)
    : QObject{parent}
{}

QList<QStringList> JSON::getJson(QJsonDocument document) {
    QList<QStringList> results;
    if (document.isObject())
    {
        QJsonObject object = document.object();
        for (auto iter = object.begin(); iter != object.end(); iter++)
        {
            QStringList result;
            result.append(iter.key());
            result.append(iter.value().toString());
            results.append(result);
        }
    }
    return results;
}

QList<QStringList> JSON::getJson(const QString &json) {
    QJsonDocument document = QJsonDocument::fromJson(json.toUtf8());
    return getJson(document);
}

QList<QStringList> JSON::getJson(const QByteArray &json) {
    QJsonDocument document = QJsonDocument::fromJson(json);
    return getJson(document);
}

QString JSON::createJson(QList<QStringList> array) {
    QJsonObject object;
    for (auto stringList : array) object[stringList.at(0)] = stringList.at(1);
    QJsonDocument document(object);
    return document.toJson(QJsonDocument::Compact);
}