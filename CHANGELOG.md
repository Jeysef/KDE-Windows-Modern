# Changelog

All notable changes to this project are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
the `Version` field shared by every component's metadata.

## [Unreleased]

## [1.3.2] - 2026-12-30

### Added

- **Bazzite, Kinoite and other systems with a read-only `/usr` get the
  system tray and the taskbar too** (#41). Both install into the home
  folder there, without a password, and Plasma's own taskbar comes back by
  itself if an update stops ours from loading. Releases have both applets
  ready-made for these systems, so nothing has to be layered for them.
  `tests/live.sh homeapplets` runs the taskbar this way;
  `tests/bazzite.sh` installs everything on the real Bazzite image.

### Fixed

- **"Everything" sets up the panel and the wallpaper again.** With both C++
  applets installed, Plasma was stopped at the moment the installer asked it
  for our panel layout and wallpaper, and the request was lost without an
  error: you kept your old panel. If that happened to you, run
  `./install.sh lookfeel`.
- A dropped download is tried again. Before, one lost connection while
  fetching the ready-made applets led to a build, and to "cmake: command not
  found" without a compiler.
- Without Kvantum, applications keep the Breeze style instead of Qt's bare
  one.
- The taskbar pins the app store you have (Discover, Bazaar or GNOME
  Software); without Discover there was a blank icon.
- A C++ applet that could not be installed was always reported as "missing
  build dependencies or compiler", even after a successful build (#41).
- A ready-made plugin that does not load on your system is no longer
  installed; the applet is built instead.

## [1.3.1] - 2026-12-29

### Added

- Taskbar: an app with two or more windows shows a second plate behind
  its button, as on Windows 11, with the app icon the same size; the bar
  under it keeps the theme's colour and length for the window's state.
  Ctrl+click cycles through the group's windows. Thanks @Mo999salah
  (#38, #39). `tests/icontasks/e2e.py group` checks both live.

### Changed

- README: the Start menu screenshots show the Windows 11 layout. They come
  from `scripts/demo/` (a throwaway nested session with demo files; see
  `docs/RELEASE.md`, 1a), now kept in the repository.

### Fixed

- **The system tray and taskbar survive Qt updates.** Going from Qt 6.11
  to 6.12 left an error in place of the tray, and the stock taskbar: the
  QML compiled to C++ inside the plugins used Qt's private API, which only
  works with the Qt version it was built for. The plugins and the login
  screen no longer contain it, and CI refuses builds that do. If your tray
  is broken now, run `./install.sh systray` and `./install.sh icontasks`
  once more. A Plasma update that changes its own libraries can still
  need that.
- **The Plasma style is used again on KDE Frameworks 6.33.** The new version
  ignores styles described by the old `metadata.desktop` and silently shows
  Breeze's panel, task buttons and popups instead; ours now has a
  `metadata.json`. Run `./install.sh themes` if your task buttons are square
  with a line on top.
- Taskbar: every Plasma update put the stock taskbar back. A small service
  (`windows-modern-taskbar.service`) now moves it aside again at boot, or
  puts it back if ours can no longer load, so there is always a working
  taskbar.
- Building the applets or the login screen after an update starts from
  scratch instead of reusing files built for the old Qt, and nothing is
  installed that does not load. The login screen's installer called an
  outdated build "up-to-date" and would have installed one that cannot
  start.
- `verify.sh` / `verify-all.sh --installed` notice a plugin that no longer
  loads (they said OK).
- Login screen: installs on Arch and CachyOS, where the program is in
  `/usr/lib` rather than `/usr/libexec` (#40, thanks @chartliex); on Arch
  its backup now follows package updates.
- Lock screen: "Show clock" and "Show media controls" in System Settings
  enable Apply, and turning the clock off works (#43, thanks
  @Jumanjidev). Screen readers can read the time and date. "Hide
  clock when prompt is hidden" is gone: our prompt has no clock, so it did
  nothing.
- Installer: a failed applet build shows the compiler's errors and where
  the full log is, and on image-based systems (Bazzite, Kinoite) it says
  up front that `/usr` is read-only (#41).
- Taskbar: icons sit in the middle of the space above the bar instead of on
  the bar, at every taskbar height (#42, thanks @Jumanjidev).
- Taskbar: with other Plasma styles, their "+" badge no longer covers the bar
  under an app with several windows; the second plate already shows the group.
- Reinstalling the Start menu without being asked for a layout no longer
  copies the first Start button's layout to the others.
- Taskbar: a job's progress (copying, moving, downloading) is a green bar
  under the icon in place of the running bar, as on Windows 11, with a
  faint track for the rest; the theme drew a bar across the middle of the
  button, mostly hidden behind the icon. Groups keep their second plate.
  `tests/icontasks/e2e.py progress` checks it live, with a hidden
  `.desktop` file standing in for an app (`FakeProgress` in
  `tests/e2e/taskbar.py`).
- Calendar: a touchpad swipe over the month grid turns one page per wheel
  notch's worth of scrolling instead of one page per scroll event (a
  swipe skipped a year); sideways swipes turn no page. From @Karim0x1's
  fork.

## [1.3.0] - 2026-12-10

### Added

- Installer menu: pick several components in one run, e.g. `2 3 15`,
  `2,3,15` or a range `7-11` (#29). Everything is checked before anything
  installs; dependencies run first.
- openSUSE Tumbleweed: the installer installs the dependencies with
  zypper (Kvantum and Kvantum Manager, Flatpak, the C++ applets' build
  tools) and Cascadia Mono; the README lists the packages for building
  by hand. When a system has both, zypper is used before dnf.
  `tests/deps/test.sh` (run by `verify-all.sh`) checks each
  distribution's package list. Thanks @Josephcz (#37).
- Translations: the applets have French catalogues (`po/fr/`), installed
  with `./install.sh translations` (also part of `all`) and removed by
  `./uninstall.sh translations`; `po/extract.sh` refreshes them. Quick
  Settings' texts go through KDE's i18n (`qsTr` is never translated in
  Plasma). Thanks @elchaz1970 (#31).
- Start menu: a "Windows 11" layout, chosen under right-click Start →
  Configure → Layout: search at the top, pinned apps in a grid, and a
  footer with the user, shortcuts (Documents, Downloads, This PC and
  Settings unless others are ticked in the settings) and the power
  button. It is the default; Classic, the layout so far, is one setting
  away, and the installer asks which one to use (Enter keeps the current
  choice; `WM_STARTMENU_LAYOUT=classic|windows11` answers it in scripts).
  Switching takes effect at once. Thanks @elchaz1970 (#32).
- Start menu: the Update shortcut opens the distribution's own updater
  (Discover, Pamac, GNOME Software, Mint Update, Update Manager, Octopi,
  dnfdragora); its app and icon can be set in the Start menu settings
  (#31).

### Fixed

- Arch Linux: the dependency installer no longer asks for `dbusmenu-qt6`,
  which Arch does not have (the tray bundles its own DBusMenu code);
  thanks @gemeguardian (#30). The tray's CMake declares the Qt Widgets
  module it links against (#27).
- Installer safety (from @RedHatOnTop's audit, #33): the login screen
  build stops when its patch fits neither forward nor in reverse, instead
  of installing an unpatched greeter; the root install refuses a greeter
  built from another login manager commit than the one pinned; the greeter
  uninstall also removes the theme and wallpaper it copied to `/usr/share`
  (when no package owns them); Quick Settings' dark mode tile accepts only
  a plain theme id from its settings, as the id goes through a shell.
- Logout screen: in light mode its name, countdown and button labels were
  dark grey on the dark backdrop; they are white in both modes, like the
  lock screen (`scripts/theme/logout-colors.py`, applied by
  `install.sh sessionlock`); thanks @elchaz1970 (#34).
- Taskbar previews: the hovered card's highlight can no longer be drawn
  onto the taskbar while the preview popup opens or closes (it is only
  shown inside the popup); from the Karim0x1 fork.
- Recent Items had no icon (Start menu, Dolphin's Places): the committed
  `document-open-recent` SVGs used an undeclared `sodipodi:` prefix, which
  Qt refuses. `verify-all.sh` now parses every icon SVG; thanks
  @elchaz1970 (#31).
- Start menu: "Recent Items" opened Documents; it opens recent files. All
  apps sorting: A-Z and Z-A have letter headers, "Category" groups apps
  under their menu categories, and "Newest/Oldest first" are gone (they
  sorted by file path); the settings showed A-Z whatever was saved (#31).
- Start menu: the scrollbar of All apps and of the search results covered
  the right edge of every row (its text and highlight); rows now end where
  the scrollbar begins.
- Start menu: typing a search with the pointer resting over the menu could
  select the result under the pointer instead of the top match, when the
  pointer had been somewhere else at an earlier search.
- Login screen: after installing the greeter it showed the distribution's
  wallpaper (Fedora's, say) instead of Windows Modern's; the installer
  copied ours but never set it. It is now the login screen's default
  (`/usr/lib/plasmalogin/plasmalogin.conf.d/90-windows-modern.conf`, removed
  on uninstall); a wallpaper picked in System Settings → Login Screen
  still wins (#27).
- Tray flyout: a card the pointer crossed on its way out stayed lit; it
  goes back to plain when the pointer leaves it for empty space.
- Alt+Tab switcher: always opens on the primary monitor, as on Windows 11.
  It followed the mouse between monitors. Applies after the next login.
- Installer: Alt+Tab lists windows from every monitor, as on Windows 11.
  It was limited to the current monitor. Re-run `./install.sh` or set
  `kwinrc [TabBox] MultiScreenMode=0`.

## [1.2.6] - 2026-12-06

### Fixed

- `scripts/fix-dolphin-statusbar.sh` works on Dolphin 26.08.3: it stopped
  silently after making its patch, and could not add the patch to a spec
  file that has none of its own. Its work folder no longer depends on
  `/tmp/opencode` existing, and a failed `dnf` step shows its output.
- Login screen: the patched greeter is built from Plasma Login Manager
  6.8.4 (was 6.8.3).

## [1.2.5] - 2026-12-01

### Fixed

- Taskbar window previews, measured against Windows 11 at 100%: the
  hovered card is lit right up to the popup's edge and rounded corners
  instead of a box inside the popup with a ring of popup background
  around it; the highlight is subtler (4% instead of 10%); every
  thumbnail has 9 px around it on all sides; the thumbnail starts 38 px
  below the popup's edge.
- Installer: a git checkout sitting on a release tag but with local
  changes to the applets installed the release's prebuilt plugins
  instead of building the changes.

## [1.2.4] - 2026-11-26

### Fixed

- Icons: the panel's Wi-Fi icon now uses the same drawing as the Wi-Fi
  list, one per signal level. While not connected it is the list's unlit
  icon; 1.2.3's version (faint arcs, bright dot) is gone.

## [1.2.3] - 2026-11-26

### Fixed

- Icons: the panel's Wi-Fi icon while not connected was a dark,
  differently drawn icon from another set. It is now our Wi-Fi drawing
  with the arcs unlit.

## [1.2.2] - 2026-11-25

### Fixed

- Icons: a Bluetooth tethering connection in the Wi-Fi list showed
  Breeze's thin-arc icon; it now has our own, matching the other rows.
- The splash screen showed at login despite the theme turning it off.
  Applying a global theme always re-enables it, so the installer now
  switches the splash engine off afterwards.
- Login screen: the patched greeter is built from Plasma Login Manager
  6.8.3 (was 6.8.2).

## [1.2.1] - 2026-11-23

### Fixed

- Debian and Ubuntu: the System Tray and taskbar plugins were installed
  to `/usr/lib64/qt6/plugins`, a folder Plasma does not read there, so
  they did not load (#26). The installer, uninstaller and health checks
  now ask Qt for its plugin folder (`/usr/lib/<arch>-linux-gnu/qt6/plugins`
  on Debian), with Plasma's own applet folder as the fallback.

## [1.2.0] - 2026-11-18

### Added

- Settings backups (#7): `./install.sh` saves the Plasma settings it may
  change before every run; `./uninstall.sh --list-backups` and
  `--restore [ID]` put them back, and `./uninstall.sh all` offers the
  settings from before Windows Modern. A restore saves the current state
  first, so it can be undone.
- README: which Plasma version each part needs (developed on 6.8; most
  parts run on 6.6 or 6.7), and `docs/UPSTREAM.md`: where each forked
  component comes from, what we changed, how to sync with upstream (#9).
- README screenshots retaken on Plasma 6.8 after a fresh install (dark
  and light), with new ones of the window previews and the calendar.
- Clock flyout: clicking the calendar's "Month Year" title zooms out to
  the months of the year, and again to a decade of years, as on
  Windows 11; picking one zooms back in. The arrows and the mouse wheel
  page by month, year or decade. Like Windows, the flyout always opens
  on today's month.
- Clock flyout: clicking a date picks it (an accent ring, as on Windows 11)
  and lists that day's events under the calendar: public holidays out of
  the box (your locale's region; the Holidays plugin is now on by
  default) and your KDE calendars if you enable them in the clock's
  settings, like Windows 10's agenda. Day cells are circles in every
  state (hover, press, picked, today), as are the month and year tiles,
  and picking a day with up to one event does not move the calendar.
- Optional Windows 11 taskbar Search box and Task View button
  (`org.kde.windowsmodern.search`, `org.kde.windowsmodern.taskview`).
  The search box opens the Start menu ready to type, like the Windows
  key (a "Search icon only" setting turns it into an icon, as on
  Windows); Task View opens KWin's Overview, like Win+Tab. They are installed with
  the other applets (`./install.sh taskbarbuttons`) but not put on the panel:
  add them from Add Widgets.
- `./install.sh transparency off|on`, Windows' "Transparency effects"
  switch: off makes Dolphin and other Kvantum apps solid and turns off
  KWin's blur, so Plasma's popups use the theme's solid variant (#10).
  The choice survives reinstalling the theme; "on" restores your previous
  blur setting.

### Changed

- New installs pin the file manager, the browser and Discover to the
  taskbar, like Windows 11's File Explorer, Edge and Store; the taskbar
  used to start with no pinned apps at all.
- Clock flyout: today's circle uses your accent colour (System Settings →
  Colors) with black or white text, whichever reads better (black on
  Windows' light blue in dark mode, as on Windows).
- Taskbar: a hovered app's icon is no longer lightened; the hover tile
  alone shows it, as on Windows 11.
- Taskbar window preview: the preview under the pointer lights up as a
  whole card, title included, as on Windows 11, instead of a box around
  the thumbnail only. Each card takes its window's shape (one height, up
  to 16:9 wide), so a narrow window's preview is no longer letterboxed in
  a wide card, and the highlight has the same padding on all four sides
  (the title and thumbnail used to touch its edges).
- Start button: hovering it (and while the Start menu is open) shows the
  taskbar's hover tile, and the logo is no longer lightened, as on
  Windows 11.

### Fixed

- `./install.sh systray` now also replaces the stock system tray in
  panels you already have (made while the build failed, or before Windows
  Modern); before, a later successful install changed nothing on screen.
  The tray keeps its place and settings (#4).
- Uninstall no longer reports the tray or taskbar as removed when a step
  that needs root failed (for example a cancelled password dialog).
- Start menu: the first pinned app no longer looks selected every time
  the menu opens; nothing is highlighted until you hover or use the arrow
  keys, as on Windows.
- Screen readers: the Start menu's "All apps" and "Back" are buttons
  (they were plain labels and could not be pressed), and calendar days
  can be picked through accessibility, like the month and year tiles.
- Panel layout: on a new install the Show desktop sliver sat between the
  tray and the clock instead of at the screen's right edge.
- The lock screen now uses the theme's wallpaper on a new install; it
  kept the distribution's default picture (only the desktop wallpaper was
  set). Uninstalling the themes resets it.
- Firefox window buttons (`app-decorations/firefox`): invisible with a
  light Firefox theme (white glyphs on a light title bar). Light themes get
  black glyphs; the close button keeps a white cross on red, and the
  restore icon no longer has a filled square (PR #3).
- Plasma style: with an adaptive or translucent panel (Plasma's default),
  the taskbar had no background of its own, only the wallpaper with a
  slight tint: both panel-background files had been invalid XML since
  June (a duplicated attribute on the shadow pieces). They load again; in
  light mode the translucent panel was hard-coded dark grey and now uses
  the light colour scheme. Opaque panels were not affected.
- Clock flyout: the large clock's seconds did not tick (it showed :00 and
  changed once a minute); a picked date was invisible in dark mode; event
  dots appeared only if events were already loaded, and their tooltip was
  empty.
- Taskbar: hovering an open but inactive app showed the blue "active"
  bar, so it looked active; hovering a pinned app showed no tile. Each
  state now has its own hover (tile plus its own bar), as on Windows 11,
  and the bars sit inside the tile with a small gap.
- Taskbar on a top, left or right panel: bars sat on the wrong edge or on
  the tile's border, and the active app had no bar on a top panel. Those
  frames are now generated from the bottom ones
  (`scripts/theme/tasks-frames.py`); `verify-all.sh` checks they match.
- Text in Plasma had blue and orange fringes, most visible on dim text
  such as a search field's "Search..." placeholder. Fedora's KDE edition
  turns on RGB sub-pixel smoothing, and Qt Quick's text renderer does its
  own regardless of fontconfig. `./install.sh fonts` now sets greyscale
  smoothing, as Windows 11's UI uses (fontconfig, and
  `QSG_DISTANCEFIELD_ANTIALIASING=gray` for the Plasma session), unless you
  chose a sub-pixel layout; `./uninstall.sh fonts` removes both.
- Plasma style, dark: list hover and selection, text fields, scrollbar
  handles, frames, separators and keyboard-focus highlights were invisible
  (#24). 191 shapes in 10 files painted the dark background's own colour
  (#2C2C2C) where the light variant follows the colour scheme; they follow
  it in dark too now.
- Plasma style: hovering a text field drew a light-blue line along its
  bottom and darkened it. Like Windows 11, hover now only tints the field
  slightly; the accent line belongs to the focused field.
- Lock screen: Enter sometimes did nothing, leaving the typed password in
  the field. The field was shown whenever something was typed, but Enter
  was only accepted after the mouse had woken the screen and while the
  pointer stayed on it, and for 3 s after a wrong password. Enter now works
  whenever the field is shown; typing wakes the screen like the mouse; a
  wrong password is cleared and PAM asked again at once; and the password
  check is retried every second, since kscreenlocker drops the first
  requests while its PAM worker starts ("Worker not ready yet"), as stock
  Plasma does. "Unlocking failed" is announced to screen readers.
- A panel created without the custom applets (e.g. a KDE Store install,
  which cannot ship the C++ tray) got no system tray at all: the layout's
  "fall back to the stock widget" checks never fired, because
  `addWidget()` returns an error placeholder instead of nothing. The
  fallback is now chosen up front from the installed widgets (PR #22).
- Taskbar: hovering an app took keyboard focus from the window you were
  typing in (#14). Its window preview was a plain Wayland window, so KWin
  activated it; it now tells KWin it is a tooltip that takes no focus, as
  Plasma's own tooltips do. Hovering also no longer moves QML focus unless
  you navigate the taskbar with the keyboard. Tested live
  (`tests/icontasks/e2e.py focus`: KWin's active window and typed text).
- Win+1…9 (open the Nth taskbar app), Ctrl+Win+PgUp/PgDn and
  Ctrl+Shift+Win+PgUp/PgDn did nothing on Plasma 6.8, which moved them
  from plasmashell into the task manager; the fork now registers them as
  stock 6.8 does. Needs `kglobalaccel` development files to build.
- Taskbar tooltips: Chrome/Chromium's logo covered every window preview
  once a tab had played audio (an idle media player with an empty title
  matched every window). From the lofcz fork.
- Start button: the logo follows the taskbar icons' size, so it no longer
  looks too small on panels between 36 and 47 px (PR #20 raised it).
- The applets' root install step gets its paths as arguments, so a
  quote, `$` or backtick in the checkout path cannot change what runs as
  root (from PR #1).
- `./install.sh` said "Done." when the System Tray or Icon Tasks build
  failed; it now lists the failed components and exits non-zero.
- Debian/Ubuntu build dependencies named packages that do not exist
  (`plasma-activities-dev`, `libdbusmenu-qt6-dev`); they are
  `libplasmaactivities-dev` and `libplasmaactivitiesstats-dev` (from the
  michael-ruta fork). The unused `systemtray/install.sh` is gone.
- Taskbar on a top or side panel: hovered, focused and attention task
  buttons had no background fill. `tasks.svg` named the xlink namespace
  `ns3`, which Qt's SVG renderer ignores (found through PR #23).
- Boot greeter: `./install.sh greeter` failed with a CMake error after a
  clone without `--recursive` or GitHub's "Download ZIP" (#15): the login
  manager submodule was empty. A git checkout now fetches it, anything else
  explains what to download; a stale submodule is reported. The release
  bundle now includes the login manager source, so it can build the
  greeter.
- After a restart, Alt+Tab could fall back to Breeze: an interrupted
  `tests/windowswitcher/e2e.py` left a test copy of the switcher selected,
  and its cleanup removed the copy. The test now restores the real
  switcher in that case, and `verify-all.sh --installed` warns when the
  installed Windows Modern switcher is not the one KWin uses.

## [1.1.2] - 2026-11-12

### Changed

- Tray flyout: the hidden tray icons above Quick Settings are drawn as
  plain launchers (centered icon over its name, a background only on
  hover), so they no longer look like the Quick Settings toggles below.

### Fixed

- No splash screen at login, as the global themes intend: they set the
  splash theme to "none", which Plasma does not know; it is "None".
- Tray flyout: two-line names (e.g. "Display Configuration") spilled
  below the card's hover background; icon size and margins now fit two
  lines. The pages' Back button has an accessible name.
- Log out (Start menu, or anywhere else) did nothing: the lock screen's
  shell overlay symlinked Plasma's logout screen, which Plasma now refuses
  to load from outside the package. The overlay copies it instead, and
  `verify-all.sh --installed` checks the copy is current.
- Login screen: showed Breeze icons, as the greeter's user cannot read the
  icon pack in your home. `install-greeter-live.sh` now installs the pack
  to `/usr/share/icons` and sets it as the greeter's icon theme; the
  greeter uninstall removes both. It also gives the greeter the Windows
  Modern Dark colors (it had Plasma's light default, so the wallpaper
  showed its light picture under a dark desktop); uninstall puts the
  greeter's original settings back. Neither script stops `plasmalogin` any
  more (that would end the running session).

## [1.1.1] - 2026-11-12

### Added

- KDE Store: the color schemes, icons, window decorations and Plasma styles
  (dark and light), the clock, Show desktop and Alt+Tab are now their own
  store items, and the global themes depend on them. Installing a global
  theme from Discover now also installs its look, the Win10OS cursors and
  the Start menu, clock, Show desktop and Alt+Tab widgets (the tray,
  taskbar and the rest still come from `./install.sh`).
- `scripts/store/`: publishing to the KDE Store from the command line
  (`store-publish.py`, driving a Firefox with its own profile, since the
  store has no upload API), clean listing screenshots taken on a temporary
  virtual desktop (`capture.py`), and the global themes' dependencies
  written from the product list (`set-dependencies.py`).

### Fixed

- The color schemes zip unpacked into `color-schemes/color-schemes/` when
  installed from the store, where Plasma does not look: its `.colors` files
  now sit at the top of the zip.

## [1.1.0] - 2026-11-11

### Added

- Quick Settings footer, as in Windows 11: battery level on the left
  (laptops; opens the battery page) and a Settings gear on the right
  (right-click for display, sound, network, power and notification
  settings).
- Prebuilt System Tray and Icon Tasks plugins: CI builds them for each
  supported Fedora and attaches them to releases, keyed by distro, Plasma
  and Qt version. Installing from a release checkout downloads the
  matching build (checksum-verified) and skips the compiler and -devel
  packages; any other checkout, or a system without a match, builds from
  source as before.
- Snap Layouts, as in Windows 11: drag a window towards the top edge, and
  a bar with six layouts (50/50, 66/33, thirds, half + quarters, four
  quarters, 25/50/25) appears at the top centre; hovering a cell outlines
  the target area, dropping snaps the window there (KWin script, with
  `./install.sh shortcuts`).
- `./install.sh shortcuts`: Windows keyboard shortcuts. Win+Up/Down
  maximize, restore, minimize and snap to quarters as on Windows 11 (new
  KWin script), Win+Tab opens Task View, Win+R Run, Win+A Quick Settings,
  Win+N notifications, Win+M / Win+Home minimize all / others, Win+PrtSc
  saves a full screenshot silently, Alt+PrtSc captures the active window.
  Previous keys are backed up; `./uninstall.sh shortcuts` restores them.
- `./install.sh apps`: Haruna (default video player), KWrite, Mission
  Center (Flathub, per user) on Ctrl+Shift+Esc, and Snipping Tool
  behaviour for Spectacle (capture on release, copy, save), and an Up
  button in Dolphin's toolbar as in File Explorer.
- `./install.sh fonts`: Cascadia Mono (Windows 11's monospace font) as the
  fixed-width font, and, when Segoe UI is not installed, Microsoft's open
  Selawik standing in for it (downloaded, checksum-pinned, aliased so
  "Segoe UI" resolves to it). Fonts change only if still distro defaults.
- `./install.sh deps`: Kvantum, Flatpak and the C++ applets' build
  dependencies, so "Everything" works on a fresh machine.
- "Everything" now also installs dependencies, shortcuts and apps.
- `tests/shortcuts/e2e.py` presses every new shortcut in the live session
  and checks the result.
- **Windows 11-style Alt+Tab switcher** (`./install.sh alttab`, included in
  `all`): aspect-correct previews in centered rows, icon + title headers,
  close on hover, rounded focus ring, keyboard navigation across rows. Both
  global themes select it. Comes with a mock-KWin preview tool, QML tests,
  and an end-to-end test that drives a real Alt+Tab in the running KWin.
- `PRODUCT.md`: the product brief — vision, scope, and what is deliberately
  left out.
- CI (GitHub Actions): the repository health check plus a build-and-link check
  of both C++ applets against Fedora's Plasma.
- `scripts/ci-build.sh`, `CONTRIBUTING.md`, `.editorconfig`, `.shellcheckrc`.

### Changed

- Tray flyout: Bluetooth and Brightness & Color (already in Quick
  Settings below), Weather, Vaults and the X11 video bridge no longer sit
  behind the chevron. Pin one, set it to "Always hidden", or let it need
  attention and it shows again. The card grid fits without scrolling.
- Taskbar: no speaker badge on the icons of apps playing audio, as on
  Windows (mute from the tray's volume page). The option stays in the
  taskbar's settings.
- Cursor: the Win10OS cursors (GPL-3.0, Windows 10 style), fetched from
  upstream at a pinned commit by `./install.sh themes` / `lookfeel` when
  not already installed, replace Breeze Light in both global themes.
- "Everything" turns off KWin's Show Desktop effect that slides all windows
  to the screen corners (Windows doesn't), unless you set it yourself.
- Volume, brightness and keyboard-layout pop-ups appear bottom-centre just
  above the taskbar, as on Windows 11, instead of two-thirds down the
  screen (KWin script, installed with `./install.sh shortcuts`).
- Tooltips wait half a second before appearing, like Windows, instead of
  flashing up under every button the pointer crosses.
- Dark theme: selected items in file lists and sidebars (Dolphin, System
  Settings, file dialogs) are a light accent tint with white text, as in
  Windows 11 Explorer, instead of a solid light-blue bar whose white text
  was hard to read.
- Keyboard layouts are labelled by language in the tray, as on Windows
  (`ENG`, `CES`, `DEU` instead of `us`, `cz`, `de`), from XKB's own data so
  every language works. `./install.sh layout` sets it; your own labels are
  kept, and two layouts of one language keep their codes.
  The label uses the clock's text size (the stock widget scaled it to
  the icon cell, larger than the clock on a 48 px panel).
- System tray: the last icons before the clock are always input language,
  network, volume, battery, in that order, as on Windows 11. Other icons
  (apps, Bluetooth, clipboard...) come before them.
- System tray: like Windows 11, only input language, network, volume,
  battery, notifications and the camera-in-use indicator show by default.
  Everything else (apps, Bluetooth, clipboard, brightness...) waits behind
  the chevron until it needs attention or you pin it ("Always shown" in
  the tray settings).
- The Icon Tasks applet is no longer packaged for the KDE Store; like the
  System Tray it is a compiled plugin and ships only in the GitHub bundle.
- The global themes no longer reference Plasma 5's Breeze window and desktop
  switchers, which Plasma 6 no longer ships.
- `verify-all.sh` checks both theme variants, all five applets, layout drift,
  metadata, and shell scripts. `--installed` adds checks of the installed C++
  plugins; Icon Tasks has a new `verify.sh`.
- The System Tray `metadata.json` now declares its `KPlugin.Id`.

### Fixed

- Start menu search: results appearing under a resting pointer took the
  selection, so Enter ran whatever was under the mouse instead of the best
  match. The pointer now selects a result only once it actually moves.
  Result rows are also exposed to screen readers (name, selected).
- Quick Settings flyout: scrolling over the overflow cards (e.g. with a
  touchpad over "Brightness & Color") changed the brightness or volume.
  The wheel now scrolls the card grid and never reaches the applet's icon.
- "Recent Files" in Dolphin's Places panel drew a dark-gray line-art
  document that clashed with the yellow folder icons around it. The pack's
  `document-open-recent` is now a full-colour white document with a blue
  clock badge, in the style of the rest of the Places icons (the actions
  and places variants are identical, since Qt resolves the name to
  `actions/` first).
- Dolphin's status bar: the capacity bar and the "228 GiB free" text were
  squashed to a sliver with our Kvantum style (upstream bug 483172 —
  negative margins in `StatusBarSpaceInfo`). Fedora's dolphin is now
  locally rebuilt with the upstream fix (`scripts/fix-dolphin-statusbar.sh`,
  release tag `.wm1`); the next `dnf upgrade` replaces it — from Dolphin
  26.12 the stock package contains the fix, so nothing needs re-running.
- Installer conditions written as `cmd | grep -q` could come out false
  under `pipefail` when `cmd` printed a lot (`commit-icons.sh` skipped
  re-enabling tracking of the icon pack); all now read the output first.
- System tray: network, volume and (on laptops) battery always show, as on
  Windows. The battery disappeared behind the chevron when the laptop was
  full and on the charger, because Plasma marks it passive then.
- Login screen: builds and runs again on Plasma 6.8. Plasma Login Manager
  is pinned to 6.8.2 (the 6.6 build needed a libPlasmaQuick that Plasma
  6.8 no longer ships), the patch is rebased, and the theme follows 6.8's
  greeter interface (event filter, session selection, security-key
  messages). `--test` now loads your own copy of the theme.
- Login screen: live network and battery icons (the network icon was
  fixed), the date in your language, and the inert accessibility button
  is now an on-screen keyboard toggle, shown when one is available.
- Greeter uninstall could put back an outdated login greeter: it restored
  the `.orig` backup even when a package update had already replaced the
  patched greeter, and even when the backup needed libraries a Plasma
  update had removed (it would no longer start). It now does nothing when
  the greeter is the distro's own file, never restores a backup that
  doesn't link, and the installer refreshes the backup after updates.
- Lock screen: the network, volume and battery icons show the real state
  (signal strength, mute and level, charge and charging) instead of fixed
  "full" icons; the battery icon hides on machines without one.
- Lock screen: the date follows your language ("středa 11. listopadu"),
  the time is centred over it, and media controls appear again (a wrong
  config name had switched them off for good).
- Dark theme: the mouse cursor theme it set did not exist, so the cursor
  fell back (for GTK apps too). Both themes now use an installed cursor
  theme (now Win10OS, see Changed).
- `./install.sh themes` run on its own now applies the dark Plasma theme;
  it asked for a theme named `Windows-modern`, which does not exist.
- Clock: time and date now share the normal UI font size, as on Windows
  (the time used to grow with the panel and the date was shrunk to 65 %),
  and the date shows the full year (`11.11.2026`). The clock cell now
  sizes to its text; a longer date used to overflow a square cell. The
  "Compact padding" setting is gone with the old sizing.
- Switches: no more white (dark theme) or black (light theme) rim on the
  left of a switched-on switch. The off state now looks like Windows 11
  (grey outline, grey knob). Both SVGs are generated by
  `scripts/gen-switch-svg.py` and checked by `tests/theme/check-switch.py`.
- Show Desktop: the second click restores the windows again. It now uses
  KWin's show-desktop mode (the same state as Win+D) instead of minimizing
  windows one by one, which lost track of them mid-way.
- Start menu: each keystroke in the search field ran the search twice (a
  duplicate change signal) and logged a warning.
- Start menu: the Start button is exposed to screen readers and other
  accessibility tools (it was missing from the accessibility tree).
- Installing a C++ applet no longer stops Plasma Shell before asking for
  the password; cancelling the prompt used to leave the desktop without a
  shell. The plugin is installed as a new file, so the running shell is not
  disturbed, and any later failure restarts the shell.
- The C++ applets no longer set `KPlugin.Id` in their embedded metadata
  (KF6 derives it from the file name and warns about an explicit one).
- Icon Tasks: the task right-click handler matches upstream Plasma 6.8
  (no exclusive-grab gesture policy).
- Installing several applets at once (`./install.sh applets` or `all`) no
  longer leaves the desktop without Plasma Shell: the C++ applet installers
  stop it, and the final restart now also starts a stopped shell.
- System tray: the Quick Settings flyout fits its content instead of
  showing an empty band above the toggles, and the hidden-icon tiles line
  up with the toggles.
- Digital Clock: the flyout's date line uses the locale's own long date
  without the year ("středa 11. listopadu", not "středa, listopadu 11").
- Icon Tasks: the window-preview tooltip no longer logs layout warnings
  every time it opens.
- KWin settings applied by the installer (Alt+Tab switcher, border size,
  per-monitor Alt+Tab) now take effect immediately. The reload request was
  sent as a D-Bus signal, which KWin ignores, so they only applied after
  logging out.
- **Icon Tasks builds and loads on Plasma 6.8.** libplasma 6.8 dropped
  `PlasmaQuick::SharedQmlEngine` and bumped its sonames; the tooltip now loads
  its default content with a plain `QQmlComponent`.
- Uninstalling Icon Tasks no longer deletes the distro's stock icons-only task
  manager. Installing moves it aside to `/var/lib/windows-modern/backup/` and
  uninstalling restores it.
- System Tray: no crash when a plugin is unregistered twice, no duplicate or
  leaked tray entries when a status-notifier service registers twice, no
  dangling pointer when a tray icon disappears while its menu is being fetched,
  and themed tray icons no longer revert after an icon-theme-path change.
- Icon Tasks: no crash while the tooltip is still loading, and hovering no
  longer creates a tooltip window just to hide it.
- Digital Clock: time-zone offsets such as −7:30 now read "7:30 earlier"
  instead of "8:-30 earlier".
- Start Menu: right-clicking a search result always resolves the right app,
  even after the app list is re-sorted or apps are installed/removed, and app
  actions are triggered on the correct row.
- The session lock screen is built in a staging directory and swapped in
  atomically; a failed install can no longer leave a broken shell overlay.
  Old overlay backups are capped at two.
- The release bundle now contains `scripts/` (installing from a downloaded
  release previously failed immediately) and is built from the committed tree,
  so local build output is never shipped.
- Stale artifacts in `dist/` are no longer uploaded with a new release, and
  `package.sh` fails if component versions disagree with the release version.
- The panel layout scripts no longer contain a dead "fallback" that re-added
  the same task-manager ID.
- `verify-all.sh` now exits non-zero when a check fails (it previously always
  passed, so the release gate never fired).

### Security

- The boot greeter is no longer built as root: `install-greeter-live.sh`
  builds as the invoking user and only copies the finished binary into `/usr`.
  It refuses to overwrite a greeter binary that carries file capabilities and
  keeps its SELinux label.
- `install-greeter.sh` stashes local changes in the PLM submodule instead of
  running `git reset --hard`.
- `update-plm.sh` only accepts upstream release branches and tags, refuses to
  run on a dirty submodule, prints the resolved commit, and always reverts its
  patches.
- The System Tray installer no longer runs root scripts from `/tmp`.

## [1.0.0]

Initial release.
