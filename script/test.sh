#!/usr/bin/env bash
# shellcheck disable=SC2016 # Tests intentionally emit and match literal shell syntax.
set -euo pipefail

SCRIPT_DIR="$(dirname "$(readlink -f "$0")")"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
TEST_ROOT="$(mktemp -d /tmp/mambodot-test.XXXXXX)"

cleanup() {
    if [[ -d "$TEST_ROOT" && "$TEST_ROOT" == /tmp/mambodot-test.* ]]; then
        rm -rf -- "$TEST_ROOT"
    fi
}
trap cleanup EXIT

mkdir -p "$TEST_ROOT/bin" "$TEST_ROOT/runtime"
chmod 700 "$TEST_ROOT/runtime"
export MAMBODOT_TEST_PROJECT="$PROJECT_DIR"
[[ "$(< "$PROJECT_DIR/vendor/mambocolour/REVISION")" == \
    c703092a619b3ee9b05503eaf2a553ae52595d35 ]]
[[ -s "$PROJECT_DIR/vendor/mambocolour/LICENSE" ]]
lua "$SCRIPT_DIR/sync_mambocolour.lua" --check
if lua "$SCRIPT_DIR/sync_mambocolour.lua" invalid >/dev/null 2>&1; then
    echo 'MamboColour sync should reject unknown arguments' >&2
    exit 1
fi
for adapter in \
    "$PROJECT_DIR/dot/hypr/.config/hypr/themes/mambocolour.conf" \
    "$PROJECT_DIR/dot/ags/.config/ags/_mambocolour.scss"; do
    grep -Fq 'c703092a619b3ee9b05503eaf2a553ae52595d35' "$adapter"
done
for old_theme in mamboorchelight mamboorchedark mambooutbacklight mambooutbackdark; do
    [[ ! -e "$PROJECT_DIR/dot/hypr/.config/hypr/themes/$old_theme.lua" ]]
    [[ ! -e "$PROJECT_DIR/dot/hypr/.config/hypr/themes/$old_theme.conf" ]]
done
if grep -ERq \
    'magma_dust|wildfire|rusty_canyon|baked_brick|crimson_creek|desert_rose|dusty_mauve|wild_plum|berry_bramble|dusk_shadow|canyon_flash|burnt_ochre|iron_oxide|ember_glow|tumbleweed|dry_straw|roasted_cumin|savannah_dusk|desert_sage|dusty_olive|lichen_crust|dry_moss|eucalyptus_leaf|overgrown_fern|swamp_murk|ancient_pine|shale_green|river_ooze|deep_teal|sunken_timber|outback_sky|eucalyptus_smoke|bluestone|storm_canopy|night_monsoon|weathered_wood|termite_mound|dried_bark|burnt_charcoal|crushed_clay' \
    "$PROJECT_DIR/dot/hypr/.config/hypr/general.lua" \
    "$PROJECT_DIR/dot/hypr/.config/hypr/windowrules.lua" \
    "$PROJECT_DIR/dot/hypr/.config/hypr/hyprlock.conf" \
    "$PROJECT_DIR/dot/ags/.config/ags/style.scss"; then
    echo 'active desktop configs must not use MamboColour palette keys' >&2
    exit 1
fi

"$SCRIPT_DIR/mambodot.sh" --help | grep -q 'mambodot.sh link PACKAGE'
"$SCRIPT_DIR/mambodot.sh" --help | grep -q 'mambodot.sh doctor'
if "$SCRIPT_DIR/mambodot.sh" >/dev/null 2>&1; then
    echo 'mambodot.sh without a command should fail' >&2
    exit 1
fi
DOCTOR_BIN="$TEST_ROOT/doctor-bin"
DOCTOR_HOME="$TEST_ROOT/doctor-home"
mkdir -p "$DOCTOR_BIN" "$DOCTOR_HOME"
# shellcheck disable=SC2016 # These lines form the generated machine-state test double.
printf '%s\n' \
    '#!/usr/bin/env bash' \
    'set -euo pipefail' \
    'case "${0##*/}:$*" in' \
    '    "pacman:-Qqn") source=arch ;;' \
    '    "pacman:-Qqm") source=aur ;;' \
    '    "flatpak:list --app --columns=application") source=flatpak ;;' \
    '    systemctl:*) [[ ${MAMBODOT_TEST_MISSING:-} != "${!#}" ]]; exit ;;' \
    '    *) exit 2 ;;' \
    'esac' \
    'awk -F "\t" -v source="$source" -v missing="${MAMBODOT_TEST_MISSING:-}" '\''$1 == source && $2 != missing { print $2 }'\'' "$MAMBODOT_TEST_PROJECT/manifest/packages.tsv"' \
    > "$DOCTOR_BIN/mock"
chmod +x "$DOCTOR_BIN/mock"
for command in pacman flatpak systemctl; do
    ln -s mock "$DOCTOR_BIN/$command"
done

doctor_output="$(HOME="$DOCTOR_HOME" PATH="$DOCTOR_BIN:/usr/bin:/bin" \
    "$SCRIPT_DIR/mambodot.sh" doctor)"
[[ "$doctor_output" == *'Machine matches'* ]]
if HOME="$DOCTOR_HOME" MAMBODOT_TEST_MISSING=hyprland PATH="$DOCTOR_BIN:/usr/bin:/bin" \
    "$SCRIPT_DIR/mambodot.sh" doctor 2> "$TEST_ROOT/doctor.err"; then
    echo 'doctor should report manifest drift' >&2
    exit 1
fi
grep -Fq 'Missing arch package: hyprland' "$TEST_ROOT/doctor.err"
if HOME="$DOCTOR_HOME" PATH="$DOCTOR_BIN:/usr/bin:/bin" \
    "$SCRIPT_DIR/mambodot.sh" doctor extra \
    >/dev/null 2>&1; then
    echo 'doctor should reject arguments' >&2
    exit 1
fi

BOUNDED_HOME="$TEST_ROOT/bounded-home"
mkdir -p "$BOUNDED_HOME/.config/unmanaged"
ln -s "$PROJECT_DIR/dot/ags/.config/ags/_mambocolour.scss" \
    "$BOUNDED_HOME/.config/unmanaged/repo-link"
bounded_output="$(HOME="$BOUNDED_HOME" PATH="$DOCTOR_BIN:/usr/bin:/bin" \
    "$SCRIPT_DIR/mambodot.sh" doctor)"
[[ "$bounded_output" == *'Machine matches'* ]]

LC_ALL=C sort -cu "$PROJECT_DIR/manifest/packages.tsv"
LC_ALL=C sort -cu "$PROJECT_DIR/manifest/services.tsv"
awk -F '\t' 'NF != 2 || $1 == "" || $2 == "" { exit 1 }' \
    "$PROJECT_DIR/manifest/packages.tsv" "$PROJECT_DIR/manifest/services.tsv"
if grep -Eq $'\t(auto-cpufreq|mako|rofi|rofi-power-menu|thermald|waybar-git|illogical-impulse-microtex-git-debug|wl-kbptr-debug)$' \
    "$PROJECT_DIR/manifest/packages.tsv"; then
    echo 'package manifest includes a reviewed exclusion' >&2
    exit 1
fi
if grep -Eq $'\t(auto-cpufreq|power-profiles-daemon|tlp)\.service$' \
    "$PROJECT_DIR/manifest/services.tsv"; then
    echo 'service manifest includes a competing power-policy owner' >&2
    exit 1
fi

