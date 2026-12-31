[Plasma Wisp](../README.md) · [Installation](install.md) · [Usage](usage.md) · **Settings** · [Browser tabs](browser-tabs.md) · [Calendar and mail](calendar-and-mail.md) · [Development](development.md)

# Settings

There are two ways to open the settings:

- Right-click the wisp itself, the line or the capsule. (While the line is
  tucked under a window, clicks go through it to that window.)
- Or enter edit mode (right-click the desktop, **Enter Edit Mode**),
  right-click the widget's icon and choose **Configure Plasma Wisp…**

Changes take effect as soon as you press **Apply** or **OK**; there is no need
to restart the shell.

## Placement

| Setting | Default | What it does |
| --- | --- | --- |
| Position | Top center | Top center, top left, top right or bottom center. At the bottom the capsule grows upward. |
| Capsule's distance from the edge | 10 px | How far the capsule sits from the screen edge. The line always lies flat at the edge. |
| Over windows | Step aside | What the wisp does when a window's tabs or title bar lie under it: [see below](#over-windows). |
| Full screen | On | Fades the wisp out, and lets every click through, while a full-screen window (a video, a game) is active on its screen. |

### Over windows

- **Step aside:** the wisp becomes a slim line that clicks go through. It
  comes out briefly when something happens or on its keyboard shortcut.
- **Make room:** maximized windows start below the capsule, as with a panel.
  This works at the top or bottom center only; in a corner the wisp steps
  aside.
- **Stay on top:** the wisp covers the windows' tabs.

## Size

| Setting | Default | What it does |
| --- | --- | --- |
| Capsule size | 100 % | Scales the capsule and everything in it, 50 % to 200 %. |
| Line length | 160 px | The line's length on screen, whatever the capsule size. |
| Line thickness | 2 px | The same for its thickness. With a window under it, the line is 2 px thick at most. |
| When idle | Line shown | Hides the line while idle: see below. |

With the line hidden, nothing shows until something happens, and the top of
the screen takes no clicks. A notification shows the line for the length of
its glow, or its summary while that shows.
[What you missed](usage.md#what-you-missed) brings the line back until you
look.

## Look

| Setting | Default | What it does |
| --- | --- | --- |
| Theme | Automatic | Light or dark. Automatic follows the Plasma color scheme (as the Plasma style shows it, so the wisp matches the panel) and switches when the scheme does. |
| Glow | 100 % | How strong the glows are, from off to 150 %. |
| Accent color | From the cover art | The cover art's color (else the system accent), always the system accent, or a color of your own. |

## Activity

| Setting | Default | What it does |
| --- | --- | --- |
| Show | All | Music and videos, file copies and other jobs, downloads and app progress, the notification glow, the notification summary. Each can be turned off. |
| Summary stays for | 5 seconds | How long a notification's summary stays in the capsule, 1 to 30 seconds. Hovering it keeps it longer. |
| Paused media | Goes after 2 minutes | How long paused music or video keeps the capsule up before the wisp goes back to the line, or that it stays until it stops. Browsers keep a paused player around after a video ends; this lets it go. Playing again brings it back. |

## Calendar and mail

| Setting | Default | What it does |
| --- | --- | --- |
| Calendar | Off | Shows the next event from the calendars ticked on the **Calendars** page. Needs kdepim-addons: see [Calendar](calendar-and-mail.md#calendar). |
| Show it | 10 minutes before | How long before its start an event shows, 1 to 60 minutes. |
| Mail | On | Shows mail notifications as mail: sender, subject and how many came. Off, they show as any other notification does. Needs the notification summary. |
