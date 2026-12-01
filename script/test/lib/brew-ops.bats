#!/usr/bin/env bats

setup() {
  load '../test_helper'

  export LOGFILE="$BATS_TEST_TMPDIR/brew-ops.log"
  export CALLS="$BATS_TEST_TMPDIR/brew-calls"
  : > "$LOGFILE"
  : > "$CALLS"
  OUTDATED_CASKS=""
  CASK_NEEDS_SUDO=""

  substep_start() { :; }
  substep_stop() { :; }
  substep_mark_dirty() { :; }
  substep_log_info() { :; }
  substep_log_success() { :; }
  substep_log_warn() { :; }
  run_with_substep_streaming_spinner() { shift 2; "$@"; }
  # Drop `-q -a <log>` and call through, so the brew stub below still runs.
  script() { shift 3; "$@"; }

  source "$DOTFILES_ROOT/script/lib/brew-ops.sh"
}

# Records every brew call with the auto-updates opt-out and askpass it saw.
brew() {
  case "$1" in
    --cache) echo "$BATS_TEST_TMPDIR/cache"; return ;;
    outdated) printf '%s' "$OUTDATED_CASKS"; return ;;
  esac
  printf '%s [no_auto=%s askpass=%s]\n' "$*" \
    "${HOMEBREW_NO_UPGRADE_AUTO_UPDATES_CASKS:-}" "${SUDO_ASKPASS:-}" >> "$CALLS"
  # Simulate a cask whose sudo call fails under the askpass guard.
  [[ -n "$CASK_NEEDS_SUDO" && "$*" == *--cask* && -n "${SUDO_ASKPASS:-}" ]] && return 1
  return 0
}

@test "spinner mode upgrades formulae without confirmation" {
  VERBOSE=false

  brew_run_upgrade

  run cat "$CALLS"
  [ "$output" = "upgrade --formula --yes [no_auto=1 askpass=/usr/bin/false]" ]
}

@test "spinner mode upgrades outdated casks behind the spinner" {
  VERBOSE=false
  OUTDATED_CASKS=$'zettlr\n'

  brew_run_upgrade

  run cat "$CALLS"
  [ "${#lines[@]}" -eq 2 ]
  [ "${lines[0]}" = "upgrade --formula --yes [no_auto=1 askpass=/usr/bin/false]" ]
  [ "${lines[1]}" = "upgrade --cask --yes [no_auto=1 askpass=/usr/bin/false]" ]
}

@test "spinner mode retries casks in the foreground when they need sudo" {
  VERBOSE=false
  OUTDATED_CASKS=$'visual-studio-code\n'
  CASK_NEEDS_SUDO=1

  brew_run_upgrade

  run cat "$CALLS"
  [ "${#lines[@]}" -eq 3 ]
  [ "${lines[1]}" = "upgrade --cask --yes [no_auto=1 askpass=/usr/bin/false]" ]
  [ "${lines[2]}" = "upgrade --cask --yes [no_auto=1 askpass=]" ]
}

@test "verbose mode upgrades everything without confirmation" {
  VERBOSE=true

  brew_run_upgrade

  run cat "$CALLS"
  [ "$output" = "upgrade --yes [no_auto=1 askpass=]" ]
}