CODE_BIN="$TEST_ROOT/code-bin"
CODE_LOG="$TEST_ROOT/code.log"
CODE_INSTALLER="$PROJECT_DIR/script/code-oss/install_extensions.sh"
mkdir -p "$CODE_BIN"
# shellcheck disable=SC2016 # These lines form the generated Code OSS test double.
printf '%s\n' \
    '#!/usr/bin/env bash' \
    'set -euo pipefail' \
    'case "${1:-}" in' \
    '    --list-extensions) grep -Fvx "${MAMBODOT_TEST_MISSING:-}" "$MAMBODOT_TEST_EXTENSIONS" ;;' \
    '    --install-extension) printf "%s\n" "$2" >> "$MAMBODOT_TEST_LOG" ;;' \
    '    *) exit 2 ;;' \
    'esac' \
    > "$CODE_BIN/code-oss"
chmod +x "$CODE_BIN/code-oss"
MAMBODOT_TEST_EXTENSIONS="$PROJECT_DIR/dot/code-oss/.config/Code - OSS/User/extensions.txt" \
MAMBODOT_TEST_MISSING=ms-python.python MAMBODOT_TEST_LOG="$CODE_LOG" \
    PATH="$CODE_BIN:/usr/bin:/bin" "$CODE_INSTALLER" >/dev/null
[[ "$(cat "$CODE_LOG")" == ms-python.python ]]
if PATH="$CODE_BIN:/usr/bin:/bin" "$CODE_INSTALLER" extra >/dev/null 2>&1; then
    echo 'Code OSS installer should reject arguments' >&2
    exit 1
fi

POWER_BIN="$TEST_ROOT/power-bin"
POWER_LOG="$TEST_ROOT/power.log"
POWER_MENU="$PROJECT_DIR/dot/script/.local/bin/powermenu.sh"
mkdir -p "$POWER_BIN"
# shellcheck disable=SC2016 # These lines form the generated power-command test double.
printf '%s\n' \
    '#!/usr/bin/env bash' \
    'set -euo pipefail' \
    'printf "%s" "${0##*/}" >> "$MAMBODOT_TEST_LOG"' \
    'for arg in "$@"; do printf "|%s" "$arg" >> "$MAMBODOT_TEST_LOG"; done' \
    'printf "\n" >> "$MAMBODOT_TEST_LOG"' \
    '[[ ${MAMBODOT_TEST_FAIL:-} != "${0##*/}" ]]' \
    > "$POWER_BIN/mock"
chmod +x "$POWER_BIN/mock"
for command in flatpak fusermount3 hyprshutdown pkexec systemctl; do
    ln -s mock "$POWER_BIN/$command"
done
printf '%s\n' \
    '#!/usr/bin/env bash' \
    '[[ ${MAMBODOT_TEST_STUCK_KIO:-} == 1 ]] && printf "D KIO::WorkerThre request_wait_answer\n"' \
    > "$POWER_BIN/ps"
printf '%s\n' \
    '#!/usr/bin/env bash' \
    '[[ ${MAMBODOT_TEST_STUCK_KIO:-} == 1 ]] && printf "/run/user/1000/kio-fuse-test\n"' \
    > "$POWER_BIN/findmnt"
chmod +x "$POWER_BIN/ps" "$POWER_BIN/findmnt"

for action in shutdown hibernate reboot suspend logout; do
    MAMBODOT_TEST_LOG="$POWER_LOG" PATH="$POWER_BIN:/usr/bin:/bin" \
        "$POWER_MENU" "$action"
done
MAMBODOT_TEST_LOG="$POWER_LOG" PATH="$POWER_BIN:/usr/bin:/bin" "$POWER_MENU" windows
if "$POWER_MENU" >/dev/null 2>&1 || "$POWER_MENU" shutdown extra >/dev/null 2>&1; then
    echo 'powermenu should require exactly one action' >&2
    exit 1
fi
if MAMBODOT_TEST_LOG="$POWER_LOG" PATH="$POWER_BIN:/usr/bin:/bin" \
    "$POWER_MENU" unknown >/dev/null 2>&1; then
    echo 'powermenu should reject unknown actions' >&2
    exit 1
fi
mapfile -t power_calls < "$POWER_LOG"
expected_power_calls=(
    'systemctl|poweroff'
    'flatpak|kill|com.bitwarden.desktop'
    'systemctl|hibernate'
    'systemctl|reboot'
    'systemctl|suspend'
    'hyprshutdown'
    'pkexec|/usr/bin/grub-reboot|Windows Boot Manager (on /dev/nvme1n1p1)'
    'systemctl|reboot'
)
[[ "${power_calls[*]}" == "${expected_power_calls[*]}" ]]
FAILED_FLATPAK_LOG="$TEST_ROOT/power-failed-flatpak.log"
MAMBODOT_TEST_LOG="$FAILED_FLATPAK_LOG" MAMBODOT_TEST_FAIL=flatpak \
    PATH="$POWER_BIN:/usr/bin:/bin" "$POWER_MENU" hibernate
[[ "$(cat "$FAILED_FLATPAK_LOG")" == $'flatpak|kill|com.bitwarden.desktop\nsystemctl|hibernate' ]]
STUCK_KIO_LOG="$TEST_ROOT/power-stuck-kio.log"
MAMBODOT_TEST_LOG="$STUCK_KIO_LOG" MAMBODOT_TEST_STUCK_KIO=1 \
    PATH="$POWER_BIN:/usr/bin:/bin" "$POWER_MENU" hibernate
[[ "$(cat "$STUCK_KIO_LOG")" == $'flatpak|kill|com.bitwarden.desktop\nfusermount3|-uz|--|/run/user/1000/kio-fuse-test\nsystemctl|--user|restart|kio-fuse.service\nsystemctl|hibernate' ]]
FAILED_KIO_LOG="$TEST_ROOT/power-failed-kio.log"
if MAMBODOT_TEST_LOG="$FAILED_KIO_LOG" MAMBODOT_TEST_STUCK_KIO=1 \
    MAMBODOT_TEST_FAIL=systemctl PATH="$POWER_BIN:/usr/bin:/bin" \
    "$POWER_MENU" hibernate >/dev/null 2>&1; then
    echo 'hibernate should stop when the stuck KIO service cannot restart' >&2
    exit 1
fi
[[ "$(cat "$FAILED_KIO_LOG")" == $'flatpak|kill|com.bitwarden.desktop\nfusermount3|-uz|--|/run/user/1000/kio-fuse-test\nsystemctl|--user|restart|kio-fuse.service' ]]
BLOCKED_DISK="$TEST_ROOT/power-disk"
printf '[disabled]\n' > "$BLOCKED_DISK"
# shellcheck disable=SC2016 # This line forms a generated test double.
printf '%s\n' \
    '#!/usr/bin/env bash' \
    'printf "[platform] shutdown reboot suspend test_resume\n" > "$MAMBODOT_TEST_POWER_DISK"' \
    > "$POWER_BIN/sleep"
chmod +x "$POWER_BIN/sleep"
WAITED_POWER_LOG="$TEST_ROOT/power-waited.log"
MAMBODOT_TEST_LOG="$WAITED_POWER_LOG" \
    MAMBODOT_TEST_POWER_DISK="$BLOCKED_DISK" \
    MAMBODOT_HIBERNATE_STATE_FILE="$BLOCKED_DISK" \
    PATH="$POWER_BIN:/usr/bin:/bin" "$POWER_MENU" hibernate
