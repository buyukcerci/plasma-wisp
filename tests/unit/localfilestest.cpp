/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "localfiles.h"

#include <QDir>
#include <QFile>
#include <QJSEngine>
#include <QTemporaryDir>
#include <QTest>

class LocalFilesTest : public QObject
{
    Q_OBJECT

private Q_SLOTS:
    void findsTheFolder()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        QFile file(dir.filePath(QStringLiteral("half written #1.iso")));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.close();

        const QUrl folder = QUrl::fromLocalFile(dir.path());
        QCOMPARE(find(folder), folder);
        QCOMPARE(find(QUrl::fromLocalFile(file.fileName())), folder);
        // Not there yet, or no more.
        QCOMPARE(find(QUrl::fromLocalFile(dir.filePath(QStringLiteral("gone.iso")))), folder);
    }

    // Folders are often links: ~/Downloads on another disk, say.
    void followsLinks()
    {
        QTemporaryDir dir;
        QVERIFY(dir.isValid());
        const auto path = [&dir](const char *name) {
            return dir.filePath(QString::fromLatin1(name));
        };
        QVERIFY(QDir().mkdir(path("disk")));
        QFile file(path("disk/file.iso"));
        QVERIFY(file.open(QIODevice::WriteOnly));
        file.close();
        QVERIFY(QFile::link(path("disk"), path("Downloads")));
        QVERIFY(QFile::link(path("Downloads"), path("link to a link")));
        QVERIFY(QFile::link(path("disk/file.iso"), path("latest.iso")));
        QVERIFY(QFile::link(path("gone"), path("broken")));

        const QUrl folder = QUrl::fromLocalFile(dir.path());
        const QUrl downloads = QUrl::fromLocalFile(path("Downloads"));
        // The folder by the name the user knows it by.
        QCOMPARE(find(downloads), downloads);
        QCOMPARE(find(QUrl::fromLocalFile(path("link to a link"))), QUrl::fromLocalFile(path("link to a link")));
        QCOMPARE(find(QUrl::fromLocalFile(path("Downloads/file.iso"))), downloads);
        // A link to a file, or to nothing, is in the folder it is in.
        QCOMPARE(find(QUrl::fromLocalFile(path("latest.iso"))), folder);
        QCOMPARE(find(QUrl::fromLocalFile(path("broken"))), folder);
    }

    // A slow share, and an impatient user.
    void looksOnceAtATime()
    {
        QTemporaryDir dir;
        QTemporaryDir other;
        QVERIFY(dir.isValid() && other.isValid());
        QJSEngine engine;
        LocalFiles files;
        engine.evaluate(QStringLiteral("var found = []"));
        const QJSValue callback = engine.evaluate(QStringLiteral("(folder => { found.push(folder); })"));
        const auto count = [&engine] {
            return engine.evaluate(QStringLiteral("found.length")).toInt();
        };
        const QUrl url = QUrl::fromLocalFile(dir.path());
        files.findFolder(url, callback);
        files.findFolder(url, callback);
        files.findFolder(QUrl::fromLocalFile(other.path()), callback);
        files.findFolder(url, callback);
        QTRY_COMPARE(count(), 2);
        QTest::qWait(300);
        QCOMPARE(count(), 2);
        // Once it has answered, it looks again.
        files.findFolder(url, callback);
        QTRY_COMPARE(count(), 3);
    }

    void ignoresRemotePlaces()
    {
        QCOMPARE(find(QUrl(QStringLiteral("sftp://example.org/home/x"))), QUrl());
    }

private:
    // What findFolder() calls back with; empty when it doesn't.
    QUrl find(const QUrl &url)
    {
        QJSEngine engine;
        LocalFiles files;
        engine.evaluate(QStringLiteral("var found = ''"));
        files.findFolder(url, engine.evaluate(QStringLiteral("(folder => { found = folder; })")));
        const auto found = [&engine] {
            return engine.globalObject().property(QStringLiteral("found")).toString();
        };
        // It never answers from inside the call, which would mean it waited.
        if (!found().isEmpty()) {
            return QUrl(QStringLiteral("error:answered-at-once"));
        }
        if (!QTest::qWaitFor([&found] { return !found().isEmpty(); }, 1000)) {
            return {};
        }
        return QUrl(found());
    }
};

QTEST_GUILESS_MAIN(LocalFilesTest)

#include "localfilestest.moc"
