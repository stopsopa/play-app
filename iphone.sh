#
# Builds the sanemp3 app and installs it on iPhones connected to this mac (cable or wifi).
# Created to have the whole "release to my phones" in one command (xx iphone) instead of
# opening Xcode, picking the device and pressing Run for each phone separately.
#
# Steps:
#   1. ask Xcode (xcrun devicectl) for known devices, keep physical iOS ones which are reachable now
#   2. pick the target: from the argument, or with the menu bash/prompt/radio.sh
#      (first option "all" is added when more than one phone is connected)
#   3. for each picked phone: xcodebuild for that phone, then install the built .app on it
#   4. print summary, exit code 1 if any phone failed
#
# Things worth knowing:
#   - the build is done per phone (-destination id=...) with -allowProvisioningUpdates on purpose:
#     this is what lets Xcode register a new phone in the provisioning profile and refresh the profile.
#     Second and next builds are incremental, so it costs almost nothing.
#   - Debug configuration and default DerivedData, the same Xcode uses, so check.provision.sh
#     finds the profile of the app built here
#   - a phone is "connected" when its tunnelState is other than "unavailable".
#     If the phone is plugged in but not listed: unlock it and confirm "Trust this computer"
#   - in the menu space scans for phones again (phone just plugged in / unlocked), only enter selects
#   - two kinds of phones, because Xcode 27 works only with iOS 17 and newer:
#       iOS 17+   : found with xcrun devicectl, built for that phone, installed with devicectl
#       older     : (e.g. iPhone 8 with iOS 16) invisible for Xcode 27. Found with ios-deploy (cable only),
#                   built with older Xcode which still has them as destination (and so is able to add
#                   the phone to the provisioning profile), installed with ios-deploy.
#                   Needs: brew install ios-deploy (without it such phones are just not listed)
#                   and Xcode 26.5 in /Applications/Xcode-26.5.app, other location with env var:
#                   LEGACY_DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer /bin/bash iphone.sh
#   - the app is only installed, not launched
#   - requires Xcode with its command line tools (xcrun devicectl, xcodebuild, python3)
#
# Examples (can be called from any directory):
#
#   # menu with connected phones, enter installs on the selected one (default "all" when more than one)
#   /bin/bash iphone.sh
#
#   # all connected phones, no menu
#   /bin/bash iphone.sh all
#
#   # one phone by its name or UDID (as shown in the menu or by --list), no menu
#   /bin/bash iphone.sh iPhone14
#   /bin/bash iphone.sh 00008120-0009093C2208201E
#
#   # only print connected phones, nothing is built
#   /bin/bash iphone.sh --list
#
#   # no terminal (CI, piped): no menu, the default is taken - all connected phones
#   /bin/bash iphone.sh < /dev/null
#

_SHELL="$(ps -p $$ -o comm=)"; # bash || sh || zsh
_SHELL="$(basename ${_SHELL//-/})"
case ${_SHELL} in
  zsh)
    _DIR="$( cd "$( dirname "${(%):-%x}" )" && pwd -P )"
    _0="$( basename "${(%):-%N}" )"
    _SCRIPT="${(%):-%N}"
    _BINARY="/bin/zsh"
    ;;
  sh)
    # be carefull this will not work when sourcing this file in sh shell
    # will though work when called /bin/sh my_script.sh from any shell
    _DIR="$( cd "$( dirname "${0}" )" && pwd -P )"
    _0="$( basename "${0}" )"
    _SCRIPT="${0}"
    _BINARY="/bin/sh"
    ;;
  *)
    _DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd -P )"
    _0="$( basename "${BASH_SOURCE[0]}" )"
    _SCRIPT="${BASH_SOURCE[0]}"
    _BINARY="/bin/bash"
    ;;
esac
_PWD="$(pwd)"

GRAY=$'\033[38;5;244m'
RED=$'\033[31m'
GREEN=$'\033[32m'
YELLOW=$'\033[33m'
BOLD=$'\033[1m'
RESET=$'\033[0m'