[[ "$(cat "$WAITED_POWER_LOG")" == $'flatpak|kill|com.bitwarden.desktop\nsystemctl|hibernate' ]]
grep -Fq '[platform]' "$BLOCKED_DISK"
FAILED_POWER_LOG="$TEST_ROOT/power-failed.log"
if MAMBODOT_TEST_LOG="$FAILED_POWER_LOG" MAMBODOT_TEST_FAIL=pkexec \
    PATH="$POWER_BIN:/usr/bin:/bin" "$POWER_MENU" windows >/dev/null 2>&1; then
    echo 'Windows reboot should stop when grub-reboot authorization fails' >&2
    exit 1
fi
[[ "$(cat "$FAILED_POWER_LOG")" == 'pkexec|/usr/bin/grub-reboot|Windows Boot Manager (on /dev/nvme1n1p1)' ]]
FAILED_REBOOT_LOG="$TEST_ROOT/power-failed-reboot.log"
if MAMBODOT_TEST_LOG="$FAILED_REBOOT_LOG" MAMBODOT_TEST_FAIL=systemctl \
    PATH="$POWER_BIN:/usr/bin:/bin" "$POWER_MENU" windows >/dev/null 2>&1; then
    echo 'Windows action should fail when reboot fails' >&2
    exit 1
fi
mapfile -t failed_reboot_calls < "$FAILED_REBOOT_LOG"
[[ "${failed_reboot_calls[0]}" == 'pkexec|/usr/bin/grub-reboot|Windows Boot Manager (on /dev/nvme1n1p1)' ]]
[[ "${failed_reboot_calls[1]}" == 'systemctl|reboot' ]]
[[ "${failed_reboot_calls[2]}" == 'pkexec|/usr/bin/grub-editenv|/boot/grub/grubenv|unset|next_entry' ]]
grep -Fq 'lock) /usr/bin/hyprlock ;;' "$POWER_MENU"
grep -Fq 'Hibernate is still unavailable after closing Bitwarden.' "$POWER_MENU"
"$POWER_MENU" --help | grep -q 'shutdown|hibernate|reboot|windows|suspend|logout|lock'
if grep -Eq '(^|[[:space:]])eval([[:space:]]|$)' "$POWER_MENU"; then
    echo 'powermenu should not evaluate action strings' >&2
    exit 1
fi

STOW_HOME="$TEST_ROOT/stow-home"
mkdir -p "$STOW_HOME"
if HOME="$STOW_HOME" "$SCRIPT_DIR/mambodot.sh" link >/dev/null 2>&1; then
    echo 'link without packages should fail' >&2
    exit 1
fi
if HOME="$STOW_HOME" "$SCRIPT_DIR/mambodot.sh" unlink >/dev/null 2>&1; then
    echo 'unlink without packages should fail' >&2
    exit 1
fi
if HOME="$STOW_HOME" "$SCRIPT_DIR/mambodot.sh" link ../feh >/dev/null 2>&1; then
    echo 'link should reject traversal-style package names' >&2
    exit 1
fi
if HOME="$STOW_HOME" "$SCRIPT_DIR/mambodot.sh" link missing >/dev/null 2>&1; then
    echo 'link should reject unknown packages' >&2
    exit 1
fi

stow_output="$(HOME="$STOW_HOME" "$SCRIPT_DIR/mambodot.sh" link feh 2>&1)"
[[ "$stow_output" == *'Previewing link'*'Applying link'* ]]
[[ -d "$STOW_HOME/.config/feh" && ! -L "$STOW_HOME/.config/feh" ]]
[[ -L "$STOW_HOME/.config/feh/themes" ]]
[[ ! -e "$STOW_HOME/.config/avizo/config.ini" ]]
printf 'runtime\n' > "$STOW_HOME/.config/feh/runtime-state"
HOME="$STOW_HOME" "$SCRIPT_DIR/mambodot.sh" unlink feh >/dev/null 2>&1
[[ ! -e "$STOW_HOME/.config/feh/themes" ]]
[[ "$(cat "$STOW_HOME/.config/feh/runtime-state")" == runtime ]]

CONFLICT_HOME="$TEST_ROOT/conflict-home"
mkdir -p "$CONFLICT_HOME/.config/feh"
printf '%s\n' '--adopt' > "$CONFLICT_HOME/.stowrc"
printf 'home copy\n' > "$CONFLICT_HOME/.config/feh/themes"
repo_theme="$(cat "$PROJECT_DIR/dot/feh/.config/feh/themes")"
if HOME="$CONFLICT_HOME" "$SCRIPT_DIR/mambodot.sh" link feh >/dev/null 2>&1; then
    echo 'link should stop on a conflicting target' >&2
    exit 1
fi
[[ "$(cat "$CONFLICT_HOME/.config/feh/themes")" == 'home copy' ]]
[[ "$(cat "$PROJECT_DIR/dot/feh/.config/feh/themes")" == "$repo_theme" ]]

UPGRADE_HOME="$TEST_ROOT/upgrade-home"
mkdir -p "$UPGRADE_HOME"
HOME="$UPGRADE_HOME" "$SCRIPT_DIR/mambodot.sh" link hypr ags >/dev/null 2>&1
rm -- \
    "$UPGRADE_HOME/.config/hypr/themes/mambocolour.conf" \
    "$UPGRADE_HOME/.config/ags/_mambocolour.scss"
retired_target="$(realpath -m --relative-to="$UPGRADE_HOME/.config/hypr/themes" \
    "$PROJECT_DIR/dot/hypr/.config/hypr/themes/mamboorchedark.conf")"
ln -s "$retired_target" \
    "$UPGRADE_HOME/.config/hypr/themes/mamboorchedark.conf"
if HOME="$UPGRADE_HOME" PATH="$DOCTOR_BIN:/usr/bin:/bin" \
    "$SCRIPT_DIR/mambodot.sh" doctor 2> "$TEST_ROOT/upgrade-doctor.err"; then
    echo 'doctor should report managed Stow package drift' >&2
    exit 1
fi
grep -Fq 'Retired Stow link:' "$TEST_ROOT/upgrade-doctor.err"
grep -Fq 'Stow package drift: ags' "$TEST_ROOT/upgrade-doctor.err"
grep -Fq 'Stow package drift: hypr' "$TEST_ROOT/upgrade-doctor.err"
HOME="$UPGRADE_HOME" "$SCRIPT_DIR/mambodot.sh" link hypr ags >/dev/null 2>&1
[[ ! -L "$UPGRADE_HOME/.config/hypr/themes/mamboorchedark.conf" ]]
[[ -L "$UPGRADE_HOME/.config/hypr/themes/mambocolour.conf" ]]
[[ -L "$UPGRADE_HOME/.config/ags/_mambocolour.scss" ]]
HOME="$UPGRADE_HOME" PATH="$DOCTOR_BIN:/usr/bin:/bin" \
    "$SCRIPT_DIR/mambodot.sh" doctor >/dev/null
rm -- "$UPGRADE_HOME/.config/hypr/themes/mambocolour.conf"
ln -s "$PROJECT_DIR/README.md" \
    "$UPGRADE_HOME/.config/hypr/themes/mambocolour.conf"
if HOME="$UPGRADE_HOME" PATH="$DOCTOR_BIN:/usr/bin:/bin" \
    "$SCRIPT_DIR/mambodot.sh" doctor 2> "$TEST_ROOT/wrong-link-doctor.err"; then
    echo 'doctor should report a wrong managed Stow link' >&2
    exit 1
fi
grep -Fq 'Stow package drift: hypr' "$TEST_ROOT/wrong-link-doctor.err"
[[ "$(readlink "$UPGRADE_HOME/.config/hypr/themes/mambocolour.conf")" == \
    "$PROJECT_DIR/README.md" ]]

