#!/usr/bin/env bash
#
# Prime a fresh macOS VM to run headless as a server / CI box.
#
# Run this as the unprivileged VM user (default "ci"), not as root: Homebrew
# refuses to install as root and the per-user `defaults` need to land in that
# user's domain. The script uses sudo for the system-level changes and assumes
# passwordless sudo (the norm for a disposable CI VM). It is idempotent.
#
# Usage: osx/init_vm.sh [target-user]

set -euo pipefail

TARGET_USER="${1:-ci}"

if [ "$(id -u)" -eq 0 ]; then
    echo "Run this as the VM user (e.g. '$TARGET_USER'), not as root." >&2
    exit 1
fi

# Safety guard: this script blanks the login password, enables passwordless sudo
# and auto-login, and disables Gatekeeper. Refuse to run outside a VM so it can
# never wreck a real machine. kern.hv_vmm_present is 1 inside a guest, and Apple
# Virtualization guests report an hw.model of VirtualMac*.
is_vm() {
    if [ "$(sysctl -n kern.hv_vmm_present 2>/dev/null)" = "1" ]; then
        return 0
    fi
    case "$(sysctl -n hw.model 2>/dev/null)" in
        VirtualMac*|VMware*|VirtualBox*|Parallels*|QEMU*) return 0 ;;
    esac
    return 1
}

if ! is_vm; then
    echo "Refusing to run: this is not a VM (hw.model=$(sysctl -n hw.model 2>/dev/null), kern.hv_vmm_present=$(sysctl -n kern.hv_vmm_present 2>/dev/null))." >&2
    echo "It makes destructive, security-reducing changes meant only for a disposable VM." >&2
    exit 1
fi

log() { printf '\n==> %s\n' "$1"; }

# Blanking the login password later breaks sudo, because macOS rejects an empty
# password for authentication. Grant passwordless sudo first, while the current
# password can still authenticate this command, so sudo keeps working after.
log "Granting $TARGET_USER passwordless sudo"
sudoers_tmp="$(mktemp)"
echo "$TARGET_USER ALL=(ALL) NOPASSWD: ALL" > "$sudoers_tmp"
if sudo visudo -cf "$sudoers_tmp" >/dev/null; then
    sudo install -m 0440 -o root -g wheel "$sudoers_tmp" "/etc/sudoers.d/$TARGET_USER"
else
    echo "  Generated sudoers file failed validation, not installing." >&2
fi
rm -f "$sudoers_tmp"

log "Disabling sleep and idle power saving"
sudo pmset -a sleep 0 displaysleep 0 disksleep 0
sudo pmset -a powernap 0 hibernatemode 0 autopoweroff 0 standby 0 || true
sudo systemsetup -setrestartfreeze on || true
sudo systemsetup -setrestartpowerfailure on || true

log "Disabling Spotlight indexing"
sudo mdutil -a -i off || true

log "Disabling automatic software updates and background downloads"
sudo softwareupdate --schedule off || true
sudo defaults write /Library/Preferences/com.apple.SoftwareUpdate AutomaticCheckEnabled -bool false
sudo defaults write /Library/Preferences/com.apple.SoftwareUpdate AutomaticDownload -bool false
sudo defaults write /Library/Preferences/com.apple.SoftwareUpdate AutomaticallyInstallMacOSUpdates -bool false
sudo defaults write /Library/Preferences/com.apple.SoftwareUpdate ConfigDataInstall -bool false
sudo defaults write /Library/Preferences/com.apple.SoftwareUpdate CriticalUpdateInstall -bool false
sudo defaults write /Library/Preferences/com.apple.commerce AutoUpdate -bool false
defaults write com.apple.commerce AutoUpdate -bool false

log "Disabling wallpaper, dynamic backgrounds and the screen saver"
defaults -currentHost write com.apple.screensaver idleTime -int 0
defaults write com.apple.screensaver askForPassword -int 0
defaults write com.apple.universalaccess reduceTransparency -bool true
# A static wallpaper stops idleassetsd downloading aerial video on a headless box.
solid="/System/Library/Desktop Pictures/Solid Colors/Black.png"
[ -f "$solid" ] && osascript -e "tell application \"System Events\" to set picture of every desktop to \"$solid\"" 2>/dev/null || true