PROJECT="${_DIR}/sanemp3/sanemp3.xcodeproj"
SCHEME="sanemp3"
CONFIGURATION="Debug"
# Xcode used to build for phones with iOS older than 17 (active Xcode 27+ doesn't see them), see comment at the top
LEGACY_DEVELOPER_DIR="${LEGACY_DEVELOPER_DIR:-/Applications/Xcode-26.5.app/Contents/Developer}"

# "all", name or UDID of the phone, "--list", or empty = ask with the menu
TARGET="${1}"

# ---------- 1. connected phones ----------

DEVICES_JSON="$(mktemp -t iphone_devices)"
# output of ios-deploy --detect: phones with iOS older than 17, invisible for devicectl
LEGACY_JSON="$(mktemp -t iphone_legacy)"

function cleanup {
  rm -f "${DEVICES_JSON}" "${LEGACY_JSON}"
}
trap cleanup EXIT

UDIDS=()
NAMES=()
LABELS=()
# how to build for and install on given phone: "devicectl" (iOS 17+) or "ios-deploy" (older)
METHODS=()
# phones Xcode knows but can't reach now - only to explain why they are not on the list
OFFLINE=""
COUNT="0"

# Asks Xcode for devices and fills UDIDS / NAMES / LABELS / COUNT (connected) and OFFLINE (known, not reachable).
# Called again every time the list is refreshed from the menu.
function scan_devices {
  local DEVICECTL_OUTPUT
  local DEVICES
  local UDID NAME MODEL OS STATE METHOD

  if ! DEVICECTL_OUTPUT="$(xcrun devicectl list devices --json-output "${DEVICES_JSON}" 2>&1)"; then
    cat <<EEE >&2
${DEVICECTL_OUTPUT}
${0} error: xcrun devicectl list devices failed, is Xcode installed?
EEE
    exit 1
  fi

  # Phones with iOS older than 17: Xcode 27 doesn't list them anywhere, ios-deploy still finds them (cable only).
  # Stream of json objects, one per detected device.
  : > "${LEGACY_JSON}"
  if command -v ios-deploy > /dev/null 2>&1; then
    ios-deploy --detect --json --no-wifi --timeout 2 > "${LEGACY_JSON}" 2> /dev/null
  fi

  # one line per physical iOS device:
  #   UDID <tab> name <tab> model <tab> iOS version <tab> tunnelState <tab> method (devicectl | ios-deploy)
  # ("?" instead of missing values, because empty fields would be swallowed by read with tab as IFS)
  if ! DEVICES="$(python3 - "${DEVICES_JSON}" "${LEGACY_JSON}" <<'EEE'
import json, sys

with open(sys.argv[1]) as f:
    data = json.load(f)

seen = set()

def emit(fields):
    print("\t".join((str(x).replace("\t", " ") if x else "?") for x in fields))

for d in data.get("result", {}).get("devices", []):
    hp = d.get("hardwareProperties", {})
    dp = d.get("deviceProperties", {})
    cp = d.get("connectionProperties", {})
    if hp.get("reality") != "physical" or hp.get("platform") != "iOS":
        continue
    seen.add(hp.get("udid"))
    emit([
        hp.get("udid"),
        dp.get("name"),
        hp.get("marketingName"),
        dp.get("osVersionNumber"),
        cp.get("tunnelState"),
        "devicectl",
    ])

# output of ios-deploy: json objects one after another (not an array)
with open(sys.argv[2]) as f:
    text = f.read()

decoder = json.JSONDecoder()
pos = 0
while True:
    start = text.find("{", pos)
    if start == -1:
        break
    try:
        event, pos = decoder.raw_decode(text, start)
    except ValueError:
        break
    d = event.get("Device") or {}
    udid = d.get("DeviceIdentifier")
    if event.get("Event") != "DeviceDetected" or not udid or udid in seen:
        continue
    if d.get("DeviceClass") not in ("iPhone", "iPad", "iPod"):
        continue
    # iOS 17 and newer belong to devicectl, even when it is not able to reach them right now
    # (no apostrophes in this python: bash 3.2 breaks on unbalanced quote in heredoc inside command substitution)
    try:
        if int(str(d.get("ProductVersion", "")).split(".")[0]) >= 17:
            continue
    except ValueError:
        continue
    seen.add(udid)
    emit([udid, d.get("DeviceName"), d.get("modelName"), d.get("ProductVersion"), "connected", "ios-deploy"])
EEE
  )"; then
    echo "${0} error: could not parse list of devices, DEVICES_JSON=>${DEVICES_JSON}<" >&2
    exit 1
  fi

  UDIDS=()
  NAMES=()
  LABELS=()
  METHODS=()
  OFFLINE=""

  while IFS=$'\t' read -r UDID NAME MODEL OS STATE METHOD; do
    if [[ -z "${UDID}" ]]; then
      continue
    fi
    if [[ "${STATE}" == "unavailable" ]]; then
      OFFLINE="${OFFLINE}  ${NAME} (${MODEL}, iOS ${OS}) ${UDID}"$'\n'
    else
      UDIDS+=("${UDID}")
      NAMES+=("${NAME}")
      LABELS+=("${NAME} (${MODEL}, iOS ${OS})")
      METHODS+=("${METHOD}")
    fi
  done <<< "${DEVICES}"

  COUNT="${#UDIDS[@]}"
}

