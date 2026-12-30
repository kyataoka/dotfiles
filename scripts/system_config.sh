#!/bin/zsh
set -e

source "$(cd "$(dirname "$0")" && pwd)/lib/common.sh"
source "$ROOT_DIR/scripts/lib/messages.sh"
source "$ROOT_DIR/scripts/lib/confirm.sh"
source "$ROOT_DIR/scripts/lib/sections.sh"

use_homebrew

###############################################################################
# Change default browser
###############################################################################

configure_default_browser() {
  # Chrome is missing when it was left out of the package selection or failed to install.
  # defaultbrowser exits with an error for a browser that is not installed, which would
  # stop this script before any setting below is applied.
  if [ -d "/Applications/Google Chrome.app" ]; then
    # if defaultbrowser is not installed, install it. and uninstall after use
    if ! command -v defaultbrowser &> /dev/null; then
      IS_DEFAULTBROWSER_INSTALLED=false
      brew install defaultbrowser
    else
      IS_DEFAULTBROWSER_INSTALLED=true
    fi

    # Set default browser to chrome
    defaultbrowser chrome

    # uninstall defaultbrowser if it was not installed
    if [ "$IS_DEFAULTBROWSER_INSTALLED" = false ]; then
      brew uninstall defaultbrowser
    fi
  else
    echo "${_MSG[chrome_missing]}"
  fi
}

###############################################################################
# Sound settings
###############################################################################

configure_sound() {
  # Set beep sound to Funky
  defaults write -g com.apple.sound.beep.sound -string "/System/Library/Sounds/Funk.aiff"
}

###############################################################################
# Appearance settings
###############################################################################

configure_appearance() {
  # Set appearance to Dark
  defaults write -g AppleInterfaceStyle -string "Dark"

  # Set icon and widget style to Dark
  defaults write -g AppleIconAppearanceTheme -string "RegularDark"
}

###############################################################################
# Computer name
###############################################################################

configure_names() {
  # Set computer name
  computer_name=$(read_config "name" "computer_name")
  sudo scutil --set ComputerName "$computer_name"

  # Set hostname
  hostname=$(read_config "name" "hostname")
  sudo scutil --set HostName "$hostname"

  # Set local hostname
  local_hostname=$(read_config "name" "local_hostname")
  sudo scutil --set LocalHostName "$local_hostname"
}

###############################################################################
# Sharing settings
###############################################################################

configure_sharing() {
  # The sharing services are turned on only when chosen in config.sh ([options] sharing = on).
  # Without that choice nothing is changed here, in either direction.
  if [ "$(read_config "options" "sharing")" = "on" ]; then
    # Set file sharing to ON
    sudo launchctl enable system/com.apple.smbd
    sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.smbd.plist || true

    # Set screen sharing to ON
    sudo launchctl enable system/com.apple.screensharing
    sudo launchctl bootstrap system /System/Library/LaunchDaemons/com.apple.screensharing.plist || true

    # Set remote login to ON
    # (the service in ssh.plist is called com.openssh.sshd)
    sudo launchctl enable system/com.openssh.sshd
    sudo launchctl bootstrap system /System/Library/LaunchDaemons/ssh.plist || true
  fi
}

###############################################################################
# AirDrop settings
###############################################################################

configure_airdrop() {
  # Allow everyone to send to this Mac with AirDrop (the default is contacts only)
  defaults write com.apple.sharingd DiscoverableMode -string "Everyone"
}

###############################################################################
# Keyboard settings
###############################################################################

configure_keyboard() {
  # Set key repeat rate
  defaults write -g KeyRepeat -float 2.0

  # Set initial key repeat delay
  defaults write -g InitialKeyRepeat -int 15

  # Set press and hold to OFF
  defaults write -g ApplePressAndHoldEnabled -bool false

  # Set automatic spelling correction to OFF
  defaults write -g NSAutomaticSpellingCorrectionEnabled -bool false

  # Set automatic capitalization to OFF
  defaults write -g NSAutomaticCapitalizationEnabled -bool false

  # Set automatic period substitution to OFF
  defaults write -g NSAutomaticPeriodSubstitutionEnabled -bool false

  # Set automatic spelling correction in web views to OFF (System Settings changes it together with the one above)
  defaults write -g WebAutomaticSpellingCorrectionEnabled -bool false

  # Use F1, F2, etc. keys as standard function keys
  defaults write -g com.apple.keyboard.fnState -bool true

  # Set keyboard navigation to ON (Tab moves focus between controls)
  defaults write -g AppleKeyboardUIMode -int 3

  # Set the globe key to show Emoji & Symbols
  defaults write com.apple.HIToolbox AppleFnUsageType -int 2
}

###############################################################################
# Japanese input settings
###############################################################################

