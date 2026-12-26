#!/usr/bin/env bash
# Build Ubuntu's kwin-style-aurorae 6.6.6 with KDE bug 516227 backported.
# No plugins or binary packages are installed by this script.
# Optional --install-build-deps authorizes interactive APT dependency installation.
set -Eeuo pipefail

BASE='6.6.6-0ubuntu0.1'
LOCAL_VERSION="${BASE}+local1"
SOURCE='aurorae'
PACKAGE='kwin-style-aurorae'
JOBS="${JOBS:-8}"
ROOT="${AURORAE_BUILD_ROOT:-$HOME/src/aurorae-fix}"
INSTALL_DEPS=0
WORK=''
trap 'rc=$?; printf "\nОшибка (код %s). Рабочий каталог: %s\n" "$rc" "${WORK:-ещё не создан}" >&2; exit "$rc"' ERR

case "${1:-}" in
    '') ;;
    --install-build-deps) INSTALL_DEPS=1 ;;
    --help|-h)
        echo "Usage: bash $0 [--install-build-deps]"
        echo "JOBS=8 and AURORAE_BUILD_ROOT=\$HOME/src/aurorae-fix can be overridden."
        exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
esac
(( $# <= 1 )) || { echo 'Too many arguments' >&2; exit 2; }
[[ "$JOBS" =~ ^[1-9][0-9]*$ ]] || { echo 'JOBS must be a positive integer' >&2; exit 2; }
[[ $EUID -ne 0 ]] || { echo 'Запускай скрипт без sudo.' >&2; exit 1; }

# Only build against the intended distribution; no cross-release .deb mixing.
# shellcheck disable=SC1091
source /etc/os-release
if [[ "${ID:-}" != ubuntu || "${VERSION_CODENAME:-}" != resolute ]]; then
    echo 'Нужна Ubuntu/Kubuntu 26.04 (resolute). Не запускай сборку на другой системе.' >&2
    exit 1
fi

ARCH="$(dpkg --print-architecture)"
installed="$(dpkg-query -W -f='${Version}' "$PACKAGE" 2>/dev/null || true)"
if [[ "$installed" != "$BASE" && "$installed" != "$LOCAL_VERSION" ]]; then
    printf 'Установленная версия: %s. Ожидалась %s; сборка остановлена.\n' "${installed:-не установлена}" "$BASE" >&2
    exit 1
fi

# APT must have an authenticated source index for precisely the Ubuntu release.
if ! source_index="$(apt-cache showsrc "$SOURCE" 2>/dev/null)" ||
   ! grep -Fxq "Version: $BASE" <<<"$source_index"; then
    cat >&2 <<'MESSAGE'
APT не видит исходный пакет нужной версии.
В официальном файле /etc/apt/sources.list.d/ubuntu.sources
добавь deb-src к Types: deb (получится Types: deb deb-src)
для репозиториев Ubuntu, затем выполни sudo apt update.
Повтори запуск скрипта. Если версия всё равно отсутствует, остановись.
Скрипт не изменял конфигурацию APT.
MESSAGE
    exit 1
fi

mkdir -p -- "$ROOT"
WORK="$(mktemp -d "$ROOT/build.XXXXXXXX")"
WORK="$(realpath -- "$WORK")"
cd -- "$WORK"
mkdir -p -- rollback

if (( INSTALL_DEPS )); then
    echo 'APT покажет список устанавливаемых инструментов и зависимостей сборки.'
    echo 'Проверь его перед подтверждением. Удаление пакетов запрещено.'
    sudo apt-get --no-remove install build-essential dpkg-dev fakeroot patch
    sudo apt-get --no-remove --only-source build-dep "$SOURCE=$BASE"
fi

for cmd in dpkg-buildpackage dpkg-source dpkg-checkbuilddeps patch; do
    command -v "$cmd" >/dev/null || {
        printf 'Нет %s. Запусти скрипт с --install-build-deps.\n' "$cmd" >&2
        exit 1
    }
done

printf '\n[1/6] Сохраняем оригинальный бинарный пакет для отката\n'
(
    cd -- rollback
    apt-get download "$PACKAGE=$BASE"
)
ORIGINAL="$WORK/rollback/${PACKAGE}_${BASE}_${ARCH}.deb"
[[ -f "$ORIGINAL" ]]
[[ "$(dpkg-deb -f "$ORIGINAL" Package)" == "$PACKAGE" ]]
[[ "$(dpkg-deb -f "$ORIGINAL" Version)" == "$BASE" ]]
[[ "$(dpkg-deb -f "$ORIGINAL" Architecture)" == "$ARCH" ]]

printf '\n[2/6] Получаем исходники строго указанной версии\n'
apt-get --only-source source "$SOURCE=$BASE"
SRC="$WORK/aurorae-6.6.6"
cd -- "$SRC"
[[ "$(dpkg-parsechangelog --show-field Source)" == "$SOURCE" ]]
[[ "$(dpkg-parsechangelog --show-field Version)" == "$BASE" ]]
[[ "$(cat debian/source/format)" == '3.0 (quilt)' ]] || {
    echo 'Неизвестный формат исходного пакета. Остановка.' >&2
    exit 1
}
dpkg-checkbuilddeps || {
    echo 'Не все зависимости сборки установлены. Запусти с --install-build-deps.' >&2
    exit 1
}

printf '\n[3/6] Проверяем и добавляем официальный патч KDE\n'
PATCH_NAME='local-kde-516227-visualize-checked-state.patch'
mkdir -p debian/patches
PATCH_PATH="debian/patches/$PATCH_NAME"
[[ ! -e "$PATCH_PATH" ]]
cat > "$PATCH_PATH" <<'PATCH'
Description: v2: Visualize checked state
Origin: upstream, https://invent.kde.org/plasma/aurorae/-/commit/955751185aa8d2f515c599c73d37c1cc47c398de
Bug: https://bugs.kde.org/show_bug.cgi?id=516227
Author: Vlad Zahorodnii <vlad.zahorodnii@kde.org>
Forwarded: not-needed
--- a/v2/decorationbutton.cpp
+++ b/v2/decorationbutton.cpp
@@ -26,7 +26,9 @@ DecorationButton::States DecorationButton::states() const
     if (isHovered() || isParentHovered()) {
         states |= State::Hovered;
     }
-    if (isPressed()) {
+    // The maximize button uses a different svg for the maximized state. In hindsight, we need
+    // a "checked" prefix to represent toggled buttons such as "on all desktops", etc.
+    if (isPressed() || (isChecked() && type() != KDecoration3::DecorationButtonType::Maximize)) {
         states |= State::Pressed;
     }
     if (!isEnabled()) {
@@ -250,6 +252,7 @@ SvgDecorationButton::SvgDecorationButton(KDecoration3::DecorationButtonType type
     connect(this, &KDecoration3::DecorationButton::pressedChanged, this, &SvgDecorationButton::updateFrame);
     connect(this, &KDecoration3::DecorationButton::hoveredChanged, this, &SvgDecorationButton::updateFrame);
     connect(this, &KDecoration3::DecorationButton::enabledChanged, this, &SvgDecorationButton::updateFrame);
+    connect(this, &KDecoration3::DecorationButton::checkedChanged, this, &SvgDecorationButton::updateFrame);
     connect(this, &DecorationButton::parentHoveredChanged, this, &SvgDecorationButton::updateFrame);
 }
 
PATCH
patch --dry-run --batch --forward --fuzz=0 -p1 < "$PATCH_PATH"
printf '\n%s\n' "$PATCH_NAME" >> debian/patches/series
dpkg-source --before-build .
grep -Fq 'if (isPressed() || (isChecked() && type() != KDecoration3::DecorationButtonType::Maximize))' v2/decorationbutton.cpp
grep -Fq 'connect(this, &KDecoration3::DecorationButton::checkedChanged, this, &SvgDecorationButton::updateFrame);' v2/decorationbutton.cpp

printf '\n[4/6] Обновляем локальную версию пакета\n'
DIST="$(dpkg-parsechangelog --show-field Distribution)"
CHANGELOG_TMP="$(mktemp debian/changelog.local.XXXXXXXX)"
{
    printf '%s (%s) %s; urgency=medium\n\n' "$SOURCE" "$LOCAL_VERSION" "$DIST"
    printf '  * Backport upstream commit 955751185aa8d2f515c599c73d37c1cc47c398de.\n'
    printf '  * Fix Aurorae v2 checked-state visualization (KDE bug 516227).\n\n'
    printf ' -- Local Builder <local@localhost>  %s\n\n' "$(date -R)"
    cat debian/changelog
} > "$CHANGELOG_TMP"
mv -- "$CHANGELOG_TMP" debian/changelog
[[ "$(dpkg-parsechangelog --show-field Version)" == "$LOCAL_VERSION" ]]

printf '\n[5/6] Компилируем штатным Debian/Ubuntu-сборщиком (JOBS=%s)\n' "$JOBS"
dpkg-buildpackage -b -us -uc -j"$JOBS" 2>&1 | tee "$WORK/build.log"

printf '\n[6/6] Проверяем полученный DEB и симулируем установку\n'
DEB="$WORK/${PACKAGE}_${LOCAL_VERSION}_${ARCH}.deb"
[[ -f "$DEB" ]]
[[ "$(dpkg-deb -f "$DEB" Package)" == "$PACKAGE" ]]
[[ "$(dpkg-deb -f "$DEB" Version)" == "$LOCAL_VERSION" ]]
[[ "$(dpkg-deb -f "$DEB" Architecture)" == "$ARCH" ]]
sha256sum -- "$DEB" "$ORIGINAL" | tee "$WORK/SHA256SUMS"
dpkg-deb -f "$DEB" Package Version Architecture Depends
if ! apt-get -s --no-remove install "$DEB" | tee "$WORK/install-simulation.log"; then
    printf 'Сборка выполнена, но симуляция APT не прошла. Не устанавливай пакет.\nКаталог: %s\n' "$WORK" >&2
    exit 1
fi

printf '\nСборка завершена. Рабочий каталог: %s\n' "$WORK"
printf 'УСТАНОВКА (вручную после проверки симуляции):\n  sudo apt install %q\n' "$DEB"
printf 'ОТКАТ (вручную):\n  sudo apt install --allow-downgrades %q\n' "$ORIGINAL"
printf 'После любой замены библиотеки сохрани работу, выйди из сессии Plasma и войди снова.\n'
printf 'Не перезапускай kwin_wayland принудительно. Скрипт пакет не устанавливал.\n'