ALL_HOME="$TEST_ROOT/all-home"
mkdir -p "$ALL_HOME"
HOME="$ALL_HOME" "$SCRIPT_DIR/mambodot.sh" link all >/dev/null 2>&1
[[ -L "$ALL_HOME/.config/ags/app.tsx" ]]
[[ -L "$ALL_HOME/.config/systemd/user/mambodot-shell.target" ]]
[[ -L "$ALL_HOME/.config/systemd/user/mambodot-ags.service" ]]
[[ -L "$ALL_HOME/.config/systemd/user/mambodot-notifd.service" ]]
[[ -L "$ALL_HOME/.config/systemd/user/mambodot-cliphist@.service" ]]
[[ -L "$ALL_HOME/.config/fcitx5/config" ]]
[[ -L "$ALL_HOME/.config/rog/rog-control-center.cfg" ]]
[[ -L "$ALL_HOME/.config/dolphinrc" ]]
[[ -L "$ALL_HOME/.config/baloofileinformationrc" ]]
[[ -L "$ALL_HOME/.config/kservicemenurc" ]]
[[ -L "$ALL_HOME/.config/kdeglobals" ]]
[[ -L "$ALL_HOME/.config/kiorc" ]]
[[ -L "$ALL_HOME/.config/featherpad/fp.conf" ]]
[[ -L "$ALL_HOME/.config/input-remapper-2/presets/Compx VXE NordicMouse 1K Dongle/Sideway.json" ]]
[[ -L "$ALL_HOME/.config/qimgv/theme.conf" ]]
[[ -L "$ALL_HOME/.config/nvim/init.lua" ]]
[[ -L "$ALL_HOME/.gitconfig" ]]
[[ -L "$ALL_HOME/.local/share/applications/feh.desktop" ]]
[[ ! -e "$ALL_HOME/.git-credentials" ]]
shell_path="$(ZDOTDIR="$ALL_HOME" PATH=/usr/bin zsh -c 'print -r -- "$PATH"')"
[[ "$shell_path" == "$HOME/.local/bin:$HOME/.npm-global/bin:$HOME/.cargo/bin:$HOME/.local/share/JetBrains/Toolbox/scripts:/usr/bin" ]]
HOME="$ALL_HOME" "$SCRIPT_DIR/mambodot.sh" unlink all >/dev/null 2>&1
[[ ! -e "$ALL_HOME/.config/nvim/init.lua" ]]
[[ ! -e "$ALL_HOME/.config/systemd/user/mambodot-shell.target" ]]
[[ ! -e "$ALL_HOME/.gitconfig" ]]
[[ ! -e "$ALL_HOME/.config/rog/rog-control-center.cfg" ]]
[[ ! -e "$ALL_HOME/.config/featherpad/fp.conf" ]]
[[ ! -e "$ALL_HOME/.config/input-remapper-2/presets/Compx VXE NordicMouse 1K Dongle/Sideway.json" ]]
[[ ! -e "$ALL_HOME/.config/qimgv/theme.conf" ]]
[[ ! -e "$ALL_HOME/.local/share/applications/feh.desktop" ]]

grep -Fq 'run_in_background: false' \
    "$PROJECT_DIR/dot/rog/.config/rog/rog-control-center.cfg"
grep -Fq 'enable_tray_icon: false' \
    "$PROJECT_DIR/dot/rog/.config/rog/rog-control-center.cfg"
[[ ! -e "$PROJECT_DIR/dot/rog/.config/rog/aura-default.ron" ]]
[[ ! -e "$PROJECT_DIR/dot/rog/.config/rog/rog-user.ron" ]]
grep -Fq 'Exec=feh --start-at %u' \
    "$PROJECT_DIR/dot/feh/.local/share/applications/feh.desktop"
grep -Fq 'NoDisplay=false' \
    "$PROJECT_DIR/dot/feh/.local/share/applications/feh.desktop"
featherpad_config="$PROJECT_DIR/dot/featherpad/.config/featherpad/fp.conf"
grep -Fxq 'recentFiles=' "$featherpad_config"
grep -Fxq 'recentFilesNumber=0' "$featherpad_config"
grep -Fxq 'saveLastFilesList=false' "$featherpad_config"
grep -Fxq 'recentOpened=false' "$featherpad_config"
grep -Fxq 'position=none' "$featherpad_config"
grep -Fq 'fileSize=false' \
    "$PROJECT_DIR/dot/dolphin/.config/baloofileinformationrc"
grep -Fq 'kio-admin=true' \
    "$PROJECT_DIR/dot/dolphin/.config/kservicemenurc"
grep -Fq 'BrowserApplication=zen.desktop' \
    "$PROJECT_DIR/dot/kde/.config/kdeglobals"
grep -Fq 'behaviourOnLaunch=alwaysAsk' \
    "$PROJECT_DIR/dot/kde/.config/kiorc"
grep -Fq 'remember_window_size no' \
    "$PROJECT_DIR/dot/kitty/.config/kitty/kitty.conf"

ags_config="$PROJECT_DIR/dot/ags/.config/ags"
ags bundle "$ags_config/app.tsx" "$TEST_ROOT/mambodot-ags" --root "$ags_config" >/dev/null
[[ -x "$TEST_ROOT/mambodot-ags" ]]
appmenu_recipe="$PROJECT_DIR/system/hosts/fa507xv/packages/appmenu-glib-translator-git"
grep -Fq '#commit=aea4ea398b7c75494f23f5e5bdb4f495d615059f' \
    "$appmenu_recipe/PKGBUILD"
grep -Fq 'g_variant_get_child_value(value, 1)' \
    "$appmenu_recipe/proton-nested-layout.patch"
grep -Fq 'G_VARIANT_TYPE_VARDICT' \
    "$appmenu_recipe/proton-nested-layout.patch"
grep -Fq '<Tray />' "$ags_config/widgets/Bar.tsx"
grep -Fq 'barsEnabled() && !workspaceFullscreen()' "$ags_config/widgets/Bar.tsx"
grep -Fq 'client.fullscreen !== AstalHyprland.Fullscreen.NONE' \
    "$ags_config/widgets/Bar.tsx"
grep -Fq 'hyprland.connect("event"' "$ags_config/widgets/Bar.tsx"
grep -Fq 'toggleBars()' "$ags_config/app.tsx"
grep -Fq 'GLib.shell_parse_argv' "$ags_config/widgets/Launcher.tsx"
grep -Fq '["/usr/bin/gtk4-launch", id]' "$ags_config/widgets/Launcher.tsx"
grep -Fq 'launchScoped(argv)' "$ags_config/widgets/Launcher.tsx"
if grep -Fq 'candidate.info.launch(' "$ags_config/widgets/Launcher.tsx" ||
    grep -Fq 'Gio.Subprocess.new(argv' "$ags_config/widgets/Launcher.tsx"; then
    echo 'launcher children should leave the AGS service cgroup' >&2
    exit 1
fi
grep -Fq 'launchScoped(["nm-connection-editor"])' "$ags_config/widgets/Bar.tsx"
grep -Fq 'launchScoped(["rog-control-center"])' "$ags_config/widgets/LeftSidebar.tsx"
grep -Fq 'launchScoped(command)' "$ags_config/widgets/RightSidebar.tsx"
grep -Fq "hl.dsp.focus({ window = \"address:0x\${client.address}\" })" \
    "$ags_config/widgets/Launcher.tsx"