configure_japanese_input() {
  # Set live conversion to OFF
  defaults write com.apple.inputmethod.Kotoeri JIMPrefLiveConversionKey -bool false

  # Set typo correction to OFF
  defaults write com.apple.inputmethod.Kotoeri JIMPrefAutocorrectionKey -bool false

  # Set the yen key to enter a backslash
  defaults write com.apple.inputmethod.Kotoeri JIMPrefCharacterForYenKey -int 1

  # Set the slash key to enter a slash (not a middle dot)
  defaults write com.apple.inputmethod.Kotoeri JIMPrefCharacterForSlashKey -int 1

  # Set numerals to half-width
  defaults write com.apple.inputmethod.Kotoeri JIMPrefFullWidthNumeralCharactersKey -bool false

  # Set the Shift key to switch to alphanumeric mode
  defaults write com.apple.inputmethod.Kotoeri JIMPrefShiftKeyActionKey -int 1
}

###############################################################################
# Trackpad settings
###############################################################################

configure_trackpad() {
  # Set speed of trackpad
  defaults write -g com.apple.trackpad.scaling -float 2.5

  # Set app expose to ON
  defaults write com.apple.dock showAppExposeGestureEnabled -bool true
}

###############################################################################
# Mouse settings
###############################################################################

configure_mouse() {
  # Set speed of mouse
  defaults write -g com.apple.mouse.scaling -float 2.5

  # Set speed of scrolling
  defaults write -g com.apple.scrollwheel.scaling -float 0.75

  # Set secondary click of Magic Mouse to ON
  defaults write com.apple.AppleMultitouchMouse MouseButtonMode -string "TwoButton"
  defaults write com.apple.driver.AppleBluetoothMultitouch.mouse MouseButtonMode -string "TwoButton"
}

###############################################################################
# Accessibility settings
###############################################################################

configure_accessibility() {
  # Zoom the screen by scrolling while holding Option (524288 is the Option key)
  # Writing to com.apple.universalaccess needs the Full Disk Access that install.sh checks for
  defaults write com.apple.universalaccess closeViewScrollWheelToggle -bool true
  defaults write com.apple.universalaccess closeViewScrollWheelModifiersInt -int 524288
  defaults write com.apple.AppleMultitouchTrackpad HIDScrollZoomModifierMask -int 524288
  defaults write com.apple.driver.AppleBluetoothMultitouch.trackpad HIDScrollZoomModifierMask -int 524288
}

###############################################################################
# Finder settings
###############################################################################

configure_finder() {
  # Set Finder to show all extensions
  defaults write -g AppleShowAllExtensions -bool true

  # Set Finder to show hard drives on desktop
  defaults write com.apple.finder ShowHardDrivesOnDesktop -bool true

  # Set Finder to show drives on desktop
  defaults write com.apple.finder ShowExternalHardDrivesOnDesktop -bool true

  # Set Finder to show removable media on desktop
  defaults write com.apple.finder ShowRemovableMediaOnDesktop -bool true

  # Set Finder to show mounted servers on desktop
  defaults write com.apple.finder ShowMountedServersOnDesktop -bool true

  # Set Finder to new window target to home
  defaults write com.apple.finder NewWindowTarget -string "PfHm"

  # Set Finder to Column view
  defaults write com.apple.finder FXPreferredViewStyle -string "clmv"

  # Set Finder to show status bar
  defaults write com.apple.finder ShowStatusBar -bool true

  # Set Finder to show path bar
  defaults write com.apple.finder ShowPathbar -bool true

  # Set Finder search scope to current folder
  defaults write com.apple.finder FXDefaultSearchScope -string "SCcf"

  # Set Finder to disable extension change warning
  defaults write com.apple.finder FXEnableExtensionChangeWarning -bool false

  # Set Finder to desktop group by kind
  defaults write com.apple.finder DesktopViewSettings -dict-add GroupBy "Kind"

  # Hide recent tags in the Finder sidebar
  defaults write com.apple.finder ShowRecentTags -bool false

  # Restart Finder
  killall Finder
}

###############################################################################
# Dock settings
###############################################################################

configure_dock() {
  # if dockutil is not installed, install it. and uninstall after use
  if ! command -v dockutil &> /dev/null; then
    IS_DOCKUTIL_INSTALLED=false
    brew install dockutil
  else
    IS_DOCKUTIL_INSTALLED=true
  fi

  dockutil --remove all --no-restart
  # Add applications to dock
  applications=()
  while IFS= read -r line; do
    [[ -z "$line" ]] && continue
    applications+=("$line")
  done < "$ROOT_DIR/files/dock/apps.txt"
  position=1
  for app in "${applications[@]}"; do
    # if app exists add it to the dock
    if [ -d "$app" ]; then
      dockutil --add "$app" --position $position --section apps --no-restart > /dev/null
      position=$((position + 1))
    fi
  done

  # Add directories to dock
  # The screenshot folder has to exist first: dockutil adds a missing path as a plain file
  # instead of a folder stack. It is also the screenshot location set further below.
  mkdir -p "$HOME/Documents/screenshot"
  dockutil --add "$HOME/Downloads" --position 1 --section others --view fan --display stack --sort dateadded --no-restart > /dev/null
  dockutil --add "$HOME/Documents/screenshot" --position 2 --section others --view grid --display stack --sort dateadded --no-restart > /dev/null

  # Uninstall dockutil if it was not installed
  if [ "$IS_DOCKUTIL_INSTALLED" = false ]; then
    brew uninstall dockutil
  fi

  # Set dock size
  defaults write com.apple.dock tilesize -int 36

  # Hide App Suggestions
  defaults write com.apple.dock show-recents -bool false

  # Disable auto rearrange spaces based on most recent use
  defaults write com.apple.dock mru-spaces -bool false

  # Set hot corner bottom-right to Quick Note
  defaults write com.apple.dock wvous-br-corner -int 14
  defaults write com.apple.dock wvous-br-modifier -int 0

  # Restart Dock
  killall Dock
}