# Explains (stderr) why there is nothing to pick from
function print_no_phones {
  cat <<EEE >&2
${YELLOW}
no connected iPhone found, known but not connected:
${OFFLINE:-  (none)
}
plug the phone in (or have it in the same wifi), unlock it and confirm "Trust this computer"
${RESET}
EEE
}

scan_devices

if [[ "${TARGET}" == "--list" ]]; then
  for ((I = 0; I < COUNT; I++)); do
    echo "${UDIDS[I]}  ${LABELS[I]}"
  done
  if [[ -n "${OFFLINE}" ]]; then
    cat <<EEE >&2
${GRAY}
known but not connected:
${OFFLINE}${RESET}
EEE
  fi
  exit 0
fi

# ---------- 2. pick the target ----------

# value returned by the menu when space is pressed: scan for phones again and show the menu again
REFRESH="__refresh__"

if [[ -n "${TARGET}" ]]; then
  if [[ "${COUNT}" == "0" ]]; then
    print_no_phones
    echo "${0} error: no connected iPhone found" >&2
    exit 1
  fi
else
  while true; do
    if [[ "${COUNT}" == "0" ]]; then
      print_no_phones

      # nobody to ask (CI, piped) - nothing more to do
      if ! [[ -t 0 ]]; then
        echo "${0} error: no connected iPhone found" >&2
        exit 1
      fi

      echo "${GRAY} space scan again   any other key exit${RESET}"
      KEY=""
      IFS= read -rsn1 KEY
      if [[ "${KEY}" != " " ]]; then
        echo "${0} error: no connected iPhone found" >&2
        exit 1
      fi

      echo "${GRAY}scanning...${RESET}"
      scan_devices
      continue
    fi

    LIST=""
    if [[ "${COUNT}" -gt 1 ]]; then
      LIST="all:all ${COUNT} connected phones"$'\n'
    fi
    for ((I = 0; I < COUNT; I++)); do
      LIST="${LIST}${UDIDS[I]}:${LABELS[I]}"$'\n'
    done

    echo "Install ${SCHEME} on:"

    if ! TARGET="$(/bin/bash "${_DIR}/bash/prompt/radio.sh" --list <(printf '%s' "${LIST}") --space "${REFRESH}" --space-label "scan again")"; then
      echo "${0} error: no phone selected" >&2
      exit 1
    fi

    if [[ "${TARGET}" != "${REFRESH}" ]]; then
      break
    fi

    TARGET=""
    echo "${GRAY}scanning...${RESET}"
    scan_devices
  done
fi

# indexes (in UDIDS / NAMES / LABELS) of phones to install on
SELECTED=()

if [[ "${TARGET}" == "all" ]]; then
  for ((I = 0; I < COUNT; I++)); do
    SELECTED+=("${I}")
  done
else
  for ((I = 0; I < COUNT; I++)); do
    if [[ "${UDIDS[I]}" == "${TARGET}" || "${NAMES[I]}" == "${TARGET}" ]]; then
      SELECTED+=("${I}")
    fi
  done
fi

if [[ "${#SELECTED[@]}" == "0" ]]; then
  cat <<EEE >&2