grep -Fq "hl.dsp.focus({ workspace = \${id} })" "$ags_config/widgets/Bar.tsx"
grep -Fq 'hyprland.connect("urgent"' "$ags_config/widgets/Bar.tsx"
grep -Fq 'if (!client) return' "$ags_config/widgets/Bar.tsx"
grep -Fq 'hyprland.connect("notify::focused-workspace"' "$ags_config/widgets/Bar.tsx"
grep -Fq '.workspaces button.attention' "$ags_config/style.scss"
[[ "$(grep -Fc 'focusable={false}' "$ags_config/widgets/Bar.tsx")" -eq 3 ]]
grep -Fq 'Gio.BusType.SYSTEM' "$ags_config/lib/idle.ts"
grep -Fq '"org.freedesktop.login1.Manager"' "$ags_config/lib/idle.ts"
grep -Fq 'new GLib.Variant("(ssss)"' "$ags_config/lib/idle.ts"
grep -Fq 'inhibitorFd = fds.get(handle)' "$ags_config/lib/idle.ts"
grep -Fq 'GLib.close(fd)' "$ags_config/lib/idle.ts"
if grep -Eq 'systemd-inhibit|sleep.*infinity|force_exit' "$ags_config/lib/idle.ts"; then
    echo 'idle inhibition should own the logind descriptor directly' >&2
    exit 1
fi
grep -Fq 'enableIdleInhibitor()' "$ags_config/app.tsx"
grep -Fq 'disableIdleInhibitor()' "$ags_config/app.tsx"
grep -Fq 'startBatteryMonitor()' "$ags_config/app.tsx"
grep -Fq 'execAsync([powerScript, id])' "$ags_config/widgets/Launcher.tsx"
# shellcheck disable=SC2016 # Match the literal Gnim template expression.
grep -Fq 'Alt+Shift+${index + 1}' "$ags_config/widgets/Launcher.tsx"
grep -Fq 'Gdk.KEY_exclam' "$ags_config/widgets/Launcher.tsx"
grep -Fq 'namespace="mambodot-launcher-backdrop"' "$ags_config/widgets/Launcher.tsx"
grep -Fq 'visible={createBinding(launcher, "visible")}' "$ags_config/widgets/Launcher.tsx"
grep -Fq 'class="launcher-results-scroll"' "$ags_config/widgets/Launcher.tsx"
grep -Fq 'Gtk.ListView.new(resultSelection, resultFactory)' \
    "$ags_config/widgets/Launcher.tsx"
grep -Fq 'row.shortcut.visible = item.position < 9' "$ags_config/widgets/Launcher.tsx"
grep -Fq 'resultList.scroll_to(next, Gtk.ListScrollFlags.SELECT, null)' \
    "$ags_config/widgets/Launcher.tsx"
grep -Fq 'Gdk.KEY_Page_Down' "$ags_config/widgets/Launcher.tsx"
grep -Fq 'applications = loadApplications()' "$ags_config/widgets/Launcher.tsx"
grep -Fq '!icon.file.query_exists(null)' "$ags_config/widgets/Launcher.tsx"
if grep -Fq 'slice(0, 9)' "$ags_config/widgets/Launcher.tsx"; then
    echo 'launcher results should remain complete and scrollable' >&2
    exit 1
fi
if grep -Fq 'Ctrl+' "$ags_config/widgets/Launcher.tsx"; then
    echo 'launcher mode shortcuts should use Alt+Shift, not Ctrl' >&2
    exit 1
fi
for action in lock suspend hibernate logout reboot windows shutdown; do
    grep -Fq "[\"$action\"," "$ags_config/widgets/Launcher.tsx"
done
grep -Fq 'Close Bitwarden and hibernate now?' "$ags_config/widgets/Launcher.tsx"
if grep -Fq 'hyprland.dispatch(' "$ags_config/widgets/Bar.tsx" ||
    grep -Fq 'client.focus()' "$ags_config/widgets/Launcher.tsx"; then
    echo 'AGS must use Hyprland Lua dispatch syntax' >&2
    exit 1
fi
grep -Fq -- '--device=nvidia_wmi_ec_backlight' "$ags_config/widgets/LeftSidebar.tsx"
grep -Fq '["asusctl", "leds", "set"' "$ags_config/widgets/LeftSidebar.tsx"
grep -Fq '"panel_overdrive"' "$ags_config/widgets/LeftSidebar.tsx"
grep -Fq '"rog-control-center"' "$ags_config/widgets/LeftSidebar.tsx"
grep -Fq '["60", "80", "100"]' "$ags_config/widgets/LeftSidebar.tsx"
if grep -Fq 'battery", "oneshot"' "$ags_config/widgets/LeftSidebar.tsx"; then
    echo 'battery dashboard should use the persistent full-charge setting' >&2
    exit 1
fi
grep -Fq 'ags request bar toggle | launcher apps [prime]|run|windows|power|clipboard' \
    "$ags_config/app.tsx"
ags bundle "$ags_config/lib/launch.ts" "$TEST_ROOT/mambodot-launch-test" \
    --root "$ags_config" --gtk 4 >/dev/null
XDG_RUNTIME_DIR="$TEST_ROOT/runtime" MAMBODOT_TEST=1 "$TEST_ROOT/mambodot-launch-test"
ags bundle "$ags_config/lib/workspace.ts" "$TEST_ROOT/mambodot-workspace-test" \
    --root "$ags_config" --gtk 4 >/dev/null
XDG_RUNTIME_DIR="$TEST_ROOT/runtime" MAMBODOT_TEST=1 "$TEST_ROOT/mambodot-workspace-test"
ags bundle "$ags_config/lib/schedule.ts" "$TEST_ROOT/mambodot-schedule-test" \
    --root "$ags_config" --gtk 4 >/dev/null
XDG_RUNTIME_DIR="$TEST_ROOT/runtime" MAMBODOT_TEST=1 "$TEST_ROOT/mambodot-schedule-test"
ags bundle "$ags_config/lib/clipboard.ts" "$TEST_ROOT/mambodot-clipboard-test" \
    --root "$ags_config" --gtk 4 >/dev/null
XDG_RUNTIME_DIR="$TEST_ROOT/runtime" MAMBODOT_TEST=1 "$TEST_ROOT/mambodot-clipboard-test"
ags bundle "$ags_config/lib/keybinds.ts" "$TEST_ROOT/mambodot-keybinds-test" \
    --root "$ags_config" --gtk 4 >/dev/null
XDG_RUNTIME_DIR="$TEST_ROOT/runtime" MAMBODOT_TEST=1 "$TEST_ROOT/mambodot-keybinds-test"
ags bundle "$ags_config/lib/hardware.ts" "$TEST_ROOT/mambodot-hardware-test" \
    --root "$ags_config" --gtk 4 >/dev/null
XDG_RUNTIME_DIR="$TEST_ROOT/runtime" MAMBODOT_TEST=1 "$TEST_ROOT/mambodot-hardware-test"
ags bundle "$ags_config/lib/battery.ts" "$TEST_ROOT/mambodot-battery-test" \
    --root "$ags_config" --gtk 4 >/dev/null
XDG_RUNTIME_DIR="$TEST_ROOT/runtime" MAMBODOT_TEST=1 "$TEST_ROOT/mambodot-battery-test"
ags bundle "$ags_config/lib/network.ts" "$TEST_ROOT/mambodot-network-test" \
    --root "$ags_config" --gtk 4 >/dev/null
XDG_RUNTIME_DIR="$TEST_ROOT/runtime" MAMBODOT_TEST=1 "$TEST_ROOT/mambodot-network-test"

lua "$SCRIPT_DIR/test_hypr.lua" "$PROJECT_DIR"