log "Quieting Time Machine, Siri, crash dialogs and quarantine"
sudo tmutil disable || true
defaults write com.apple.TimeMachine DoNotOfferNewDisksForBackup -bool true
defaults write com.apple.assistant.support "Assistant Enabled" -bool false
defaults write com.apple.Siri StatusMenuVisible -bool false
# Never pop a crash reporter window that blocks a build waiting on a click.
defaults write com.apple.CrashReporter DialogType none
# Don't quarantine downloaded/built artifacts (no "are you sure you want to open").
defaults write com.apple.LaunchServices LSQuarantine -bool false
# Keep background CI processes from being throttled by App Nap.
defaults write NSGlobalDomain NSAppSleepDisabled -bool true
defaults write com.apple.frameworks.diskimages skip-verify -bool true
defaults write com.apple.frameworks.diskimages skip-verify-locked -bool true
defaults write com.apple.frameworks.diskimages skip-verify-remote -bool true
# Run unsigned/unnotarised CI binaries without Gatekeeper prompts. Security
# tradeoff that is only acceptable on an isolated, disposable VM.
sudo spctl --master-disable || true

# A freshly built binary is slow on its first run because syspolicyd assesses it
# with Gatekeeper and XProtect scans its new cdhash for malware. Adding the
# spawning terminal to the Developer Tools exemption makes syspolicyd skip that
# assessment for everything it launches, which kills the multi-second first-run
# delay even with SIP and Gatekeeper enabled. It registers the terminal that
# runs this script, so run init_vm.sh from the terminal the builds run under.
log "Exempting this terminal from the per-exec Gatekeeper/XProtect scan"
sudo spctl developer-mode enable-terminal \
    || echo "  Could not enable developer-mode (run init_vm.sh from a terminal)." >&2

# Finder is always present and is not a persistent-app, so only Safari and
# Terminal are added. Resetting the arrays first makes re-runs converge.
log "Trimming the Dock and hiding desktop widgets"

add_dock_app() {
    local p
    for p in "$@"; do
        if [ -d "$p" ]; then
            defaults write com.apple.dock persistent-apps -array-add "<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>$p</string><key>_CFURLStringType</key><integer>0</integer></dict></dict></dict>"
            return 0
        fi
    done
    echo "  no app found at: $*" >&2
}

defaults write com.apple.dock persistent-apps -array
defaults write com.apple.dock persistent-others -array
add_dock_app /Applications/Safari.app /System/Applications/Safari.app
add_dock_app /System/Applications/Utilities/Terminal.app /Applications/Utilities/Terminal.app

defaults write com.apple.WindowManager StandardHideWidgets -bool true
defaults write com.apple.WindowManager StageManagerHideWidgets -bool true

killall Dock 2>/dev/null || true

log "Disabling natural scroll direction"
defaults write NSGlobalDomain com.apple.swipescrolldirection -bool false

# Installing the Command Line Tools can steal the active developer directory
# from a full Xcode install, so let the operator decide.
log "Xcode Command Line Tools"
echo "  Answer 'y' ONLY if you do not want to use a full Xcode on this VM."
echo "  To use full Xcode instead, answer 'n', install Xcode, then run:"
echo "    sudo xcode-select -s /Applications/Xcode.app/Contents/Developer"
if xcode-select -p >/dev/null 2>&1; then
    echo "  Active developer directory: $(xcode-select -p)"
fi
reply="n"
if [ -t 0 ]; then
    read -r -p "  Install the Command Line Tools? [y/N] " reply || reply="n"
fi
if [[ "$reply" =~ ^[Yy] ]]; then
    if xcode-select -p >/dev/null 2>&1; then
        echo "  Developer tools already active, skipping."
    else
        xcode-select --install || true
        echo "  Complete the installer dialog. Waiting for it to finish..."
        until xcode-select -p >/dev/null 2>&1; do sleep 5; done
    fi
elif ! xcode-select -p >/dev/null 2>&1; then
    echo "  No developer tools active. Install Xcode and select it before using brew." >&2
fi

