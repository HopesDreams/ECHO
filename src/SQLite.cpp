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

QList<QStringList> SQLite::select(const QString &table, const QString &field, const QString &condition) {
    QList<QStringList> results;
    if (databaseOpened) {
        QSqlQuery sqlQuery(database);
        sqlQuery.exec("SELECT " + field + " FROM " + table + " " + condition);
        while (sqlQuery.next()) {
            QStringList result;
            for(int i = 0; i < sqlQuery.record().count(); i++) result.append(sqlQuery.value(i).toString());
            results.append(result);
        }
    }
    return results;
}

void SQLite::insert(const QString &table, const QString &field, const QString &value) {
    if (databaseOpened) {
        QSqlQuery sqlQuery(database);
        sqlQuery.exec("INSERT INTO " + table + "(" + field + ") VALUES (" + value + ")");
    }
}