connected:
$(/bin/bash "${_DIR}/${_0}" --list 2>&1)

${0} error: phone not found among connected ones (expected "all", name or UDID), TARGET=>${TARGET}<
EEE
  exit 1
fi

# ---------- 3. build and install ----------

SUMMARY=""
FAILED="0"

for I in "${SELECTED[@]}"; do
  UDID="${UDIDS[I]}"
  LABEL="${LABELS[I]}"
  METHOD="${METHODS[I]}"

  XCODEBUILD=(xcodebuild)

  if [[ "${METHOD}" == "ios-deploy" ]]; then
    # Active Xcode (27+) doesn't know this phone at all, so it can't add it to the provisioning profile
    # and install fails with "A valid provisioning profile for this executable was not found".
    # Older Xcode still has it as a destination, so the build is done with that one.
    if ! [[ -x "${LEGACY_DEVELOPER_DIR}/usr/bin/xcodebuild" ]]; then
      echo "${0} error: Xcode for phones with iOS older than 17 not found, LEGACY_DEVELOPER_DIR=>${LEGACY_DEVELOPER_DIR}<" >&2
      SUMMARY="${SUMMARY}  ${RED}no old Xcode  ${RESET} ${LABEL}"$'\n'
      FAILED="1"
      continue
    fi
    XCODEBUILD=(env "DEVELOPER_DIR=${LEGACY_DEVELOPER_DIR}" xcodebuild)
  fi

  cat <<EEE

${BOLD}==> ${LABEL} ${UDID}${RESET}
${GRAY}building ${SCHEME} (${CONFIGURATION})...${RESET}
EEE

  XCODE_ARGS=(
    -project "${PROJECT}"
    -scheme "${SCHEME}"
    -configuration "${CONFIGURATION}"
    -destination "id=${UDID}"
    # how long (sec) to wait for the phone, e.g. when it is locked - default of xcodebuild is 60
    -destination-timeout 20
    -allowProvisioningUpdates
  )

  if ! "${XCODEBUILD[@]}" "${XCODE_ARGS[@]}" -quiet build; then
    SUMMARY="${SUMMARY}  ${RED}build failed  ${RESET} ${LABEL}"$'\n'
    FAILED="1"
    continue
  fi

  # where xcodebuild has put the .app for this phone
  SETTINGS="$("${XCODEBUILD[@]}" "${XCODE_ARGS[@]}" -showBuildSettings 2>/dev/null)"
  PRODUCTS_DIR="$(printf '%s\n' "${SETTINGS}" | sed -n 's/^ *BUILT_PRODUCTS_DIR = //p' | head -n 1)"
  PRODUCT_NAME="$(printf '%s\n' "${SETTINGS}" | sed -n 's/^ *FULL_PRODUCT_NAME = //p' | head -n 1)"
  APP="${PRODUCTS_DIR}/${PRODUCT_NAME}"

  if [[ -z "${PRODUCTS_DIR}" || -z "${PRODUCT_NAME}" || ! -d "${APP}" ]]; then
    echo "${0} error: built app not found, APP=>${APP}<" >&2
    SUMMARY="${SUMMARY}  ${RED}app not found ${RESET} ${LABEL}"$'\n'
    FAILED="1"
    continue
  fi

  echo "${GRAY}installing ${APP}...${RESET}"

  if [[ "${METHOD}" == "ios-deploy" ]]; then
    ios-deploy --id "${UDID}" --bundle "${APP}" --no-wifi
  else
    xcrun devicectl device install app --device "${UDID}" "${APP}"
  fi

  if [[ "${?}" == "0" ]]; then
    SUMMARY="${SUMMARY}  ${GREEN}installed     ${RESET} ${LABEL}"$'\n'
  else
    SUMMARY="${SUMMARY}  ${RED}install failed${RESET} ${LABEL}"$'\n'
    FAILED="1"
  fi
done

# ---------- 4. summary ----------

cat <<EEE

${BOLD}Summary:${RESET}
${SUMMARY}
EEE

if [[ "${FAILED}" == "1" ]]; then
  echo "${0} error: not all phones were updated, see above" >&2
  exit 1
fi
