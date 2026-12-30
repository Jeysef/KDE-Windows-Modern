# AGENTS.md

This codebase is yours: what it's for and how it's built are your call, and
you'll keep building on it.

- **Scope** — before adding or proposing a feature, read
  [`PRODUCT.md`](PRODUCT.md): vision, what's in, and what is deliberately left out.
- **Checks and conventions** — [`CONTRIBUTING.md`](CONTRIBUTING.md).
  `./verify-all.sh` must pass before every commit.

## Done means seen working on the desktop

Static checks and headless tests are not proof for anything KWin or Plasma
loads. See it work in a live Plasma, on the **hidden desktop**, so the person
at the machine can keep working:

- `tests/live.sh` runs every live suite in about 80 s;
  `tests/e2e/hidden.sh COMMAND` runs anything on a hidden desktop with this
  repository's code. Take pictures with `tests/e2e/session.py:screenshot` and
  look at them. Extend the scenarios in `tests/*/e2e.py` rather than writing
  one-off scripts.
- Do not drive the real desktop (`WM_REAL_DESKTOP=1`) unless the check needs
  it (two screens, their own panel), and ask first: it takes their mouse.
- Find UI by accessible name (`tests/e2e/a11y.py`), never by guessed
  coordinates: tray icons move as icons appear and hide. Use the AT-SPI
  *showing* state for popups — closed popups keep their old extents.
- README screenshots come from the demo session in `scripts/demo/`
  (`docs/RELEASE.md`, 1a), never from the real desktop. Keep helper
  scripts that produce committed artefacts in the repo, not in /tmp.
- Read `journalctl --user -b --since …` for QML errors from `kwin_wayland`
  and `plasmashell`.
- Use `pkexec` for anything that needs root. Never build as root.

## Writing on GitHub

Issues, comments and reviews go out under the maintainer's account, but they
are not the maintainer's words:

- **Say who wrote it.** End every comment with "Written by Claude Opus" (or
  whichever model you are), so mistakes are not blamed on the maintainer.
- **Write like a person, briefly.** A few plain sentences: what was wrong,
  what to do now, what is still open. No bold lead-ins, no headed sections,
  no bullet list where a sentence does, no tour of the internals unless they
  asked. Never imitate the maintainer or speak of their feelings.

## Traps

- **KWin caches compiled QML by file path for the whole session.**
  Reinstalling a switcher, effect or script at the same path changes nothing
  until logout. Test the current code with `tests/windowswitcher/e2e.py`,
  which installs under a fresh ID.
- **`dbus-send` defaults to sending a signal**, which KWin ignores. Reload
  KWin through `kwin_reconfigure` in `scripts/install-lib.sh`
  (`--type=method_call`).
- **QML name shadowing across components**: inside a delegate, `foo: foo`
  binds to the object's own `foo` property, not an outer `id: foo`. Give ids
  names that no property uses.
- **Hover over interactive children**: a `MouseArea`'s `containsMouse`
  drops when the pointer moves onto a child `MouseArea` stacked above it, so
  anything bound to it flickers. Track hover with a `HoverHandler`, and test
  hover in the live session; QtTest's synthetic hover hides the flicker.
- **Plasma's scripting API can crash plasmashell**: `evaluateScript`
  reading panel properties segfaults when a panel has no view (its screen
  is disconnected). Read `~/.config/plasma-org.kde.plasma.desktop-appletsrc`
  and `plasmashellrc` instead.
- **Sizes that follow content must not depend on geometry-driven
  visibility**: a view whose height tracks its content, with a scrollbar
  shown "when needed", loops (scrollbar → width → cell size → height).
  Decide such things from counts.
- **The Start button's "Shut down" is a split button**: its left part
  shuts down immediately; only the right-hand chevron opens the menu. Never
  click the left part in a test.
- **The hidden desktop shares the system bus and sound**: do not toggle Wi-Fi,
  Bluetooth or volume there. `hidden.sh` blocks KDE Connect, which would show
  up on the person's phone as a second PC; block similar services too.
- **A Plasma style that does not load is silently replaced by Breeze**, whole
  (KDE Frameworks 6.33 does that to one with only `metadata.desktop`). The
  colours stay close, so look at shapes: a square task button with its line
  on top, or a "+" on groups, is Breeze.