# Developer mode plus _developer group membership lets the user run developer
# tools (e.g. XCUITests) without an authentication prompt.
log "Enabling developer mode and adding $TARGET_USER to the _developer group"
sudo DevToolsSecurity -enable
dseditgroup -o checkmember -m "$TARGET_USER" _developer >/dev/null 2>&1 || \
    sudo dseditgroup -o edit -a "$TARGET_USER" -t user _developer

# macOS prompts for a password to let testmanagerd enable UI automation before
# UI tests and re-prompts after every reboot. This grants it permanently so
# XCUITests run unattended.
log "Enabling UI automation without authentication"
sudo automationmodetool enable-automationmode-without-authentication \
    || echo "  Could not enable automation mode (run it from within a GUI session)." >&2

# Tests launched over SSH need the login keychain open without a prompt. A login
# password change does not re-key the keychain, so we re-key it to an empty
# password separately. SSH sessions never run loginwindow and the unlock state
# is per-session, so we also enable GUI auto-login to keep a logged-in session
# (and its unlocked keychain) alive across reboots. Unlocking in-session first
# avoids the "User interaction is not allowed" error over SSH.
log "Removing the login password and unlocking the keychain for $TARGET_USER"

keychain="$HOME/Library/Keychains/login.keychain-db"
[ -f "$keychain" ] || keychain="$HOME/Library/Keychains/login.keychain"

old_pass=""
if [ -t 0 ]; then
    read -r -s -p "  Current login password for $TARGET_USER (blank if none): " old_pass || old_pass=""
    echo
fi

if security unlock-keychain -p "$old_pass" "$keychain" 2>/dev/null; then
    security set-keychain-password -o "$old_pass" -p "" "$keychain"
    security set-keychain-settings "$keychain"
    sudo dscl . -passwd "/Users/$TARGET_USER" "" \
        || echo "  Could not blank the account password (password policy?)." >&2
    sudo sysadminctl -autologin set -userName "$TARGET_USER" -password "" 2>/dev/null \
        || echo "  Could not enable auto-login (needs FileVault off, Ventura or later)." >&2
else
    echo "  Could not unlock the keychain with that password. Skipping keychain setup." >&2
fi

# Each SSH session is its own login session and does not inherit the GUI
# session's unlocked keychain, so unlock it on entry. The blank password means
# no secret is stored here.
log "Installing /etc/ssh/sshrc to unlock the keychain on each SSH session"
sshrc=/etc/ssh/sshrc
sshrc_marker="# init_vm: unlock login keychain"
if ! sudo grep -qF "$sshrc_marker" "$sshrc" 2>/dev/null; then
    sudo tee -a "$sshrc" >/dev/null <<EOF
$sshrc_marker
if [ "\$USER" = "$TARGET_USER" ]; then
    security unlock-keychain -p '' "\$HOME/Library/Keychains/login.keychain-db" 2>/dev/null || true
fi
EOF
fi

log "Installing Homebrew"
if ! [ -x "$(command -v brew)" ]; then
    NONINTERACTIVE=1 bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
fi
export HOMEBREW_HOME="/usr/local"
[ -d "/opt/homebrew" ] && export HOMEBREW_HOME="/opt/homebrew"
eval "$($HOMEBREW_HOME/bin/brew shellenv)"

log "Installing Homebrew bash"
brew install bash

brew_bash="$(brew --prefix)/bin/bash"
log "Setting $brew_bash as the login shell for $TARGET_USER"
grep -qxF "$brew_bash" /etc/shells || echo "$brew_bash" | sudo tee -a /etc/shells > /dev/null
current_shell="$(dscl . -read "/Users/$TARGET_USER" UserShell 2>/dev/null | awk '{print $2}')"
[ "$current_shell" = "$brew_bash" ] || sudo chsh -s "$brew_bash" "$TARGET_USER"

log "VM primed. Reboot to apply all settings."

# kern.hv_support is 1 when Apple's Hypervisor framework is available. Inside a
# guest that means nested virtualization is enabled (needs an M3+ host, or VT-x
# exposed on Intel).
log "Checking nested (hardware) virtualization support"
hv_support="$(sysctl -n kern.hv_support 2>/dev/null || echo 0)"
if [ "$hv_support" = "1" ]; then
    echo "  nested virtualization: ENABLED (kern.hv_support=1)"
else
    echo "  nested virtualization: NOT available (kern.hv_support=${hv_support:-unknown})"
fi