session_exec="$PROJECT_DIR/dot/hypr/.config/hypr/exec.lua"
session_keys="$PROJECT_DIR/dot/hypr/.config/hypr/keybinds.lua"
session_refresh="$PROJECT_DIR/dot/hypr/.config/hypr/script/refresh.lua"
session_vars="$PROJECT_DIR/dot/hypr/.config/hypr/variables.lua"
shell_rc="$PROJECT_DIR/dot/zsh/.config/zsh/.zshrc"
keyboard_layout="$PROJECT_DIR/hardware/keyboards/s.vil"

jq -e '
    .layout[0][1][3] == "KC_F" and
    .layout[0][4][3:6] == ["KC_LALT", "KC_LCTRL", "KC_LGUI"] and
    .layout[0][9][3:6] == ["MO(2)", "KC_LSHIFT", "KC_SPACE"]
' "$keyboard_layout" >/dev/null

grep -Fq 'hl.on("monitor.added"' \
    "$PROJECT_DIR/dot/hypr/.config/hypr/script/monitor.lua"

[[ "$(grep -Fc 'dbus-update-activation-environment --systemd' "$session_exec")" -eq 1 ]]
grep -Fq '_JAVA_AWT_WM_NONREPARENTING = "1"' "$session_vars"
grep -Fq 'XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE' "$session_exec"
grep -Fq -- '--systemd PATH XDG_CURRENT_DESKTOP' "$session_exec"
grep -Fq 'WAYLAND_DISPLAY HYPRLAND_INSTANCE_SIGNATURE' "$session_exec"
grep -Fq 'GTK_THEME _JAVA_AWT_WM_NONREPARENTING && systemctl --user restart mambodot-shell.target' \
    "$session_exec"
[[ "$(grep -Fc 'systemctl --user restart mambodot-shell.target' "$session_exec")" -eq 1 ]]
[[ "$(grep -Fc 'systemctl --user stop mambodot-shell.target' "$session_exec")" -eq 1 ]]
grep -Fq 'hyprlock --config $HOME/.config/hypr/hyprlock-initial.conf' "$session_exec"
if grep -Fq 'hyprlock --config $XDG_CONFIG_HOME/' "$session_exec"; then
    echo 'cold-start Hyprlock must not depend on optional XDG_CONFIG_HOME' >&2
    exit 1
fi
grep -Fq 'hl.on("hyprland.shutdown"' "$session_exec"
if grep -Eq 'astal-notifd daemon|ags run|wl-paste .*cliphist|plasma-kglobalaccel|hyprpolkitagent' "$session_exec"; then
    echo 'Hyprland should start only the supervised shell target' >&2
    exit 1
fi
shell_units="$PROJECT_DIR/dot/hypr/.config/systemd/user"
grep -Fq 'Wants=mambodot-notifd.service mambodot-ags.service mambodot-fcitx5.service' \
    "$shell_units/mambodot-shell.target"
grep -Fq 'Wants=mambodot-cliphist@text.service mambodot-cliphist@image.service' \
    "$shell_units/mambodot-shell.target"
grep -Fq 'ExecStart=/usr/bin/ags run' "$shell_units/mambodot-ags.service"
grep -Fq 'Restart=always' "$shell_units/mambodot-ags.service"
grep -Fq 'TimeoutStopSec=3' "$shell_units/mambodot-ags.service"
grep -Fq 'BusName=org.freedesktop.Notifications' "$shell_units/mambodot-notifd.service"
grep -Fq 'ExecStart=/usr/bin/astal-notifd daemon' "$shell_units/mambodot-notifd.service"
grep -Fq 'StandardOutput=null' "$shell_units/mambodot-notifd.service"
grep -Fq 'Conflicts=mako.service' "$shell_units/mambodot-notifd.service"
grep -Fq 'ExecStart=/usr/bin/wl-paste --type %i --watch /usr/bin/cliphist -max-items 5000 store' \
    "$shell_units/mambodot-cliphist@.service"
grep -Fq 'ExecStart=/usr/bin/fcitx5 --keep --replace' \
    "$shell_units/mambodot-fcitx5.service"