- **Native Qt menus close instantly under uinput input** (e.g. the
  taskbar's right-click menu); a real mouse works. Check those by hand.
- **`spectacle --output` rewrites the user's settings**: Spectacle stores
  every output path as its "last save location". Capture through
  `tests/e2e/session.py:screenshot`, which puts the old value back.
- **Shortcuts registered at runtime don't fire until marked present**:
  kglobalaccel's `setForeignShortcutKeys` stores keys for a new launcher
  (`app.desktop` / `_launch`) but the key does nothing until next login.
  Use `setShortcutKeys` with the SetPresent flag
  (`scripts/windows-shortcuts.py`).
- **dnf cancels a prepared system upgrade**: installing any package
  invalidates a pending `dnf system-upgrade`. Only call
  `install_packages` for packages that are really missing.
- **`cmd | grep -q` lies under `pipefail`** (all installer scripts set it):
  grep exits on the first match, a long-writing `cmd` gets SIGPIPE, and
  the condition comes out false. Use `grep -q pat <<< "$(cmd)"`.
- **Dolphin rewrites its toolbar file** (`dolphinui.rc`) and drops
  comments, so a marker comment cannot prove the file is ours. Record
  ownership in `~/.local/share/windows-modern/backup/`.
- **A plain QtQuick `Window` in a KWin script breaks scripting**: it never
  shows, and other scripts loaded afterwards silently do nothing. Use
  `PlasmaCore.Window` (it always draws the theme's popup frame: don't add
  a second one).
- **Removing a KWin script's package does not unload it**: call
  `org.kde.kwin.Scripting.unloadScript` too, or old and new copies run
  side by side. While iterating on QML scripts, install under fresh ids.
- **Dolphin before 26.12 has a squashed status bar**;
  `scripts/fix-dolphin-statusbar.sh` patches the rpm (release `.wm1`), and
  `dnf upgrade` silently replaces it. 26.12 has the fix.
- **A Plasma update restores the stock login screen**: the
  plasma-login-manager rpm overwrites our patched
  `/usr/libexec/plasma-login-greeter` (Breeze greeter at next boot). Run
  `scripts/update-plm.sh vX.Y.Z` for the new version, commit the submodule,
  then `scripts/install-greeter-live.sh` as root.
- **A global theme cannot turn the splash off**: `plasma-apply-lookandfeel`
  always writes `Engine=KSplashQML` and clears the user's `ksplashrc`;
  startplasma checks only `Engine`, and `Theme=None` falls back to Breeze's
  splash. `apply_lookandfeel` writes `Engine=none` afterwards.
- **`dnf autoremove` removes the user's own leftovers** (wine, mercurial,
  f44-backgrounds…): never run it after installing build deps; the dolphin
  build's `-devel` packages are meant to stay.
- **Headless renders use the software scene graph**: shader effects
  (`MultiEffect`) draw nothing there. Render inside the Wayland session to
  see the GPU path, and give shader-only visuals a software fallback.
- **Don't start the user's apps for a test, and never kill by name.**
  Dolphin (and most KDE apps) hand a new launch to the running instance,
  even under `dbus-run-session`: the test opened a tab in the user's
  Dolphin and `pkill -n dolphin` then closed the user's window. Apps
  started from an agent shell are also killed when the command ends; to
  give one back, use `systemd-run --user --collect <app>`. Test with
  `tests/e2e/testwindow.py` windows, and kill only PIDs you started.
- **Never test the lock screen by locking the session.** Run
  `tests/lockscreen/e2e.py` against a copy of the overlay with its own
  shell Id (`kscreenlocker_greet --testing --shell <id>` shows it in a
  window). It types wrong passwords only. Enter must be accepted whenever
  the password field is shown: the field's visibility and the accept
  guard once used different flags, and Enter was dropped silently.
- **The lock screen's shell overlay must not symlink `logout/`**: the logout
  screen resolves symlinks and refuses files outside the package ("Path
  traversal attempt detected"), so Log out silently does nothing.
  `install-sessionlock.sh` copies it; `verify-all.sh --installed` flags a
  copy that a Plasma update left stale.
- **QML compiled to C++ ties a plugin to one Qt minor version.** qmlcachegen's
  code calls `QQmlPrivate::AOT…` (`Qt_6.x_PRIVATE_API`), and since Qt 6.12
  so does `--only-bytecode`. Keep `QT_QML_NO_CACHEGEN` on in everything we
  compile; `scripts/ci-build.sh` fails on private symbols.
- **An "up to date" build can be broken**: after a Qt or Plasma update,
  make keeps objects built for the old one (packaged headers have older
  dates). Ask `scripts/binary-loads.sh`, not dates or commits.
- **Forks that reuse a stock plugin ID** (Icon Tasks) replace files owned by
  distro packages: move them to `/var/lib/windows-modern/backup/` and
  restore them on uninstall. A plasma-desktop update puts the stock
  `org.kde.plasma.icontasks` stub back, and it wins over our plugin
  (stock taskbar, hovered icons lightened) until the next boot, when
  `windows-modern-taskbar.service` moves it aside. Check `/proc/$(pgrep -x plasmashell)/maps`
  for which `.so` is loaded.
- **Read the reporter's whole log before answering an issue.** #41's log said
  "Built target" and then "Read-only file system"; the first answer blamed a
  hidden compiler error and called home-folder applets impossible. Try the
  claim first; for Bazzite with `tests/bazzite.sh`.
- **The live suites start from a home that is already set up**, so they miss
  installer bugs. After changing `install.sh` or `scripts/install-*.sh`, run
  `tests/bazzite.sh` (a real first install, about 3 minutes) and look at
  `desktop.png`.
