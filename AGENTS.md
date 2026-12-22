# AGENTS.md — Show Mode

Invariants for anyone (human or agent) changing this repo.

- **Journal before you change.** Every guard records the value it replaces in `Journal`
  *before* writing the new one (`PrefKey.override`, the `Journal.shared[...]` writes in
  `Power.swift`, `ColourShift.swift`, `Focus.swift`). Restore must only undo what show mode
  changed, and a crash mid-engage must still be recoverable on the next launch. A new guard
  that writes first and journals second is a bug even if it works on your machine.
- **Never trap the cursor.** `CursorFence.recompute()` stands the fence down when no allowed
  display is connected. Keep that property for any change to the fence.
- **Private API is looked up at runtime** (CoreBrightness, `CGSSetConnectionProperty`) so a
  macOS that renames it degrades to "unavailable" rather than crashing. Keep it that way.
- **Generated, do not edit:** `Sources/ShowMode/StoatworksAbout*.swift` come from
  `stoatworks-backend/scripts/sync-about.py`; `.github/FUNDING.yml` and
  `.github/ISSUE_TEMPLATE/` from the backend's sync scripts; the README block between the
  `downloads` markers from `release/gen-downloads.py`; `ATTRIBUTIONS.md` and the README's
  `attributions` block from `scripts/sync-attributions.py`, whose Stats credit for the fan
  guard lives in the backend's `attributions/derived.json`.
- **One version:** `Sources/ShowMode/Version.swift`. `scripts/build-app.sh` and sync-about
  both read it.
- **Verify on a real machine.** What is and is not verified lives in `docs/USER-GUIDE.md`'s
  status block — update it when something new is actually run, never because it compiles.
- **Screen layout lock (`DisplayLayout`, once "display lock"):** registers and removes ONE C
  callback constant — removal matches on the function pointer, and two identical closure
  literals are two pointers. Keep its fight limit: a layout something else keeps reverting must
  be let go, not looped on. Never re-mirror a clone over a window that covers it (a full-screen
  player would be left with no screen); a notice that holds a clone back re-checks every 3 s,
  since what blocks it ends without a display callback.
- **PowerPoint for Mac rearranges the screens** (16.112.3, macOS 26.4.1, benched on virtual
  displays): Presenter View on → it splits every mirror at show start, Presenter View on main,
  slides on a screen that came out of the mirror (the old clone, not the extended projector), and
  re-mirrors at the end. Presenter View off with everything extended → it mirrors the screens;
  off with a mirror already there → no change, slides on main. It never fights a change made
  mid-show, and never follows one either: the lock has to move the slides itself. Its AppleScript
  traps: `bounds` of a slide show window is a silent no-op, so set `left position`, `top`,
  `width`, `height` one `try` each (setting one to its current value is -10006); `out` is a
  dictionary word, so `set out to {}` fails (-10003); `run slide show (slide show settings of
  active presentation)` needs the parentheses (-50). Ask only `if application id … is running`,
  or the question launches it.
- **Off the main thread, `NSRunningApplication.runningApplications(withBundleIdentifier:)`
  sometimes missed a PowerPoint that had been running for minutes.** Take pids on main and hand
  them over.
- **Testing multi-display without a rig:** a `CGVirtualDisplay` (private, CoreGraphics) makes
  a real second display in-process. A helper that inspects display state must run a run loop
  or be a fresh process each time — CoreGraphics caches display state per process and only
  refreshes it from the run loop. The display only comes online if its process runs
  `[NSApp run]` and its descriptor has colour primaries and a white point. WindowServer
  remembers a virtual display by vendor, model and serial: one whose first appearance failed
  stays off ever after, so change the serial rather than debug it. A mode can be listed twice;
  pick the one `CGDisplayModeIsUsableForDesktopGUI` passes (the other fails with 1001).
- **Benching the lock against PowerPoint:** virtual displays plus a bench copy (see "Testing
  without Accessibility") with every other guard off (`defaults import` a plist of
  `guard.<name>` = false), engaged by a posted ⌃⌥⌘S. `CGWindowListCopyWindowInfo` shows where
  PowerPoint's windows are; owner names need no Screen Recording permission, but the titles
  that tell Presenter View from the slides do.
- **Appearance goes through SkyLight** (`SLSSetAppearanceThemeSwitchesAutomatically`). Writing
  `AppleInterfaceStyleSwitchesAutomatically` changes nothing live — System Settings kept
  showing Auto — so never go back to the preference-key approach.
- **Trackpad and mouse gestures are read by the driver, not the Dock.** Writing
  `TrackpadThreeFingerHorizSwipeGesture` and friends changes nothing live — the driver's
  `HIDEventServiceProperties` (visible in `ioreg -l`) keep the old value until
  `activateSettings -u` pushes the preferences to the HID event system. Check `ioreg`, not
  `defaults`, when testing a gesture guard.
