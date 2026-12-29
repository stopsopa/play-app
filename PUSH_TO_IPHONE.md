# Pushing the app to iPhones (`xx iphone`)

How `sanemp3` gets from this repository onto real phones, without opening Xcode.
Everything is in one script: [iphone.sh](iphone.sh), exposed in the `xx` menu ([xx.ts](xx.ts)) as `iphone`.

## Usage

Run from the root of the repository:

| Command | What it does |
| --- | --- |
| `xx iphone` | menu with connected phones, **enter** installs on the selected one |
| `xx iphone all` | all connected phones, no menu |
| `xx iphone iPhone14` | one phone by its name, no menu |
| `xx iphone a7f2154bd9d07329aec0c19e67f315a9b866380f` | one phone by its UDID, no menu |
| `xx iphone --list` | only prints connected phones (UDID + name), nothing is built |

`xx iphone ...` is the same as `/bin/bash iphone.sh ...`.

### The menu

Drawn by [bash/prompt/radio.sh](bash/prompt/radio.sh):

```
Install sanemp3 on:

 ○ all                                         all 2 connected phones
 ○ 00008120-0009093C2208201E                   iPhone14 (iPhone 14 Pro, iOS 27.0.1)
 ○ a7f2154bd9d07329aec0c19e67f315a9b866380f    iPhone8 (iPhone 8, iOS 16.7.16)

 ↑/↓ move   ←/→ first/last   space scan again   enter select   esc exit
```

- **space** scans for phones again and shows the menu again (phone just plugged in or unlocked)
- **enter** carries on with the selected option
- **esc** exits, nothing is built
- `all` is offered (first, so it is the default) only when more than one phone is connected
- no phone connected: the script explains it and waits, **space** scans again, any other key exits
- no terminal (CI, piped, `< /dev/null`): no menu, the default is taken (`all`, or the only phone)

## What happens

1. **Detect** connected phones (two sources, see below).
2. **Pick** the target: argument or the menu.
3. For each picked phone: **build** with `xcodebuild` for that phone, then **install** the built `.app`.
4. **Summary** per phone (`installed` / `build failed` / `install failed`...), exit code 1 if any phone failed.
   One failing phone doesn't stop the others.

The app is only installed, not launched.

## Two kinds of phones

The active Xcode on this mac is 27.x, and Xcode 27 works only with phones running **iOS 17 or newer**.
Older phones don't exist for it: not in `xcrun devicectl`, not in `xcrun xctrace list devices`, not as a
destination of `xcodebuild`, although Finder shows them. So the script has two paths:

| | iOS 17 and newer (e.g. iPhone 14 Pro) | older (e.g. iPhone 8, iOS 16.7) |
| --- | --- | --- |
| detected with | `xcrun devicectl list devices` | `ios-deploy --detect` |
| connection | cable or wifi | cable only |
| built with | active Xcode (`xcode-select -p`) | Xcode 26.5 (`LEGACY_DEVELOPER_DIR`) |
| installed with | `xcrun devicectl device install app` | `ios-deploy --bundle` |

Details:

- **iOS 17+**: a phone counts as connected when its `tunnelState` reported by `devicectl` is other than
  `unavailable`. Phones Xcode knows but can't reach are printed as "known but not connected".
- **Older**: only phones with iOS major version below 17 are taken from `ios-deploy`, the rest belongs to
  `devicectl`.
- **Why older Xcode for the build** (not just "build for any iOS device" with Xcode 27): the app is signed
  with a provisioning profile which lists the phones allowed to run it. Xcode adds a phone to the profile
  only when it builds *for that phone*, and Xcode 27 can't target an iOS 16 phone. Result of trying anyway:
  `Error 0xe8008015: A valid provisioning profile for this executable was not found`.
  Xcode 26.5 still has such phone as a destination, so it registers it.

## Build settings

- project `sanemp3/sanemp3.xcodeproj`, scheme `sanemp3`, configuration `Debug`
- `-destination id=<UDID>`: built separately for each phone
- `-allowProvisioningUpdates`: lets Xcode create / refresh the provisioning profile and add the phone to it
- `-destination-timeout 20`: how long to wait for the phone (e.g. locked one)
- default DerivedData (`~/Library/Developer/Xcode/DerivedData`), the same Xcode IDE uses, so
  [check.provision.sh](check.provision.sh) finds the profile of the app built here
- path of the built `.app` is taken from `xcodebuild -showBuildSettings` (`BUILT_PRODUCTS_DIR` / `FULL_PRODUCT_NAME`)
- bundle id `stopsopa.sanemp3`, automatic signing, deployment target of the app iOS 16.6

## Requirements

- Xcode (active one, 27.x) with command line tools: `xcrun devicectl`, `xcodebuild`, `python3`
- signed in Apple account in Xcode (Settings → Accounts), the same as for running from the IDE
- phone: unlocked, "Trust this computer" confirmed, Developer Mode on (iOS 16+)
- only for phones older than iOS 17:
  - `brew install ios-deploy` (without it such phones are silently not listed)
  - Xcode 26.5 in `/Applications/Xcode-26.5.app`. Other location:
    `LEGACY_DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer xx iphone`
    ([check.xcode_version.sh](check.xcode_version.sh) lists installed versions)

## Provisioning profile

The profile is a development one and expires (7 days with a free Apple account), then the app stops
launching on the phone until it is installed again with a fresh profile.

- `xx provision.check`: when the profile of the last build expires ([check.provision.sh](check.provision.sh))
- `xx provision.reset`: removes the profiles so Xcode issues a fresh one
  ([refresh-provisioning-profile.sh](refresh-provisioning-profile.sh))
- `xx iphone` after that builds with the new profile and installs it

## Troubleshooting

| Symptom | Cause / what to do |
| --- | --- |
| phone plugged in but not in the menu | unlock it, confirm "Trust this computer", press **space**. iOS older than 17: is `ios-deploy` installed, is it on a cable |
| `xcodebuild: error: Timed out waiting for all destinations...`, `The device needs to be unlocked` | phone is locked: unlock and run again |
| `Error 0xe8008015: A valid provisioning profile for this executable was not found` | the phone is not in the profile. Old phone: the build has to be done by Xcode 26.5 (`LEGACY_DEVELOPER_DIR`) |
| `Xcode for phones with iOS older than 17 not found` | install Xcode 26.x or point `LEGACY_DEVELOPER_DIR` to it |
| `warning: Could not read priors...` and a long build | both Xcode versions share DerivedData, switching between them rebuilds everything. Harmless |
| app installed but doesn't open, "Untrusted Developer" | on the phone: Settings → General → VPN & Device Management → trust the developer |

## Verified so far

- iPhone 8 (iOS 16.7.16): detected, built with Xcode 26.5, installed with `ios-deploy`
- iPhone 14 Pro (iOS 27.0.1): detected, build started; the only attempt stopped on a locked phone,
  so build + `devicectl` install were not run to the end from the script yet
- `xx iphone all` with both phones connected: not run yet

## Why not just Xcode

- [Xcode 27.1 release notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27_1-release-notes.md): on-device support starts with iOS 17
- [Is it no longer possible in Xcode 27.1 to run/debug Apps on an iPhone X?](https://developer.apple.com/forums/thread/852639)
- [DeviceHub not showing iOS 16 devices or simulators](https://developer.apple.com/forums/thread/841723)