for unit in "$shell_units"/*.service; do
    grep -Fq 'PartOf=mambodot-shell.target' "$unit"
done
grep -Fq 'Restart=on-failure' "$shell_units/mambodot-notifd.service"
grep -Fq 'Restart=on-failure' "$shell_units/mambodot-cliphist@.service"
grep -Fq 'Restart=on-failure' "$shell_units/mambodot-fcitx5.service"
if grep -Rq '^\[Install\]' "$shell_units" ||
    grep -Fq 'mambodot-shell' "$PROJECT_DIR/manifest/services.tsv"; then
    echo 'session shell units must be started after Hyprland environment propagation, not enabled' >&2
    exit 1
fi
grep -Fq 'systemctl --user restart mambodot-ags.service' "$session_refresh"
idle_config="$PROJECT_DIR/dot/hypr/.config/hypr/hypridle.conf"
lock_config="$PROJECT_DIR/dot/hypr/.config/hypr/hyprlock.conf"
initial_lock_config="$PROJECT_DIR/dot/hypr/.config/hypr/hyprlock-initial.conf"
common_lock_config="$PROJECT_DIR/dot/hypr/.config/hypr/hyprlock-common.conf"
grep -Fq 'before_sleep_cmd = loginctl lock-session; systemctl --user stop mambodot-ags.service' \
    "$idle_config"
grep -Fq 'after_sleep_cmd = systemctl --user start mambodot-ags.service' "$idle_config"
grep -Fq '$mambodot_pam_module = hyprlock' "$lock_config"
grep -Fq '$mambodot_unlock_hint = FACE ACTIVE · PASSWORD FALLBACK' "$lock_config"
grep -Fq '$mambodot_pam_module = hyprlock-initial' "$initial_lock_config"
grep -Fq '$mambodot_unlock_hint = PASSWORD REQUIRED AFTER BOOT' "$initial_lock_config"
grep -Fq 'module = $mambodot_pam_module' "$common_lock_config"
grep -Fq 'cmd[update:1000]' "$common_lock_config"
grep -Fq 'ignore_empty_input = true' "$common_lock_config"
grep -Fq '$mambodot_unlock_hint' "$common_lock_config"
if grep -Fq 'cmd[update:0]' "$common_lock_config" ||
    grep -Fq 'Restart=on-failure' "$shell_units/mambodot-ags.service"; then
    echo 'hibernate recovery policy regressed' >&2
    exit 1
fi
if grep -Eq 'ags quit|ags run' "$session_refresh"; then
    echo 'refresh should use the supervised AGS unit' >&2
    exit 1
fi
grep -Fq 'ags request launcher clipboard' "$session_keys"
grep -Fq 'ags toggle sidebar-left' "$session_keys"
grep -Fq 'ags toggle sidebar-right' "$session_keys"
grep -Fq 'ags toggle keybinds' "$session_keys"
grep -Fq 'Toggle keybind sheet' "$PROJECT_DIR/docs/Keybinds.md"
grep -Fq 'hl.dsp.group.lock({ action = "toggle" })' "$session_keys"
grep -Fq 'hl.dsp.window.fullscreen_state({' "$session_keys"
grep -Fq 'internal = 1, client = 2, action = "toggle"' "$session_keys"
grep -Fq 'key = { "super_l" }, dsp = hl.dsp.exec_cmd("ags request launcher apps"), rules = { release = true }' "$session_keys"
grep -Fq 'key = { "Z" }, dsp = hl.dsp.exec_cmd("ags request bar toggle")' "$session_keys"
grep -Fq 'local directions = { M = "l", I = "r", E = "u", N = "d" }' "$session_keys"
[[ "$(grep -Fc 'hyprland.focusedWorkspace?.id' "$ags_config/widgets/Bar.tsx")" -eq 2 ]]

if grep -Eq 'systemctl --user import-environment|hyprland-session.target' "$session_exec" ||
    grep -Eq '\b(mako|makoctl|waybar|rofi)\b' "$session_exec" "$session_keys" "$session_refresh" ||
    grep -Eq 'XDG_CURRENT_DESKTOP|XDG_SESSION_TYPE|KDE_SESSION_VERSION' "$session_vars" ||
    grep -Eq 'GTK_IM_MODULE|QT_IM_MODULE|XMODIFIERS|XDG_CURRENT_DESKTOP' "$shell_rc"; then
    echo 'session environment ownership regressed' >&2
    exit 1
fi

wallpaper_config="$PROJECT_DIR/dot/hypr/.config/hypr/hyprpaper.conf"
[[ "$(grep -Fc 'wallpaper {' "$wallpaper_config")" -eq 1 ]]
grep -Eq '^[[:space:]]*monitor[[:space:]]*=[[:space:]]*$' "$wallpaper_config"
monitor_config="$PROJECT_DIR/dot/hypr/.config/hypr/hyprland.lua"
grep -Fq 'output = ""' "$monitor_config"
grep -Fq 'output = "DP-9"' "$monitor_config"
grep -Fq 'mode = "1920x1080@74.97"' "$monitor_config"
grep -Fq 'position = "auto"' "$monitor_config"

grep -Eq '^auth[[:space:]]+sufficient[[:space:]]+pam_howdy\.so$' \
    "$PROJECT_DIR/system/hosts/fa507xv/etc/pam.d/hyprlock"
grep -Eq '^auth[[:space:]]+include[[:space:]]+login$' \
    "$PROJECT_DIR/system/hosts/fa507xv/etc/pam.d/hyprlock"
grep -Eq '^-auth[[:space:]]+optional[[:space:]]+pam_gnome_keyring\.so$' \
    "$PROJECT_DIR/system/hosts/fa507xv/etc/pam.d/hyprlock"
initial_lock_pam="$PROJECT_DIR/system/hosts/fa507xv/etc/pam.d/hyprlock-initial"
grep -Eq '^auth[[:space:]]+include[[:space:]]+login$' "$initial_lock_pam"
grep -Eq '^-auth[[:space:]]+optional[[:space:]]+pam_gnome_keyring\.so$' "$initial_lock_pam"
if grep -Fq 'pam_howdy.so' "$initial_lock_pam"; then
    echo 'initial Hyprlock must require a password to unlock GNOME Keyring' >&2
    exit 1
fi
polkit_pam="$PROJECT_DIR/system/hosts/fa507xv/etc/pam.d/polkit-1"
bitwarden_policy="$PROJECT_DIR/system/hosts/fa507xv/usr/share/polkit-1/actions/com.bitwarden.Bitwarden.policy"
polkit_helper="$PROJECT_DIR/system/hosts/fa507xv/etc/systemd/system/polkit-agent-helper@.service.d/override.conf"
grep -Eq '^auth[[:space:]]+sufficient[[:space:]]+pam_howdy\.so$' "$polkit_pam"
grep -Eq '^auth[[:space:]]+include[[:space:]]+system-auth$' "$polkit_pam"
grep -Fq '<action id="com.bitwarden.Bitwarden.unlock">' "$bitwarden_policy"
grep -Fq '<allow_any>no</allow_any>' "$bitwarden_policy"
grep -Fq '<allow_inactive>no</allow_inactive>' "$bitwarden_policy"
grep -Fq '<allow_active>auth_self</allow_active>' "$bitwarden_policy"
grep -Fq 'PrivateDevices=no' "$polkit_helper"
grep -Fq 'DeviceAllow=char-video4linux rw' "$polkit_helper"
if grep -Eq 'DevicePolicy=auto|DeviceAllow=/dev/uinput' "$polkit_helper"; then
    echo 'Polkit helper device access should stay limited to video devices' >&2
    exit 1
fi

LC_ALL=C sort -cu "$PROJECT_DIR/dot/code-oss/.config/Code - OSS/User/extensions.txt"
grep -Fq 'ms-python.python' \
    "$PROJECT_DIR/dot/code-oss/.config/Code - OSS/User/extensions.txt"
fcitx_files="$(find "$PROJECT_DIR/dot/fcitx5" -type f -printf '%P\n' | LC_ALL=C sort)"
[[ "$fcitx_files" == $'.config/fcitx5/conf/chttrans.conf\n.config/fcitx5/conf/notifications.conf\n.config/fcitx5/conf/pinyin.conf\n.config/fcitx5/conf/punctuation.conf\n.config/fcitx5/config\n.config/fcitx5/profile' ]]
if grep -Fq 'ViewPropsTimestamp=' "$PROJECT_DIR/dot/dolphin/.config/dolphinrc"; then
    echo 'Dolphin runtime timestamps must not be tracked' >&2
    exit 1
fi
dolphin_files="$(find "$PROJECT_DIR/dot/dolphin" -type f -printf '%P\n' | LC_ALL=C sort)"
[[ "$dolphin_files" == $'.config/baloofileinformationrc\n.config/dolphinrc\n.config/kservicemenurc' ]]
kde_files="$(find "$PROJECT_DIR/dot/kde" -type f -printf '%P\n' | LC_ALL=C sort)"
[[ "$kde_files" == $'.config/kdeglobals\n.config/kiorc' ]]
featherpad_files="$(find "$PROJECT_DIR/dot/featherpad" -type f -printf '%P\n' | LC_ALL=C sort)"
[[ "$featherpad_files" == '.config/featherpad/fp.conf' ]]
input_remapper_files="$(find "$PROJECT_DIR/dot/input-remapper" -type f -printf '%P\n' | LC_ALL=C sort)"
[[ "$input_remapper_files" == \
    '.config/input-remapper-2/presets/Compx VXE NordicMouse 1K Dongle/Sideway.json' ]]
input_remapper_preset="$PROJECT_DIR/dot/input-remapper/.config/input-remapper-2/presets/Compx VXE NordicMouse 1K Dongle/Sideway.json"
jq -e '
    length == 2 and
    all(.[].input_combination[]; .origin_hash == "d3dc457de382d6cab59bd8c68dda086b") and
    .[0].output_code == 1 and .[0].gain == -0.85 and
    .[1].output_code == 0
' "$input_remapper_preset" >/dev/null
qimgv_files="$(find "$PROJECT_DIR/dot/qimgv" -type f -printf '%P\n' | LC_ALL=C sort)"
[[ "$qimgv_files" == '.config/qimgv/theme.conf' ]]
grep -Fq '[Colors]' "$PROJECT_DIR/dot/qimgv/.config/qimgv/theme.conf"
grep -Fq 'background=#1a1a1a' "$PROJECT_DIR/dot/qimgv/.config/qimgv/theme.conf"
grep -Fq 'x-scheme-handler/codex=chatgpt.desktop' \
    "$PROJECT_DIR/dot/xdg/.config/mimeapps.list"
if grep -Fq 'qmigv' "$PROJECT_DIR/dot/xdg/.config/mimeapps.list"; then
    echo 'MIME associations contain a misspelled qimgv desktop entry' >&2
    exit 1
fi
grep -Eq '^GTK_IM_MODULE=fcitx$' \
    "$PROJECT_DIR/system/hosts/fa507xv/etc/environment"
grep -Eq '^Session=hyprland$' \
    "$PROJECT_DIR/system/hosts/fa507xv/etc/sddm.conf"
grep -Eq '^wifi\.powersave=2$' \
    "$PROJECT_DIR/system/hosts/fa507xv/etc/NetworkManager/conf.d/20-mambodot-wifi-powersave.conf"
host_fstab="$PROJECT_DIR/system/hosts/fa507xv/etc/fstab"
awk '
    $1 == "UUID=dc7ae905-f48c-4945-a1d2-2d03acc0638b" &&
    $2 == "/mnt/Backup" && $3 == "ext4" &&
    $4 ~ /(^|,)x-systemd.device-timeout=5s(,|$)/ { backup = 1 }
    $1 == "UUID=1EB3-3D40" &&
    $2 == "/mnt/Vault" && $3 == "exfat" &&
    $4 ~ /(^|,)x-systemd.device-timeout=5s(,|$)/ &&
    $4 ~ /(^|,)uid=1000(,|$)/ && $4 ~ /(^|,)gid=1000(,|$)/ { vault = 1 }
    $1 == "UUID=3361-6364" &&
    $2 == "/mnt/Insta360Card" && $3 == "exfat" &&
    $4 ~ /(^|,)x-systemd.device-timeout=5s(,|$)/ &&
    $4 ~ /(^|,)uid=1000(,|$)/ && $4 ~ /(^|,)gid=1000(,|$)/ { insta360 = 1 }
    END { exit !(backup && vault && insta360) }
' "$host_fstab"
if awk '$2 == "/mnt/Vault" && $1 != "UUID=1EB3-3D40" { found = 1 } END { exit !found }' \
    "$host_fstab"; then
    echo 'the Vault mountpoint must belong only to PortableSSD' >&2
    exit 1
fi

insta360_script="$PROJECT_DIR/system/hosts/fa507xv/usr/local/bin/mambodot-insta360-import"
shellcheck "$insta360_script"
[[ -x "$insta360_script" ]]
grep -Fq 'readonly CAMERA_UUID="3361-6364"' "$insta360_script"
grep -Fq 'readonly VAULT_UUID="1EB3-3D40"' "$insta360_script"
grep -Fq 'readonly DESTINATION_DIR="$VAULT_MOUNT/Insta360"' "$insta360_script"
grep -Fq '/usr/bin/rsync --times --partial-dir=.insta360-partial' "$insta360_script"
grep -Fq '/usr/bin/sync -f "$DESTINATION_DIR"' "$insta360_script"
grep -Fq 'source_size" == "$destination_size"' "$insta360_script"
grep -Fq '[[ "$resolved" == "$CAMERA_MEDIA_ROOT/"* ]]' "$insta360_script"
if grep -Eq 'umount[^[:cntrl:]]+(-f|-l|--force|--lazy)' "$insta360_script"; then
    echo 'Insta360 cleanup must not force or lazy-unmount either drive' >&2
    exit 1
fi
if "$insta360_script" invalid >/dev/null 2>&1; then
    echo 'Insta360 import should reject unknown arguments' >&2
    exit 1
fi
bash -c '
    set -euo pipefail
    source "$1"
    [[ "$(destination_name "VID_20261218_143023_011.mp4")" == \
        "2026-12-18_14-30-23_insta360_vid_011.mp4" ]]
    [[ "$(destination_name "VID_20261211_201229_006_02_16.MP4")" == \
        "2026-12-11_20-12-29_insta360_vid_006_02_16.mp4" ]]
    [[ "$(destination_name "IMG_20261214_203022_005.dng")" == \
        "2026-12-14_20-30-22_insta360_img_005.dng" ]]
    [[ "$(destination_name "temp_video_1797145715067.MP4")" == \
        "2026-12-13_15-08-35_insta360_export_1797145715067.mp4" ]]
    ! destination_name "unexpected.mp4" >/dev/null

    fixture="$(mktemp -d /tmp/mambodot-insta360-test.XXXXXX)"
    trap '\''rm -rf -- "$fixture"'\'' EXIT
    touch "$fixture/VID_20261218_143023_011.mp4"
    touch "$fixture/LRV_20261218_143023_011.lrv"
    touch "$fixture/LRV_20261218_143123_012.lrv"
    source_has_original "$fixture/LRV_20261218_143023_011.lrv"
    ! source_has_original "$fixture/LRV_20261218_143123_012.lrv"
' _ "$insta360_script"

backup_script="$PROJECT_DIR/system/hosts/fa507xv/usr/local/bin/mambodot-backup"
backup_service="$PROJECT_DIR/system/hosts/fa507xv/etc/systemd/system/mambodot-backup.service"
backup_trigger="$PROJECT_DIR/system/hosts/fa507xv/etc/systemd/system/mambodot-backup-trigger.service"
backup_timer="$PROJECT_DIR/system/hosts/fa507xv/etc/systemd/system/mambodot-backup.timer"
timeshift_config="$PROJECT_DIR/system/hosts/fa507xv/etc/timeshift/timeshift.json"
shellcheck "$backup_script"
[[ -x "$backup_script" ]]
grep -Fq 'readonly BACKUP_UUID="dc7ae905-f48c-4945-a1d2-2d03acc0638b"' \
    "$backup_script"
grep -Fq "readlink -f \"/dev/disk/by-uuid/\$BACKUP_UUID\"" "$backup_script"
[[ "$(grep -Fc 'findmnt -rn --real -M "$BACKUP_MOUNT"' "$backup_script")" -eq 2 ]]
grep -Fq 'findmnt -rn --real -M "$timeshift_mount" -o SOURCE' "$backup_script"
automount_stop_line="$(grep -n 'systemctl stop "$BACKUP_AUTOMOUNT_UNIT"' "$backup_script" | cut -d: -f1)"
mount_stop_line="$(grep -n 'systemctl stop "$BACKUP_MOUNT_UNIT"' "$backup_script" | cut -d: -f1)"
((automount_stop_line < mount_stop_line))
grep -Fq 'org.gnome.World.PikaBackup1.StartBackup' "$backup_script"
grep -Fq '/usr/bin/timeshift --create --tags D --scripted --quiet' "$backup_script"
grep -Fq "printf 'MamboDot backup: %s\\n'" "$backup_script"
grep -Fq 'trap cleanup EXIT' "$backup_script"
grep -Fq '/usr/bin/umount -- "$timeshift_mount"' "$backup_script"
grep -Fq 'Conflicts=sleep.target shutdown.target' "$backup_service"
grep -Fq 'SuccessExitStatus=130' "$backup_service"
grep -Fq 'ExecStart=/usr/bin/systemctl --no-block start mambodot-backup.service' "$backup_trigger"
grep -Fq 'OnCalendar=*-*-* 18:00:00' "$backup_timer"
grep -Fq 'Persistent=false' "$backup_timer"
grep -Fq 'Unit=mambodot-backup-trigger.service' "$backup_timer"
if grep -Eq 'umount[^[:cntrl:]]+(-f|-l|--force|--lazy)' "$backup_script"; then
    echo 'backup cleanup must not force or lazy-unmount the repository' >&2
    exit 1
fi
jq -e '
    .backup_device_uuid == "dc7ae905-f48c-4945-a1d2-2d03acc0638b" and
    .btrfs_mode == "false" and
    .schedule_monthly == "false" and .schedule_weekly == "false" and
    .schedule_daily == "false" and .schedule_hourly == "false" and
    .schedule_boot == "false" and
    .count_daily == "3" and
    (.exclude | index("/home/kohkohnut-juice/**")) != null and
    (.exclude | index("/root/**")) != null
' "$timeshift_config" >/dev/null
if "$backup_script" invalid >/dev/null 2>&1; then
    echo 'backup routine should reject unknown arguments' >&2
    exit 1
fi

echo 'MamboDot checks passed'