- **System sounds go through AudioServices**, as System Settings' Sound pane does (read from
  its disassembly on macOS 26.4.1): `AudioServicesSetProperty` with `ssvl` (alert volume, a
  raw Float32; the slider shows log(v) + 1) and `uion` (interface sound effects), then the
  pane's distributed notifications. The `com.apple.sound.*` preference keys were never tried as
  a way in. Volume feedback is the exception: it is only a preference key, and loginwindow
  (BezelServices) plays the pop. It reads `com.apple.sound.beep.feedback` as a number, so a
  boolean `true` plays nothing. Write the SInt32 the pane writes.
- **Testing sound guards without ears:** watch CoreAudio's per-process
  `kAudioProcessPropertyIsRunningOutput` while triggering the sound. A sound marked with
  `kAudioServicesPropertyIsUISound` and the volume-key pop start no output when switched off.
  The alert beep is different: systemsoundserverd runs the output even at alert volume 0, so
  this cannot tell a silent beep from an audible one. A posted Shift+volume key inverts the
  feedback setting, which shows whether loginwindow saw a change.
- **Permissions are asked for in one place, `Permissions.swift`, and never while a show is on.**
  `Sources/StoatworksPermissions` is a verbatim copy of av-launcher's
  `src-tauri/crates/permissions/native`: change it there. Its Automation check waits for the
  target app to open, however long that takes, so never hand it one that isn't running yet.
  Launch the app with `STOATWORKS_SKIP_PERMISSIONS=1` in any harness that must not raise dialogs.
  `scripts/mac-entitlements.plist` carries the Apple Events entitlement: without it the hardened
  runtime refuses PowerPoint and macOS never asks (v0.6.0 shipped like that).
- **Testing without Accessibility:** copy the built app, give it another bundle id, remove
  its URL types and ad-hoc sign it. It has no TCC grant, so the fence runs its fallback, and
  your own Security settings stay untouched. Drive it with a posted ⌃⌥⌘S.
- **One admin prompt, every command run.** `Shell.runAsAdmin` runs each command whatever the
  one before did and reports failures per `AdminStep`. A cancelled engage prompt puts each
  step's journal entries back to their state before the show (a leftover from an unfinished
  restore survives); a step that fails keeps them, since some of its commands may have run. At
  restore a failed step keeps its entries, so **Finish Restoring** and the next launch retry —
  a cancelled restore must never clear the journal. Engage adds to a leftover entry, never
  overwrites it. Restore commands must be safe to run twice (`defaults delete` only if the key is
  there). Read back anything that can report success without taking effect (`tmutil disable`
  without Full Disk Access), and keep the entry when in doubt: undoing a no-op is harmless.
- **Pausing processes (`Sweeper`).** Only the exact names in `Paused`, never a pattern. Never
  mds, mds_stores, logd, WindowServer, configd, opendirectoryd, fseventsd, trustd or the iCloud
  daemons: they panic the Mac, lose file events for every app, or hang every caller. A sweeper
  learns Show Mode has gone from its pipe or FIFO closing, never from a pid (pids get reused),
  so keep both ends close-on-exec: any other child holding one would keep things paused after
  a crash. Show Mode ignores SIGTERM, SIGINT and SIGHUP (AppDelegate), anything it starts
  inherits that, and bash cannot trap or reset a signal ignored at its start: the sweeper stops
  its child with SIGKILL. The old SIGTERM version left Spotlight paused after End. The root
  sweeper's script is passed inline, never run from a file the user could rewrite.
- **Testing the root sweeper without a password:** `Shell.runAsAdmin(…, privileged: false)`
  runs the same batch as the user. Ignore SIGTERM/SIGINT/SIGHUP in the harness as AppDelegate
  does, or it passes where the app fails.
- **AirPlay Receiver on macOS 26 is `AirplayReceiverEnabled`**, spelt correctly (`-currentHost
  com.apple.controlcenter`), found by diffing preferences around the System Settings switch.
  ControlCenter applies it at once: check the TCP 7000 listener, not the key. The misspelling
  CIS documents (`AirplayRecieverEnabled`) changes nothing on 26, even after a ControlCenter
  restart; the guard writes both for older macOS.
