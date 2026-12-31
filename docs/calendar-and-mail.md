[Plasma Wisp](../README.md) · [Installation](install.md) · [Usage](usage.md) · [Settings](settings.md) · [Browser tabs](browser-tabs.md) · **Calendar and mail** · [Development](development.md)

# Calendar and mail

The wisp never signs in to Google or anywhere else and keeps no passwords or
tokens. It reads the calendars KDE's PIM apps already sync, the same way the
Digital Clock's agenda does, and it shows mail from the notifications your
mail app or browser already sends.

## Calendar

1. Install the PIM parts (KOrganizer instead of Merkuro works too):

   ```sh
   sudo pacman -S --needed kdepim-addons kdepim-runtime merkuro
   ```

2. Open **Merkuro Calendar**, then **Settings → Accounts → Add Account**,
   choose **Google Groupware** and sign in to Google in the window that opens.
   Wait until the calendars show in Merkuro.
3. In Wisp's settings, open the **Calendars** page and tick the calendars to
   show. The Digital Clock shares this list.
4. On the **General** page, under **Calendar and mail**, tick **Show the next
   event before it starts** and pick how many minutes before.

### Good to know

- **Google Meet links:** a link that Google Calendar adds by itself is not in
  the event's text that the plugin passes on. The camera button only shows
  when the link is in the event's description or title, as Zoom, Teams and
  most invitations put it.
- **Reminders:** Merkuro's and KOrganizer's reminders still pop up as
  notifications, and show in the summary with a calendar mark.
- **What it costs:** while it is off, the calendar plugin is not loaded. While
  it is on, the plugin tells the wisp when events change, and one timer wakes
  when the countdown's minute changes, when an event comes or goes, at
  midnight, and every 15 minutes at the latest.

## Mail

**Show new mail with its sender and subject** is on by default. It works with
the new-mail notifications of:

- **KMail:** add the Gmail account in KMail. KDE's new mail notifier then
  sends a notification with the sender, subject and folder. Clicking the wisp
  opens KMail, and starts it if it isn't running.
- **Gmail in the browser:** allow notifications for mail.google.com in the
  browser, and turn on desktop notifications in Gmail's settings. The tab must
  be open. Clicking the wisp opens the mail in that tab.
- **Thunderbird and other mail apps:** the wisp also knows Betterbird,
  Evolution, Geary, Mailspring, Claws Mail, Sylpheed and Kube by name.

Firefox doesn't tell Plasma which site a notification comes from, so Gmail's
show there as any other notification does. Chrome, Chromium, Brave, Edge and
Vivaldi do tell.

### Opening the mail itself from KMail

To have the click open that mail, turn on **Show Action Buttons** in KMail
under Settings → Configure KMail → Accounts → Receiving → Other Actions… The
click then does what the notification's "Show mail" button does, also after
Plasma's popup is gone. The wisp's settings page warns while that KMail
setting is off.

When several mails arrive at once, KMail sends one notification for all of
them, and the click opens KMail.

### The number of new mails

The count is the number of new mails since you last clicked one, and it starts
again when none has come for 30 minutes. It is not the unread count of the
inbox, which would need the wisp to read the mailbox. When a notification
doesn't make clear how many mails it is about, no number shows until the count
starts again.

## Why not connect to Google directly

Gmail's read scopes are "restricted", so an app that reads mail itself needs
Google's verification and a yearly paid security assessment, and a desktop
widget would have to ship its own OAuth client. KDE's PIM storage (Akonadi)
already holds the account, and works for Nextcloud and other calendars too.
