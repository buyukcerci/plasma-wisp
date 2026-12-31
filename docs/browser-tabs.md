[Plasma Wisp](../README.md) · [Installation](install.md) · [Usage](usage.md) · [Settings](settings.md) · **Browser tabs** · [Calendar and mail](calendar-and-mail.md) · [Development](development.md)

# Switching to the playing browser tab

Clicking the music capsule always brings the right browser window forward. To
have the browser also switch to the tab that plays, set up Plasma Browser
Integration. Without it, the wisp works all the same.

1. Install the host: `sudo pacman -S plasma-browser-integration` (on Arch and
   CachyOS; many Plasma installs have it already).
2. Add the **Plasma Integration** extension by KDE from the Chrome Web Store
   (Chrome, Chromium, Brave, Edge, Vivaldi) or from Firefox's add-ons site.
3. Restart the browser once. The extension's icon should not show an error.

## If the extension can't connect

If the extension says that it can't connect to the native host, the browser
reads its native messaging folder elsewhere. Copy the host's manifest into the
browser's own folder, for Brave:

```sh
mkdir -p ~/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts
cp /etc/opt/chrome/native-messaging-hosts/org.kde.plasma.browser_integration.json \
   ~/.config/BraveSoftware/Brave-Browser/NativeMessagingHosts/
```

## How it works

The extension gives the browser's media its own player in Plasma, which can
bring its tab to the front. The wisp asks it to, then raises the window as
soon as its title shows the track (half a second at most). It listens for
changes and does nothing while the capsule is not clicked.