- **Muting other apps (`AudioMute`, macOS 26+)** is one private global process tap with
  `muteBehavior = .muted` that nothing reads, excluding the allowed apps by `bundleIDs`: no TCC
  prompt, no privacy dot, and coreaudiod drops it when Show Mode dies, so a crash un-mutes rather
  than silencing a show. **A muting tap only takes hold of sound that starts after it exists**
  (recorded, macOS 26.4.1): a sound already playing carries on — global, device-specific and
  named-process taps alike — and swapping taps lets every muted sound that is still playing
  through. So never swap taps for a process launch (bundle IDs cover it), only for an allow-list
  change or a new helper id. Setting `kAudioTapPropertyDescription` on a live tap answers
  `'!hog'`. **Test it by recording, not by ear:** make a loopback device the default output
  (Pro Tools Audio Bridge 2-A on Allan's Mac), record its input with `sox -t coreaudio`, play
  sine tones (440 Hz not allowed, 1 kHz allowed) and measure each with a Goertzel filter; an
  allowed test app needs a real bundle id, as command-line players have none.
- **Restarts cannot be refused from Show Mode.** A guard that returned `.terminateCancel` for a
  quit Apple Event with `keyAEQuitReason` was built and removed (1bb3ab0, reverted): on a real
  restart it logged its refusal and macOS restarted anyway. loginwindow's log (`log show
  --predicate 'process == "loginwindow"'`; the zsh `log` builtin shadows `/usr/bin/log`) shows
  why. It lists only normal apps (`App is UI Element, do not add it` — menu-bar-only apps like
  Show Mode, plus Finder and the Dock, are left off), asks them to quit one at a time, newest
  launch (highest LSASN) first, waiting for each, and stops at the first that refuses — the apps
  asked before it are already gone. Apps with sudden termination are killed at the end, never
  asked. A playback app that refuses therefore protects only what launched before it. The only
  way to protect every app would be a separate normal helper app launched at show start (newest,
  so asked first), relaunched whenever another app launches; declined, for its Dock icon and an
  unverified gain against an Install Tonight restart.
- **Mission Control is off only when its key is forced.** The Dock reads `mcx-expose-disabled`
  and then asks `CFPreferencesAppValueIsForced` (macOS 26.4.1 Dock, disassembled), so a
  user-domain write does nothing: ⌃↑, ⌃↓ and `CoreDockSendNotification`
  (`com.apple.expose.awake`, `com.apple.expose.front.awake`, `com.apple.showdesktop.awake`, which
  Logi Options+ calls for its mouse buttons) all still opened it, and v0.5.0's guard blocked
  nothing. Forced means a root-written plist in `/Library/Managed Preferences/<user>/`. Write it
  with `plutil`, never `defaults write`: as root that reported success and wrote nothing there,
  and after that attempt cfprefsd kept reporting the key forced once the file had gone, until
  this user's cfprefsd agent was restarted (`MissionControl.releaseForced` does that only when
  it must). Read the forced state from a fresh process (`--mission-control-state`): a process
  that has read the Dock's preferences keeps its first answer, `CFPreferencesAppSynchronize` or
  not. The WindowManager keys `EnableMissionControl`, `EnableAppExpose` and `EnableShowDesktop`,
  which the Dock registers at launch, change nothing.
- **Testing Mission Control without eyes:** fire the Dock notification (dlsym
  `CoreDockSendNotification`) or post the key, then compare the Dock's on-screen windows
  (`CGWindowListCopyWindowInfo`, full-screen layers 18 and 20) before and after; send it again,
  or Escape, to close what opened. A harness built from `MissionControl.swift`, `Journal.swift`,
  `Prefs.swift` and `ShowLog.swift` runs the real steps without touching a running show: set
  `CFFIXED_USER_HOME` to a scratch folder (`HOME` alone does not move Application Support).
- **Dead ends on macOS 26.4.1:** `com.apple.locationd` cannot be written even as root (`Could
  not write domain`), so Location Services cannot be switched off. Keyboard Setup Assistant
  quits at once when opened by hand, so its guard needs a real unrecognised keyboard to test.
  When a documented key does nothing, diff the preferences around the System Settings switch
  before giving up.
- **The fan guards are held, not released** (`Guard.held`, from v0.6.0): out of the menu,
  `isOn` false, until their first run as root (full on/off, a kill mid-show, quiet under load,
  the reset step; it needs Allan at the password prompt). v0.6.0 took their guide text, guide
  table rows, status entry and README row out; put them back from `d722c0e`'s
  `docs/USER-GUIDE.md` and `README.md`, and "fans" to `build-app.sh`'s Apple Events text, when they ship.
- **Fans go through the SMC, held by a root helper that is Show Mode itself** (`FanHold`).
  Writing a fan key needs root and a fixed speed needs holding, so the admin step copies the
  whole bundle into `/private/var/run/com.stoatworks.showmode.fans` (only root writes there),
  checks the copy with `codesign --verify --strict --arch arm64 --test-requirement=` against the
  running app's own designated requirement, and only then runs it with `--fans`. Never run the
  bundle's own executable as root: the user can rewrite it. A lone copied executable always
  fails `codesign --verify` (its Info.plist and resources are sealed), hence the whole bundle.
  Like the sweeper, the helper hands the fans back when its FIFO closes. Up to the M4 a fan's
  mode key (`F0Md`; `F0md` on some Macs) refuses writes until the test flag `Ftst` is 1; hand
  back as Stats does: each mode 0, target 0, then `Ftst` 0. Reading needs no root, so read back
  what the helper did (`ShowMode --status` prints the fans).
- **A bench copy shares the journal.** It has its own bundle id and defaults, but
  `Journal.directory` is `~/Library/Application Support/ShowMode` whatever the bundle, and every
  launch restores a journal it finds. Never launch a bench copy while the installed Show Mode is
  engaged: it would put back the live show's settings from under it.
- **The app icon is drawn, not an SF Symbol** — Apple's SF Symbols licence does not allow
  them in app icons. `scripts/make-icon.swift` writes `Resources/AppIcon.icns`.
