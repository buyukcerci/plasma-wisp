/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "mailnotifiersettings.h"

#include <QDir>
#include <QFile>
#include <QTemporaryDir>
#include <QTest>

class MailNotifierSettingsTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void readsTheNotifiersSettings()
    {
        QTemporaryDir home;
        QVERIFY(home.isValid());
        QVERIFY(QDir(home.path()).mkpath(QStringLiteral("data/applications")));
        qputenv("XDG_CONFIG_HOME", home.path().toUtf8());
        qputenv("XDG_CONFIG_DIRS", home.path().toUtf8());
        qputenv("XDG_DATA_HOME", home.filePath(QStringLiteral("data")).toUtf8());
        qputenv("XDG_DATA_DIRS", home.path().toUtf8());

        const MailNotifierSettings settings;
        QCOMPARE(settings.read(), (QVariantMap{{QStringLiteral("kmail"), false}, {QStringLiteral("showButtons"), false}}));

        write(home.filePath(QStringLiteral("data/applications/org.kde.kmail2.desktop")), "[Desktop Entry]\nType=Application\n");
        write(home.filePath(QStringLiteral("akonadi_newmailnotifier_agentrc")), "[General]\nshowButtonToDisplayMail=true\n");
        QCOMPARE(settings.read(), (QVariantMap{{QStringLiteral("kmail"), true}, {QStringLiteral("showButtons"), true}}));
    }

private:
    static void write(const QString &path, const QByteArray &text)
    {
        QFile file(path);
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.write(text);
    }
};

QTEST_GUILESS_MAIN(MailNotifierSettingsTest)

#include "mailnotifiersettingstest.moc"
