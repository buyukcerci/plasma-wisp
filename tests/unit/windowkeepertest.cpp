/*
    SPDX-FileCopyrightText: 2026 Plasma Wisp contributors
    SPDX-License-Identifier: GPL-2.0-or-later
*/

#include "windowkeeper.h"

#include <QGuiApplication>
#include <QScreen>
#include <QSignalSpy>
#include <QTest>
#include <QWindow>

using namespace Qt::StringLiterals;

// What WindowKeeper uses of Plasma's class of this name: a desktop or panel,
// which tells the number of its screen and where that is.
namespace Plasma
{
class Containment : public QObject
{
    Q_OBJECT
    Q_PROPERTY(uint screen MEMBER m_screen)
    Q_PROPERTY(QRectF screenGeometry READ screenGeometry)

public:
    Containment(uint screen, const QRect &geometry, QObject *corona)
        : QObject(corona)
        , m_screen(screen)
        , m_geometry(geometry)
    {
    }

    QRectF screenGeometry() const
    {
        // That screen may be gone, and then Plasma may warn of it in the log.
        if (m_screen != 0) {
            ++s_askedInVain;
        }
        return m_geometry;
    }

    static inline int s_askedInVain = 0;

private:
    uint m_screen;
    QRectF m_geometry;
};
}

// And of Plasma::Corona: its containments are its children, and it tells
// when the screens change.
class FakeCorona : public QObject
{
    Q_OBJECT

public:
    // Plasma's screens in its order, with a desktop on each.
    void setScreens(const QList<QRect> &screens)
    {
        qDeleteAll(findChildren<Plasma::Containment *>());
        // One of another activity, on no screen; the last screen comes first.
        new Plasma::Containment(uint(-1), QRect(), this);
        for (qsizetype i = screens.size() - 1; i >= 0; --i) {
            new Plasma::Containment(uint(i), screens[i], this);
        }
        Q_EMIT screenGeometryChanged(0);
    }

Q_SIGNALS:
    void screenGeometryChanged(uint id);
};

// The same with the type the signal had before Plasma 6.8.
class OlderCorona : public QObject
{
    Q_OBJECT

Q_SIGNALS:
    void screenGeometryChanged(int id);
};

// Runs with three screens (see main()): Qt's primary one, one to the right of
// it, and one that lies over the first. The offscreen platform puts a window
// back on the screen its position is on, a moment later, and a layer-shell
// surface has no position but 0,0. So the one to the right only tells where a
// window is made, and what happens later is looked at on the other two.
class WindowKeeperTest : public QObject
{
    Q_OBJECT

private:
    // Where the screen of this name in screens.json lies.
    static QRect screenGeometry(const QString &name)
    {
        const QList<QScreen *> screens = QGuiApplication::screens();
        for (const QScreen *screen : screens) {
            if (screen->name() == name) {
                return screen->geometry();
            }
        }
        return {};
    }

    static QString screenOf(const QWindow &window)
    {
        return window.screen() ? window.screen()->name() : QString();
    }

private Q_SLOTS:
    void showsOnlyWhenTold()
    {
        QWindow window;
        WindowKeeper keeper;
        keeper.setWindow(&window);
        QVERIFY(!window.isVisible());
        keeper.setShown(true);
        QVERIFY(window.isVisible());
        QCOMPARE(window.screen(), QGuiApplication::primaryScreen());
        keeper.setShown(false);
        QVERIFY(!window.isVisible());
        // Hidden on purpose: it stays hidden.
        QTest::qWait(600);
        QVERIFY(!window.isVisible());
    }

    void followsPlasmasPrimaryScreen()
    {
        const QRect first = screenGeometry(u"first"_s);
        const QRect right = screenGeometry(u"right"_s);
        const QRect over = screenGeometry(u"over"_s);
        QCOMPARE(QGuiApplication::primaryScreen()->name(), u"first"_s);
        QCOMPARE(right.x(), first.width());
        FakeCorona corona;
        corona.setScreens({right, first});

        QWindow window;
        WindowKeeper keeper;
        keeper.setCorona(&corona);
        keeper.setWindow(&window);
        keeper.setShown(true);
        QCOMPARE(screenOf(window), u"right"_s);
        QCOMPARE(Plasma::Containment::s_askedInVain, 0);
        // Its first look at the screens is over: from here on, only what the
        // corona tells makes it look again.
        QTest::qWait(600);

        // Another one is made primary in the display settings, and another.
        corona.setScreens({over, first});
        QTRY_COMPARE(screenOf(window), u"over"_s);
        QVERIFY(window.isVisible());
        QTest::qWait(600);
        QCOMPARE(screenOf(window), u"over"_s);
        corona.setScreens({first, over});
        QTRY_COMPARE(screenOf(window), u"first"_s);
        QVERIFY(window.isVisible());

        // Plasma's screen that Qt doesn't have (yet): Qt's primary one.
        corona.setScreens({QRect(5000, 0, 1000, 1000)});
        QTest::qWait(600);
        QCOMPARE(screenOf(window), u"first"_s);
        QVERIFY(window.isVisible());
        QCOMPARE(Plasma::Containment::s_askedInVain, 0);
    }

    void hearsOfScreensFromAnyPlasma()
    {
        OlderCorona corona;
        QWindow window;
        WindowKeeper keeper;
        keeper.setCorona(&corona);
        keeper.setWindow(&window);
        keeper.setShown(true);
        // No desktop yet, as while Plasma starts.
        QCOMPARE(screenOf(window), u"first"_s);
        QTest::qWait(600);

        new Plasma::Containment(0, screenGeometry(u"over"_s), &corona);
        Q_EMIT corona.screenGeometryChanged(0);
        QTRY_COMPARE(screenOf(window), u"over"_s);
    }

    // What layer-shell-qt does when the compositor closes the surface, as
    // when its monitor is unplugged.
    void comesBackAfterItsSurfaceIsClosed()
    {
        QWindow window;
        WindowKeeper keeper;
        keeper.setWindow(&window);
        keeper.setShown(true);

        QVERIFY(window.close());
        QVERIFY(!window.isVisible());
        QTRY_VERIFY_WITH_TIMEOUT(window.isVisible(), 2000);

        // Closed over and over: it tries again, but less and less often.
        QSignalSpy visible(&window, &QWindow::visibleChanged);
        const auto closeAgain = connect(&window, &QWindow::visibleChanged, &window, [&window](bool shown) {
            if (shown) {
                QMetaObject::invokeMethod(&window, &QWindow::close, Qt::QueuedConnection);
            }
        });
        window.close();
        QTest::qWait(3000);
        QVERIFY2(visible.count() <= 8, qPrintable(QString::number(visible.count())));
        disconnect(closeAgain);
        QTRY_VERIFY_WITH_TIMEOUT(window.isVisible(), 6000);
    }

    void survivesTheWindowAndCorona()
    {
        WindowKeeper keeper;
        keeper.setShown(true);
        {
            QWindow window;
            FakeCorona corona;
            keeper.setWindow(&window);
            keeper.setCorona(&corona);
        }
        QTest::qWait(600);
        QCOMPARE(keeper.window(), nullptr);
        QCOMPARE(keeper.corona(), nullptr);
    }
};

int main(int argc, char **argv)
{
    // Three screens for Qt's offscreen platform.
    qputenv("QT_QPA_PLATFORM", QByteArrayLiteral("offscreen:configfile=" WISP_SCREENS));
    QGuiApplication app(argc, argv);
    WindowKeeperTest test;
    return QTest::qExec(&test, argc, argv);
}

#include "windowkeepertest.moc"
