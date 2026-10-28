#!/usr/bin/env bash
#
# Builds and runs Kaizen in a simulator.
#
#   scripts/sim.sh [--tab weight|train] [--lang de|en] [--reset] [--no-sample-data] [--console]
#
# --lang runs Kaizen in that language without changing the simulator's own,
# as the per-app Language row in Settings would.
#
# The simulator is where the demo history lives: a debug build there seeds ~120
# days of sample weights, so the screens have something to show. A build on the
# phone starts empty on purpose — see LaunchOptions.

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

LAUNCH_ARGS=()
CONSOLE=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --tab) LAUNCH_ARGS+=(-startTab "${2:?--tab needs a name}"); shift 2 ;;
        --lang) LAUNCH_ARGS+=(-AppleLanguages "(${2:?--lang needs a language})"); shift 2 ;;
        --reset) LAUNCH_ARGS+=(-resetData); shift ;;
        --no-sample-data) LAUNCH_ARGS+=(-noSampleData); shift ;;
        --console) CONSOLE=1; shift ;;
        -h|--help) sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) fail "Unknown argument: $1" ;;
    esac
done

if ! has_eligible_simulator_destination; then
    platform_download_hint
    exit 1
fi

read -r UDID SIMULATOR_NAME <<<"$(resolve_simulator)"
step "Building for $SIMULATOR_NAME"

DERIVED="$BUILD_DIR/sim"
xcodebuild \
    -project "$PROJECT" \
    -scheme "$SCHEME" \
    -configuration Debug \
    -destination "platform=iOS Simulator,id=$UDID" \
    -derivedDataPath "$DERIVED" \
    build \
    | grep -E "error:|BUILD" || true

APP="$DERIVED/Build/Products/Debug-iphonesimulator/Kaizen.app"
[[ -d "$APP" ]] || fail "Build produced no app at $APP"

step "Booting $SIMULATOR_NAME"
# Open the UI first, then wait for the boot to finish. Installing into a
# half-booted device fails in ways that read as a signing or build problem.
#
# Not fatal: the install and launch below work on a headless device, which is
# all the tests need. But it must not be silent — a simulator that never
# appears while the script prints "Running" is the whole bug this once hid.
open_simulator_ui || warn "Could not open the simulator UI — the app will still run, but headlessly. Run scripts/doctor.sh."
xcrun simctl boot "$UDID" >/dev/null 2>&1 || true   # already booted is fine
xcrun simctl bootstatus "$UDID" -b >/dev/null 2>&1 || fail "Simulator $SIMULATOR_NAME would not boot."

step "Installing"
xcrun simctl install "$UDID" "$APP"

step "Launching${LAUNCH_ARGS[*]:+ with ${LAUNCH_ARGS[*]}}"
# ${arr[@]+"${arr[@]}"} rather than "${arr[@]}": macOS ships bash 3.2, where
# expanding an empty array under `set -u` is an "unbound variable" error. Running
# with no flags at all is the common case, so the plain form breaks every time.
if [[ $CONSOLE -eq 1 ]]; then
    xcrun simctl launch --console-pty "$UDID" "$BUNDLE_ID" ${LAUNCH_ARGS[@]+"${LAUNCH_ARGS[@]}"}
else
    xcrun simctl launch "$UDID" "$BUNDLE_ID" ${LAUNCH_ARGS[@]+"${LAUNCH_ARGS[@]}"} >/dev/null
    ok "Running on $SIMULATOR_NAME"
fi
