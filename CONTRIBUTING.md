# Contributing to Windows Modern

Thanks for helping. Before proposing a feature, read
[`PRODUCT.md`](PRODUCT.md): it says what belongs in the project and what is
deliberately left out.

This document covers how the repository is laid out, the
checks every change must pass, and the conventions the project follows.

## Repository layout

| Path | What lives there |
|------|------------------|
| `install.sh`, `uninstall.sh` | Entry points. Each component has its own `scripts/install-<name>.sh`. |
| `scripts/install-lib.sh` | Shared helpers (paths, logging, apply/restart). Every installer sources it. |
| `plasma/applets/` | Applets. `startmenu`, `showdesktop`, `digitalclock` and the optional `search` / `taskview` buttons are pure QML; `systemtray` and `icontasks` are C++ forks of upstream Plasma applets. |
| `plasma/look-and-feel/`, `plasma/desktoptheme/`, `aurorae/`, `Kvantum/`, `color-schemes/` | Theme assets, always in **dark and light** variants. |
| `plasma/layout-templates/` | The "Add Panel → Windows Modern Panel" template. |
| `plasma/windowswitcher/` | The Alt+Tab switcher (a KWin window-switcher layout). |
| `tests/` | Automated tests and preview tools that run without a Plasma session. |
| `plasma/shells/` | Session lock screen (installed as a shell overlay). |
| `third_party/plasma-login-manager/` | Git submodule for the boot greeter (pinned). |
| `docs/` | Style spec, architecture notes, decision records, release runbook. |

## Checks

Run these before opening a pull request. CI runs the same ones.

```bash
./verify-all.sh            # repository health check — must pass
./scripts/ci-build.sh      # builds both C++ applets and checks they link
```

`verify-all.sh` checks that every component exists in both variants, that the
layout scripts have not drifted apart, that every `metadata.json` parses and
applets declare `Id`/`Name`/`Version`/`License`, and runs `bash -n` and
[shellcheck](https://www.shellcheck.net) on every tracked script. Install
shellcheck locally (`dnf install ShellCheck`, `apt install shellcheck`,
`pacman -S shellcheck`) — without it the check is skipped locally but still
enforced in CI.

On a machine with the applets installed, `./verify-all.sh --installed`
additionally inspects the installed System Tray and Icon Tasks plugins.

Headless QML suites, and a preview of the Alt+Tab switcher without KWin:

```bash
tests/run-qml-tests.sh                       # every headless QML suite (tests/*/tst_*.qml)
tests/windowswitcher/preview.sh dark 7 x.png # render a screenshot
```

Live tests press real keys and click in a real Plasma session, on a **hidden
desktop**: a second KWin that draws to memory, with its own home and its own
mouse. You can keep working, and nothing needs to be installed first; it runs
this repository's code (build the C++ applets once with `scripts/build-applet.sh`,
otherwise the installed ones are used).

```bash
tests/live.sh                                # everything, about 80 seconds
tests/live.sh --out shots/ panel icontasks   # some suites, screenshots in shots/
tests/bazzite.sh                             # a first install on real Bazzite, in a container (13 GB image)
tests/e2e/hidden.sh tests/panel/e2e.py --out shots/ clock     # one scenario
tests/e2e/hidden.sh python3 your-script.py   # anything else (tests/e2e/ has the helpers)
WM_HIDDEN_KEEP=1 tests/e2e/hidden.sh …       # keep its home and log to look at
```

They need `python3-evdev`, `python3-gobject` and Pillow. The hidden desktop is
a fresh one (one 1920×1080 screen, a 48 px panel). To check your own desktop,
your panel size or two screens, set `WM_REAL_DESKTOP=1` and run the test
directly: it then takes over the mouse and keyboard through `/dev/uinput`.
`tests/windowswitcher/e2e.py --package DIR` tests other code, e.g. a
`git archive` of an older commit, to confirm that a test fails where it should.

For QML changes, also run `qmllint` (`/usr/lib64/qt6/bin/qmllint` on Fedora)
on the files you touched and don't add new warnings.

## Conventions

### Shell scripts

- `#!/bin/bash` + `set -euo pipefail`; component installers get this from
  `scripts/install-lib.sh`.
- Use the `info` / `warn` / `err` / `step` helpers from `install-lib.sh`.
- Quote every expansion. Guard `rm -rf` targets with `${var:?}` when a
  variable could ever be empty. Use `$HOME`, never a literal `~` in paths.
- **Never build as root.** Root is only for copying finished artifacts into
  `/usr`; use `pkexec bash -s <<EOF` (no temp files in `/tmp`).
- **Never delete files owned by a distro package.** Move them aside to
  `/var/lib/windows-modern/backup/` and restore them on uninstall — see the
  Icon Tasks fork, which reuses the stock `org.kde.plasma.icontasks` ID.
- Anything that replaces a user's config (e.g. the session-lock shell overlay)
  must be built in a staging location and swapped in at the end, so a failed
  run never leaves a half-built state behind.

### Themes

- Every visual change lands in **both** the dark and light variants.
- The panel layout is defined in three files: the layout template and the
  dark/light global-theme layout scripts. The dark and light copies are
  identical; the template differs only in creating one panel instead of
  replacing all panels. Keep the widget sections identical —
  `verify-all.sh` enforces it.

### C++ applets

- Both are forks of upstream plasma-desktop code. Keep local changes small and
  commented so they survive the next upstream rebase; see
  `docs/SYSTEMTRAY_DECISION.md` for why the tray is a C++ fork.
- The QML is compiled into the `.so`. Never install these applets as a
  KPackage (it produces the "dark rectangle" bug); build and install with
  `./install.sh systray` / `./install.sh icontasks`.
- After a Plasma upgrade, rebuild and run `./scripts/ci-build.sh` — a soname
  bump or removed API shows up there first.

### Plugin IDs

Plugin IDs in docs must match `metadata.json`. If you rename one, update
`metadata.json`, `CMakeLists.txt`, the applet's `dev.sh`/`verify.sh`, the
layout scripts, `uninstall.sh`, `README.md`, and `docs/STYLE.md` in the same
commit.

### Icon pack

`icons/windows-modern/` is marked `--skip-worktree`. Never stage icon changes
by hand; use:

```bash
COMMIT_MSG="feat(icons): describe your change" ./scripts/commit-icons.sh
```

## Commits and pull requests

- [Conventional Commits](https://www.conventionalcommits.org):
  `fix(systemtray): …`, `feat(install): …`, `docs: …`, `chore: …`.
- One logical change per commit; add an entry under **Unreleased** in
  `CHANGELOG.md` for anything user-visible.
- Describe how you tested: which checks you ran, and for UI changes which
  Plasma version and variant (dark/light) you tried, ideally with a screenshot.

## Releases

Maintainers follow [`docs/RELEASE.md`](docs/RELEASE.md). `scripts/release.sh`
refuses to publish unless `verify-all.sh` passes and every component version
matches the release version.

## License

By contributing you agree that your contributions are licensed under the
GNU GPL v3 (see [`LICENSE`](LICENSE)). Code forked from KDE keeps its original
SPDX headers.