###############################################################################
# Sleep settings
###############################################################################

configure_sleep() {
  # Sleep is turned off only when chosen in config.sh ([options] never_sleep = on).
  # Without that choice nothing is changed here, in either direction.
  if [ "$(read_config "options" "never_sleep")" = "on" ]; then
    # Set computer sleep to never
    sudo pmset -a sleep 0

    # Set screen saver to never start
    defaults -currentHost write com.apple.screensaver idleTime -int 0

    # Set display sleep to never
    sudo pmset -a displaysleep 0

    # Set disk sleep to never
    sudo pmset -a disksleep 0
  fi
}

###############################################################################
# Status Menu settings
###############################################################################

configure_status_menu() {
  # Show Sound in menu bar (always)
  defaults -currentHost write com.apple.controlcenter Sound -int 18

  # Hide WiFi from menu bar
  defaults -currentHost write com.apple.controlcenter WiFi -int 8

  # Hide Bluetooth from menu bar
  defaults -currentHost write com.apple.controlcenter Bluetooth -int 8

  # Hide Siri from menu bar
  defaults -currentHost write com.apple.controlcenter Siri -int 8
  defaults write com.apple.Siri StatusMenuVisible -bool false

  # Hide Spotlight from menu bar
  defaults -currentHost write com.apple.Spotlight MenuItemHidden -int 1

  # Set menu bar clock to 24-hour format with seconds
  defaults write com.apple.menuextra.clock Show24Hour -bool true
  defaults write com.apple.menuextra.clock ShowSeconds -bool true

  # Restart ControlCenter to apply changes
  killall ControlCenter
}

###############################################################################
# Window settings
###############################################################################

configure_windows() {
  # Set tiled windows to have no margins
  defaults write com.apple.WindowManager EnableTiledWindowMargins -bool false
}

###############################################################################
# Terminal settings
###############################################################################

configure_terminal() {
  # Set the default profile to Homebrew (one of the profiles that come with Terminal)
  defaults write com.apple.Terminal "Default Window Settings" -string "Homebrew"
  defaults write com.apple.Terminal "Startup Window Settings" -string "Homebrew"
}

###############################################################################
# Developer settings
###############################################################################

configure_developer() {
  # Set developer mode to ON (debugging stops asking for an administrator password each time)
  sudo DevToolsSecurity -enable
}

###############################################################################
# Other settings
###############################################################################

configure_other() {
  # Set print dialog to expanded by default
  defaults write -g PMPrintingExpandedStateForPrint -bool true

  # Set DS_Store to OFF
  defaults write com.apple.desktopservices DSDontWriteNetworkStores -bool true
  defaults write com.apple.desktopservices DSDontWriteUSBStores -bool true

  # Set screenshot location (the folder is created in the Dock settings above)
  defaults write com.apple.screencapture location -string "$HOME/Documents/screenshot"

  # Set install application updates from the App Store to ON
  sudo defaults write /Library/Preferences/com.apple.commerce AutoUpdate -bool true
}

###############################################################################
# Run the groups
###############################################################################

# Each group runs on its own (see scripts/lib/sections.sh): a failing command ends its group
# at that point, and the groups after it still run.
run_section "Default browser" configure_default_browser
run_section "Sound" configure_sound
run_section "Appearance" configure_appearance
run_section "Computer name" configure_names
run_section "Sharing" configure_sharing
run_section "AirDrop" configure_airdrop
run_section "Keyboard" configure_keyboard
run_section "Japanese input" configure_japanese_input
run_section "Trackpad" configure_trackpad
run_section "Mouse" configure_mouse
run_section "Accessibility" configure_accessibility
run_section "Finder" configure_finder
run_section "Dock" configure_dock
run_section "Sleep" configure_sleep
run_section "Status menu" configure_status_menu
run_section "Windows" configure_windows
run_section "Terminal" configure_terminal
run_section "Developer" configure_developer
run_section "Other" configure_other

if ! report_failed_sections; then
  if ! confirm "${_MSG[continue_prompt]}"; then
    exit 1
  fi
fi
