#include "SQLite.h"

SQLite::SQLite(QObject *parent)
    : QObject{parent}
{
    database.setDatabaseName(QCoreApplication::applicationDirPath() + "/databases/userDatabase.db");
    databaseOpened = database.open();
    if (databaseOpened) {
        QSqlQuery sqlQuery(database);
        sqlQuery.exec("SELECT name FROM sqlite_master WHERE type='table' AND name='users'");
        if (!sqlQuery.first()) initDatabase();
    }
}

void SQLite::initDatabase() {
    if (databaseOpened) {
        QSqlQuery sqlQuery(database);
        sqlQuery.exec("CREATE TABLE IF NOT EXISTS users ("
            "uid TEXT PRIMARY KEY,"
            "src TEXT NOT NULL,"
            "name TEXT,"
            "headImagePath TEXT)");
    }
}

QList<QStringList> SQLite::select(const QString &table, QStringList fields, const QString &condition, QStringList values) {
    QList<QStringList> results;
    QStringList fieldList;
    if (table == "users") fieldList = {"uid", "src", "name", "headImagePath", "COUNT(*)", "DISTINCT src"};

    for (int i = 0; i < fields.length(); i++)
        if (!fieldList.contains(fields[i])) return {};

    if (databaseOpened) {
        QSqlQuery sqlQuery(database);

        QString field;
        if (fields.length() == 0) field = "*";
        else field = fields[0];
        for (int i = 1; i < fields.length(); i++) field += ", " + fields[i];

        if (condition.isNull()) sqlQuery.prepare("SELECT " + field + " FROM " + table);
        else {
            sqlQuery.prepare("SELECT " + field + " FROM " + table + " " + condition);
            for (int i = 0; i < values.length(); i++) sqlQuery.addBindValue(values[i]);
        }
        sqlQuery.exec();

        while (sqlQuery.next()) {
            QStringList result;
            for(int i = 0; i < sqlQuery.record().count(); i++) result.append(sqlQuery.value(i).toString());
            results.append(result);
        }
    }
    return results;
}

void SQLite::insert(const QString &table, QStringList fields, QStringList values) {
    QStringList fieldList;
    if (table == "users") fieldList = {"uid", "src", "name", "headImagePath", "COUNT(*)", "DISTINCT src"};

    for (int i = 0; i < fields.length(); i++)
        if (!fieldList.contains(fields[i])) return;

    if (databaseOpened) {
        QSqlQuery sqlQuery(database);

        QString field = fields[0];
        QString value = "?";
        for (int i = 1; i < fields.length(); i++) field += ", " + fields[i];
        for (int i = 1; i < values.length(); i++) value += ", ?";

        sqlQuery.prepare("INSERT INTO " + table + "(" + field + ") VALUES (" + value + ")");
        for (int i = 0; i < values.length(); i++) sqlQuery.addBindValue(values[i]);
        sqlQuery.exec();
    }
}