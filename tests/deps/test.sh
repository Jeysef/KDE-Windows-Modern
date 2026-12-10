#!/bin/bash
# install-deps.sh picks the right packages for each package manager
# (openSUSE from #37, @Josephcz). Fakes `command -v` and install_packages:
# nothing is installed. WM_TEST_PM lists the package managers present.
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
cp "$repo/scripts/install-deps.sh" "$tmp/install-deps.sh"
cat > "$tmp/install-lib.sh" <<'EOF'
set -euo pipefail
command() {
    if [[ "$1" == -v ]]; then
        [[ " $WM_TEST_PM " == *" $2 "* ]]
    else
        builtin command "$@"
    fi
}
info() { :; }
warn() { printf '%s\n' "$*" >&2; }
prebuilt_available() { [[ "${WM_TEST_PREBUILT:-0}" == 1 ]]; }
install_packages() { printf '%s\n' "$@"; }
EOF
run_deps() {
    WM_TEST_PM="$1" WM_TEST_PREBUILT="${2:-0}" bash "$tmp/install-deps.sh"
}
assert_pkg() { grep -Fxq -- "$2" <<< "$1"; }
opensuse="$(run_deps zypper)"
assert_pkg "$opensuse" kvantum-qt6
assert_pkg "$opensuse" flatpak
assert_pkg "$opensuse" kvantum-manager
assert_pkg "$opensuse" gcc
assert_pkg "$opensuse" gcc-c++
assert_pkg "$opensuse" make
assert_pkg "$opensuse" cmake
assert_pkg "$opensuse" ninja
assert_pkg "$opensuse" kf6-extra-cmake-modules
assert_pkg "$opensuse" qt6-base-devel
assert_pkg "$opensuse" qt6-declarative-devel
assert_pkg "$opensuse" qt6-quickcontrols2-devel
assert_pkg "$opensuse" kf6-kpackage-devel
assert_pkg "$opensuse" kf6-kconfig-devel
assert_pkg "$opensuse" kf6-ki18n-devel
assert_pkg "$opensuse" kf6-kcoreaddons-devel
assert_pkg "$opensuse" kf6-kwindowsystem-devel
assert_pkg "$opensuse" kf6-kio-devel
assert_pkg "$opensuse" kf6-kiconthemes-devel
assert_pkg "$opensuse" kf6-kitemmodels-devel
assert_pkg "$opensuse" kf6-kservice-devel
assert_pkg "$opensuse" kf6-kxmlgui-devel
assert_pkg "$opensuse" kf6-kglobalaccel-devel
assert_pkg "$opensuse" kf6-kjobwidgets-devel
assert_pkg "$opensuse" kf6-kcmutils-devel
assert_pkg "$opensuse" kf6-knotifications-devel
assert_pkg "$opensuse" libplasma6-devel
assert_pkg "$opensuse" plasma6-workspace-devel
assert_pkg "$opensuse" plasma6-activities-devel
assert_pkg "$opensuse" plasma6-activities-stats-devel
assert_pkg "$opensuse" libksysguard6-devel
assert_pkg "$(run_deps dnf)" qt6-qtbase-devel
assert_pkg "$(run_deps apt-get)" qt6-base-dev
assert_pkg "$(run_deps pacman)" qt6-base
[[ "$(run_deps zypper 1)" == $'kvantum-qt6\nflatpak\nkvantum-manager' ]]
[[ "$(run_deps dnf 1)" == $'kvantum\nflatpak' ]]
[[ "$(run_deps apt-get 1)" == $'qt6-style-kvantum\nflatpak' ]]
[[ "$(run_deps pacman 1)" == $'kvantum\nflatpak' ]]
# openSUSE with dnf installed too: still openSUSE's package names.
[[ "$(run_deps "dnf zypper" 1)" == $'kvantum-qt6\nflatpak\nkvantum-manager' ]]
echo "Dependency selection tests passed."
