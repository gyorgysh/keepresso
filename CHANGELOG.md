# Changelog

All notable changes to Keepresso are documented here, grouped by release.
Versions follow [Semantic Versioning](https://semver.org).

## [1.31.0] - 2026-12-04

### Added

- Trigger groups let you use Any (OR) or All (AND) within each group and
  choose how the groups combine. For example, stay awake while an AI agent
  is working or a download is active, and only on AC power. Requested by
  @AbuBallan ([#60](https://github.com/gyorgysh/keepresso/issues/60)).
- Use macOS Focus as a trigger: stay awake while any Focus is on, while
  none is, or while a specific Focus (including ones you created) is on or
  off. Add the bundled Keepresso Focus shortcut once when you create the
  first Focus rule, then add the Keepresso filter to each Focus you use so
  Keepresso checks only when that Focus changes. Requested by @AbuBallan
  ([#61](https://github.com/gyorgysh/keepresso/issues/61)).
- Switch between Automatic and Manual with `keepresso mode`,
  `keepresso://mode?set=automatic`, the Set Keepresso Mode Shortcuts
  action, or the `set_mode` MCP tool. MCP can also start and stop sessions.
  Battery and thermal pauses still take priority. Suggested by @gbettineschi
  in [#47](https://github.com/gyorgysh/keepresso/pull/47), with the
  manual-timer use case discussed in [#43](https://github.com/gyorgysh/keepresso/pull/43)
  and [#54](https://github.com/gyorgysh/keepresso/issues/54).
- Preferences ▸ Automation lets you turn off start, stop, and mode commands
  from apps and scripts. The setting is on by default. Event hooks can also
  run when the mode changes.
- `keepresso status --json` reports what holds the session, the current mode,
  safety pauses, automation permissions, and live power and display
  readings. The trigger labels reflect the groups that match. Focus names
  and permission-gated trigger details stay out of the output. Session
  ownership and thermal readings were proposed by @gbettineschi
  ([#44](https://github.com/gyorgysh/keepresso/pull/44),
  [#49](https://github.com/gyorgysh/keepresso/pull/49),
  [#50](https://github.com/gyorgysh/keepresso/pull/50)).
- Scheduled AI Runs finds recurring Hermes Agent cron jobs in the default
  and named profiles and wakes the Mac before their next run. Paused,
  finished, and one-time jobs are skipped. Keepresso reads the schedule
  without reading the job prompt. Suggested by @balllaan
  ([#59](https://github.com/gyorgysh/keepresso/issues/59)).
- Preferences has a Notifications tab for session, safety, and hotspot
  alerts. It grew out of @gbettineschi’s proposal to make the low-battery
  pause alert optional ([#53](https://github.com/gyorgysh/keepresso/pull/53)).
- The menu header has a Preferences gear. Open Gaming & Streaming,
  Keyboard Cleaner, Public Wi-Fi, or Headless Setup from Preferences ▸ Tools.
  Welcome, About, Check for Updates, and Support are under Help on the same
  tab.
- Customize Menu has a Gaming & Streaming layout with manual and automatic
  AWDL controls, game CPU priority, and controller activity. You can also
  add those controls to your own layout.
- After a feature asks for an administrator password, the menu offers the
  administrator helper in a dismissible card above Show more.
- Added guides for contributing, reporting security issues, and using the
  Keepresso name and artwork.

### Changed

- Add conditions and groups above the trigger list. AI agent setup is in
  Manage Hooks, below the rules.
- Preferences, Gaming & Streaming, Headless Setup, and Public Wi-Fi use
  grouped settings rows. The Activity tab uses the Keepresso cup for the
  app's own power assertions.

### Fixed

- With “Stay on at 0% brightness” selected, Keepresso holds the display
  awake for remote sessions. The display assertion fix was contributed by
  @sam-gurdus ([#36](https://github.com/gyorgysh/keepresso/pull/36)).
  Keepresso restores brightness before idle dimming takes over when the lid
  opens. If the panel won't dim, Keepresso puts it to sleep and explains
  why in the menu.
- The fallback watchdog reapplies a sleep override that drops while the lid
  is closed. Contributed by @sam-gurdus
  ([#57](https://github.com/gyorgysh/keepresso/pull/57)). Rapid restarts no
  longer let an old watchdog remove the new one's flag.
- Ending a session releases late closed-display holds, contributed by
  @gbettineschi ([#51](https://github.com/gyorgysh/keepresso/pull/51)).
  The helper and fallback watchdog retry sleep restoration after a failed
  write. Clearing a leftover hold by hand shows the password prompt when
  needed, and an older state reading can no longer overwrite the current
  toggle.
- Releasing the closed-display sleep override no longer ends a thermal
  pause before the Mac cools. Contributed by @gbettineschi
  ([#46](https://github.com/gyorgysh/keepresso/pull/46)).
- Triggers wait for fresh process readings after wake. Focus rules also
  discard stale readings and stop matching “is off” if the reader is
  disabled or the reading is unverified. The process refresh was
  contributed by @gbettineschi ([#39](https://github.com/gyorgysh/keepresso/pull/39))
  following the DarkWake investigation in [#38](https://github.com/gyorgysh/keepresso/pull/38).
- An unreadable required trigger group stays unmatched. Older Keepresso
  builds use a stricter fallback when they can't represent the full rule.
- Idle agent records expire, and the CPU fallback counts each process
  scan once. Reported by @schmijan ([#56](https://github.com/gyorgysh/keepresso/issues/56)),
  with CPU sampling investigated by @gbettineschi
  ([#40](https://github.com/gyorgysh/keepresso/pull/40)).
- Keepresso recognizes Claude Code's version from the `claude-code@latest`
  Homebrew cask and installs the StopFailure hook, so API failures release
  the agent trigger. Contributed by @schmijan
  ([#55](https://github.com/gyorgysh/keepresso/pull/55)).
- Codex wakes support last-day-of-month schedules such as `-1`. Cron
  schedules also handle the repeated hour when clocks go back. Reported by
  @gbettineschi ([#58](https://github.com/gyorgysh/keepresso/issues/58)).
- Fan control supports M5 Macs. Fan boost and Test Fans wait for firmware
  that takes a few attempts to unlock, and Test Fans distinguishes a
  successful boost from fans that were already running fast. M5 support
  contributed by @nexmoe ([#37](https://github.com/gyorgysh/keepresso/pull/37)).
- Muting the hotspot alert lets an in-progress connection finish.
- Keyboard Cleaner can restore the keyboard without blocking the worker
  threads it needs to finish.

## [1.30.0] - 2026-11-10

### Added

- **Oh My Pi (OMP).** Keepresso detects OMP sessions with no setup, whether
  OMP came from the install script, Homebrew, Bun, or npm. For exact working
  and waiting states, connect it from the "AI agent is working" trigger and
  restart OMP. Contributed by @1tuz (#32).
- Keepresso also detects the Cline CLI. Contributed by @1tuz (#32).
- Check for Updates in Preferences > General. Available updates also appear
  in the menu, with an indicator beside the menu-bar cup.
- Presence can send F13 to F20 with Control, Option, or Command, for example
  Control+F18, so Chromium browsers and Electron apps stop drawing focus
  rings on each tap. Hold the modifier while recording the key. Suggested by
  @tsukinoko-kun (#34).

### Changed

- Agent connection rows in Preferences are more compact.

### Fixed

- Presence key and mouse methods tap every 60 seconds again instead of about
  every 11 seconds. Their own tap no longer counts as you being back at the
  Mac. Reported by @tsukinoko-kun (#35).
- Claude Code no longer shows as working after an API error ends its turn,
  when the installed Claude Code versions support the error hook.
- On macOS 27, opening Preferences or another window from the menu closes the
  menu. Before, the menu could stay open in front and leave the new window
  inactive.
- Closed-lid Low Power Mode no longer puts back an old power setting when an
  unrelated connection to the helper closes.
- Keepresso no longer rewrites an agent's settings file when a connection
  check finds nothing to change.
- Keepresso no longer checks the helper's signature at startup. It runs the
  check in the background, and only when the helper needs repair.
- The background steam keeps moving when you switch between Automatic and
  Manual or expand and collapse the menu.

## [1.29.0] - 2026-11-03

### Added

- **Hermes Agent, Qwen Code, Devin, and Kimi Code.** Connect them from the
  "AI agent is working" trigger so Keepresso knows exactly when they are
  working, waiting for approval, or idle. Hermes also covers tasks sent
  through its gateway, such as Telegram. Restart Hermes after connecting.
  Suggested by @licy-gh (#30).

### Changed

- **Automatic or Manual.** With triggers on, the menu has one switch instead
  of separate Pause, Resume, and manual session controls. Prompted by
  feedback from @alvst in #31.
- **Easier to read menu**, with soft steam while brewing. The See-through
  slider now works on macOS 27.
- An open menu uses about a quarter of the CPU it did.

### Fixed

- Preferences no longer freezes when Location Services stops responding.
  Reported by @alvst (#31).
- Installing an update over the running app no longer leaves the helper
  showing an error until you restart. Keepresso now waits quietly while the
  new helper starts and clears the warning on its own.

## [1.28.0] - 2026-10-22

### Added

- **Presence, only while brewing.** A new "Only while brewing" switch under
  Keep me active, on by default so presence follows your keep-awake sessions
  as before. Turn it off to stay present between sessions too. That can keep
  your Mac from sleeping, so low-battery and heat pauses still stop it, and
  it waits for you after a session's end action sleeps the display or locks
  the screen.
- **Closed-lid speaker mute.** An optional switch in the closed-display
  section mutes the built-in speakers while the lid is shut and
  closed-display mode is active. Headphones and other outputs keep playing.
  Opening the lid or ending the mode restores the sound at its previous
  volume, and speakers you muted yourself stay muted.

### Fixed

- Keep your settings when a single keep-awake option can't be read, for
  example after moving between Keepresso versions or importing an edited
  backup. Only that option returns to its default.
- Keep settings you change while a session is paused for low battery or
  heat. The resumed session used to bring back the earlier ones.
- Retry temporary speaker-mute failures and correctly restore or reapply the
  mute after missing lid readings or a delayed audio change.
- Keep the README demos readable with Reduce Motion enabled.

## [1.27.0] - 2026-10-14

### Added

- **Automatic hotspot fallback.** Choose a secure hotspot in Preferences >
  General and connect when your Mac loses its network connection. Limit it to
  keep-awake sessions, closed-display mode, or whenever Keepresso is running.
  Set connection and retry delays, a minimum battery level, and notifications.
  Hotspot passwords stay in Keychain and are excluded from settings backups.
- **Closed-lid Low Power Mode.** Save battery while the lid is shut and
  closed-display mode is active, with an option to include plugged-in use.
  Keepresso shows when it is waiting or active and restores your previous
  power settings when the mode ends. Requires the administrator helper.
- **Closed-lid fan minimum.** Choose a minimum from 10% to 100% on supported
  Macs with fans. Your existing heat-boost and thermal-pause settings remain
  independent, and fan control returns to macOS when closed-display mode ends.
  Fanless Macs keep their existing thermal protection.

### Changed

- Branded agent connection rows in onboarding and Preferences, with clearer
  hook controls and a reminder to approve new hooks in Codex.
- A shorter onboarding setup: after choosing a use, other choices collapse
  into an expandable list so the relevant setup stays in focus.
- Show neutral helper initialization and update hints while automatic recovery
  runs, reserving warnings and reinstall prompts for persistent failures.

### Fixed

- Fix Location permission requests so Wi-Fi triggers and hotspot selection can
  read network names. Provide a shortcut to Location settings when needed.
- Fix Codex SessionEnd hook timeouts and automatically repair existing
  misconfigured Keepresso hooks
  ([#28](https://github.com/gyorgysh/keepresso/issues/28)). Thanks to
  [@emircansancar](https://github.com/emircansancar) for the report.
- Remove an unsupported Cursor hook from existing Keepresso integrations while
  preserving user-owned hooks and the remaining activity reporting.

## [1.26.0] - 2026-10-04

Theme: make the menu your own, while keeping the familiar default experience.

### Added

- **Customize every menu control without changing the default menu.** A new
  editor lets you show, hide, move, reorder, pin, and collapse controls and
  sections. Start with Minimal, Compact, Balanced, Lid controls, Brewing
  controls, Status only, or Detailed. Every preset starts at the standard
  width, with settings and tools tucked away. Customization stays off until you
  enable it, and turning it off restores the standard menu while keeping your
  layout. Layouts are part of settings backups, and a malformed layout never
  discards your other settings. Hidden lid controls still report an active
  sleep override, a password prompt, or an error. Thanks to @alvst for the menu
  customization work in PR #26.

- **See layout changes as you edit.** A live preview sits beside the controls
  and shows expanded and compact layouts, with an option to include inactive
  controls. Preview buttons cannot change sessions or system settings.

- **Choose the amount of detail.** Customize panel width, spacing, the status
  header, trigger and agent rows, and menu-bar text. Session actions use subtle
  accent buttons, and Clear style keeps the same buttons with neutral colors.
  Dropdowns and app links stay neutral in both styles. Quick-stop shortcuts
  wrap in narrow panels so their full durations stay readable.

- **Take manual control while triggers are running.** Start a timed or
  indefinite manual session from a customized menu, then resume triggers when
  you want automatic control again.

## [1.25.0] - 2026-09-14

Theme: scheduled wakes land on time, and the app stops tripping over corrupt input.

### Added

- **Quitting while brewing asks first.** If a session is still running, or
  the lid-closed sleep override is still switched on, a reminder names your
  Mac and offers to turn it off before quitting, so you never strand a
  machine awake by accident. It asks about an override left on any day, not
  just one flipped in this run, and when the override is only scoped to the
  session it says so rather than claiming you forgot it. "Turn off and quit"
  waits for the setting to actually be off before quitting, so a dismissed
  or mistyped password leaves the app running and tells you why. Fresh
  installs also start with closed-display mode scoped to brewing sessions;
  existing settings are never touched. Thanks to @alvst for the submission
  in PR #21 that started this.

### Changed

- **Scheduled wakes fire at the time you picked, even on DST days.** The
  repeat slot was computed from elapsed seconds, which disagree with
  wall-clock time by an hour on transition days. Slots now resolve through
  the calendar, and impossible dates like February 31 are rejected instead
  of sliding silently into March. Rapid schedule edits also coalesce into
  one privileged apply instead of racing each other.

- **Locking the keyboard no longer freezes the app.** The lock and its
  password prompt run off the main thread, so the app stays responsive
  while the dialog is up. An Unlock pressed during a slow restore is queued
  and serviced after, instead of being dropped.

- **Updates cannot leave you with no installed copy.** The new version
  stages beside the old one and swaps atomically; if staging fails, the app
  launches the working install you already had instead of running from the
  disk image.

- **The widget stops claiming you are brewing after a crash.** A live
  session re-checks hourly and flips to idle when the app is gone; a timed
  session still refreshes exactly at its end.

- **Codex detection follows CODEX_HOME.** Hooks installed under a custom
  Codex home while detection watched the default directory; both read the
  same root now.

- **The Wi-Fi helper tells a dead connection from a hotel portal.** No
  route shows the generic offline copy; DNS and refused errors keep the
  portal copy and the login button.

### Fixed

- **AI-agent triggers no longer hang the app.** Any live agent rule wedged
  the activity monitor on its first background refresh and froze the menu a
  second later. Refreshes run clean now.

- **A corrupt import can no longer crash the menu on open.** Absurd grace
  intervals and reminder times are bounded at decode; every duration label
  saturates instead of trapping.

- **A refused shortcut no longer kills your hotkey.** When the system gives
  the combination to another app, the previous shortcut is put back and the
  refusal is logged.

- **A cold start no longer asks you to reinstall the helper.** Straight
  after a boot or a login, launchd hands the daemon over late, and the
  reinstall window opened on a helper that was seconds from coming up by
  itself. The handshake now waits out a slow first spawn, and the prompt
  holds back for ninety seconds instead of one minute.

- **Plugging in resumes a battery-paused session.** A low-battery pause
  stopped manual brewing and never restarted it, so the Mac sat idle after
  you plugged in. The session now comes back on its own once you plug in
  or the charge recovers, and heat pauses resume the same way after the
  Mac cools down. Stopping it yourself while paused still stays stopped.

## [1.24.1] - 2026-09-11

Theme: second batch of macOS 27 updates, and a more compact menu.

### Changed

- **The menu ends with three rows instead of nine.** Preferences stays on
  top, the four assistant windows (Headless Setup, Gaming & Streaming,
  Keyboard Cleaner, Public Wi-Fi) fold into an expandable Tools section, and
  Welcome, About, Check for Updates, and Support fold into Help. Quit stays
  where it was. The right-click menu mirrors the same grouping with native
  submenus.

- **The See-through slider hides itself on macOS 27.** The system owns the
  MenuBarExtra panel glass there, so the Appearance setting has no visible
  effect. Below macOS 27 it works as before.

## [1.24.0] - 2026-09-11

Theme: macOS 27, and a calmer administrator helper.

### Changed

- **Keepresso is now macOS 27 ready.** Right-clicking the menu-bar icon opens
  the menu on its own again, without the panel dropping down behind it.
  Preferences gets its tabs back inside the window too. macOS 27 stretched all
  seven to the width of the longest section name, so "General" and "Activity"
  were sliced in half at the edges. Each tab now measures its own label, and
  the row steps its text down until every language fits.

### Fixed

- **The helper stopped asking for a reinstall it did not need.** A connection
  that dropped or answered slowly after an update looked like a broken helper.
  The health check now retries before it gives up, the window names the real
  error and offers Refresh, and a helper that answers late clears the warning
  by itself. Keepresso no longer unregisters the helper on its own, which
  could throw away an approval you had already given. Reinstall Helper still
  does that when you pick it. A helper that is just slow to answer (a launchd
  spawn after an update or reboot) no longer pops the reinstall window at
  all: the warning appears only if it is still silent a minute later.

- **Closed-display mode and the AWDL pause come back with the helper.** Either
  one that failed to engage while the helper was away stayed off for the rest
  of the session. Both retry as soon as the helper answers again. A password
  prompt you cancelled, or a pause you switched off yourself, still stands
  until the session or the game ends.

- **A cancelled download no longer holds the Mac awake forever.** The
  download rule used to fire on the mere presence of a partial file, but a
  cancelled, paused, or interrupted download leaves its partial behind for
  good, so the rule kept claiming something was downloading days later. A
  marker now counts only while it is still being written to; a transfer that
  stalls and resumes re-arms the rule on its own.

- **A copy running from Xcode leaves the installed one alone.** A development
  build no longer takes over the installed app's update record or its bundle
  bookmark. A stale copy that macOS refuses to delete from the Trash is
  remembered for the next attempt instead of being forgotten.

## [1.23.0] - 2026-09-08

Theme: you choose what the display does when the lid shuts.

### Added

- **Closed-display mode now asks what the screen should do.** A new "If the
  lid shuts" choice in the menu and in Preferences offers three behaviors:
  turn the display off (the default, as before), keep it powered at zero
  brightness so a remote desktop session stays live while the panel looks
  off, or leave the display alone entirely. The saved brightness comes back
  when the lid reopens, including when quitting mid-stretch. Motivated by the
  remote-desktop conflict reported by @Michael8021 (#18); lid-shut
  virtual-display automation from @danielthb's #14 follows next.

## [1.22.0] - 2026-09-03

Theme: the lid stays dark, and more coding agents watched.

### Added

- **More coding agents are detected while they work.** The AI-agent condition
  now recognises Kimi Code, Qwen Code, Muse Code, and Devin CLI. Devin CLI
  detection suggested by @CheerChen (#17).

- **Keep me active can wait for real idleness.** A new Only after idle switch
  holds the presence poke until you have been idle for 1 to 30 minutes (3 by
  default), and never pokes while a game is frontmost.

### Fixed

- **The screen sometimes stayed lit inside a closed lid.** Closing the lid sent
  the display to sleep once and then left it alone. A notification, a keypress
  on a paired keyboard, or another app asking for the display could wake it
  again, and the lock screen then sat lit under the shut lid until you opened
  it. The panel now goes back to sleep for as long as the lid stays shut, and
  its brightness is held at zero underneath that, so a panel that wakes anyway
  is dark rather than lit. External displays and keyboards are untouched.

- **Keyboard Cleaner could leave Return and Space remapped.** A failed unlock
  cleared the record of what to put back, so the keys stayed locked until the
  helper next launched. Unlocking and quitting now both restore them.

- **System holds survive a restart, the login window, and fast user switching.**
  Ending one hold could drop an unrelated one, so the Mac could start sleeping
  again mid-session. At the login window the helper refused every request, so a
  hold taken before you switched away could not be renewed or released.

- **Automation leases no longer lapse while the work is still running.** Two
  processes writing at once could overwrite a heartbeat and let the lease
  expire underneath a live job. Wake schedules are now checked before they
  reach `pmset`.

## [1.21.0] - 2026-08-25

### Added

- **Wake for tokenstat.ai automations.** Scheduled AI runs can wake the Mac
  for tokenstat.ai jobs the same way they already do for Claude Desktop and
  Codex. Turn the platform on under Preferences ▸ Automation ▸ Scheduled AI
  runs. Only schedule and name are read, never the prompt.

- **Keyboard Cleaner.** Locks the keys so you can wipe without typing into
  whatever is in front, including Mission Control, Spotlight, and Dictation.

- **Public Wi-Fi.** Helps when a cafe or hotel network never shows a login
  page: open the portal, flush DNS, or cycle Wi-Fi.

- **Hermes Agent, Kilo Code, OpenCode 2, and DeepSeek Harness** are detected
  while they work.

- **Keep me active methods.** When Keep me active is on, pick how presence is
  reported: the original prompt-free method, F15, Shift, a specified key, or
  a mouse move. Accessibility is requested only if you choose a key or mouse
  method. Reported by @88808880 (#16).

### Fixed

- **Idle Grok sessions no longer look working** because another Grok TUI in
  the same repo is. Evidence is per conversation now. Connect Grok in
  Preferences for exact working and waiting edges.

- **Codex Desktop chats stay on their own rows.** Several conversations no
  longer collapse onto one process, so a missed Stop cannot hold the Mac
  awake for the life of ChatGPT.app. Reported by @MassiveMassimo (#15).

## [1.20.2] - 2026-08-03

### Added

- **LM Studio Bionic is detected while it works.** The AI-agent condition
  recognises the Bionic app (and its project windows) and treats fresh
  writes to each project's session store as evidence of work, so a coding
  or document turn keeps the Mac awake without treating the idle Electron
  UI as busy.

- **Support Keepresso…** in the icon menu and panel, opening the donate page.

### Changed

- **Lid shut and prevent display sleep.** With no external monitor, drop the
  display assertion (and dim) while the lid is closed. In clamshell, keep the
  assertion for the external and force the built-in panel and keyboard dark
  under the lid, then restore the open-lid levels when the lid opens again.
  Contributed by @marco-scheffler (#10, #11, #13).

- **Welcome lid-closed setup** offers an optional tip to enable Only while
  brewing so closed-display can follow your sessions.

### Fixed

- **App triggers can pin one install when bundle IDs collide.** Xcode and Xcode
  Beta (and similar side-by-side apps) no longer share one rule: a rule added
  for a bundle ID that is running from more than one place is locked to that
  install (path and bundle ID together). Every other app rule still matches by
  bundle ID, so a moved or re-downloaded app keeps working. Contributed by
  @alvst (#9).

- **Welcome keeps its place** when a password dialog appears or the window is
  covered, and comes back to the front after the prompt.

## [1.20.1] - 2026-07-30

### Added

- **About names the author.** The About window now shows a photo, credit line,
  and Contact / gyorgy.sh / GitHub links under the tagline, so it is clear who
  made Keepresso and how to reach them.

### Fixed

- **Pause on low battery now switches off closed-display mode.** Stopping the
  session alone could not let a lid-closed Mac sleep while sticky
  `pmset disablesleep` was still on, so charge could keep draining past the
  cutoff (#7). The pause now turns closed-display off (and puts it back when
  you plug in), the same way a heat pause already did. "Only while brewing"
  still handles this on its own by following the session. Needs the
  administrator helper for a silent flip; without it, a notification explains
  why closed-display was left on. The off is re-asserted if a write fails or
  another safety net turns the setting back on mid-pause, and a heat recovery
  will not restore closed-display underneath a live battery pause.

## [1.20.0] - 2026-07-28

### Added

- **Antigravity is detected, and can be connected.** The AI-agent condition now
  recognises Antigravity's built-in agent, not just its `agy` command-line tool,
  so work you start inside the editor keeps the Mac awake. Connect Antigravity
  under the AI agent condition in Preferences ▸ Triggers and its sessions report
  exactly when they start and finish, the way Claude Code, Cursor and Codex
  already do. Each connected chat is tracked on its own (several conversations
  share one editor process). Keepresso only observes: it adds hooks that cannot
  allow, deny, or block anything Antigravity does, and never touches the step
  where a tool call is approved.

### Changed

- **The two Automation access switches explain themselves.** Each one now
  carries a line saying what it actually does, so it is clear that one lets
  agents and scripts hold the Mac awake while work runs, and the other only
  sets the time the Mac wakes up. Contributed by @ivoidcat in #6.

- **Chinese now says 智能体 for an AI agent.** Simplified and Traditional
  Chinese used 代理 throughout, which also reads as "proxy". Every agent-sense
  mention in both is now 智能体 (智能體). Suggested by @ivoidcat in #6.

- **The menu stays snappy while Keepresso is working.** Process matching and
  agent detection share one `ps` snapshot, open-panel assertion and closed-
  display reads reuse a short cache, and automation lease files reload when
  they change on disk so CLI heartbeats stay visible without a full rescan
  every second. Activity history loads after the menu bar is up, the open
  panel ticks from the session clock instead of a second timer, and agent
  transcript work stays off when no AI-agent rule is enabled.

### Fixed

- **Closed menu and Preferences no longer burn CPU.** MenuBarExtra and
  Preferences kept their SwiftUI trees alive while ordered out, so steam
  timelines and Observation kept running and memory climbed. Heavy content is
  torn down when hidden and remounted on open, so reopen is not a blank frame.
  Preferences may still use a bit more memory after the first open.

- **No more password prompt after a session ends.** With "Only while brewing"
  on and no administrator helper installed, closed-display mode could ask for
  your password once a session finished, to switch off something that was
  already off. It now decides from a fresh reading of the setting rather than a
  remembered one, and notices the setting being changed by another tool instead
  of waiting until you open the menu.

- **The agent connection rows appear on their own.** Claude Code, Cursor and
  Codex could only be connected from Preferences after the welcome window had
  been opened at least once; otherwise their rows were simply missing.

- **Lid-closed and helper holds recover cleanly after a failure.** A failed
  restore after a crash or reboot is retried on the next helper launch instead
  of being given up on. A failed release no longer records the still-held
  setting as the value to restore to (which could leave sleep disabled forever),
  and a hold the app meant to drop is kept wanting until the release actually
  lands so a reconnect can finish the job.

- **Automation leases and wake requests no longer race themselves.** A
  heartbeat cannot bring back a lease that was released or expired underneath
  it. A wake request is claimed by id before it is applied, so a timed-out
  client cannot still fire later, and cannot wipe a newer request that replaced
  it.

- **A keep-awake that never took hold is noticed.** If the system refuses the
  power assertion, the session no longer looks successfully held while the Mac
  can still sleep. A failed idle-time reading is treated as unknown rather than
  "just used", so keep-active, dimming and screen-saver yield do not act on a
  fake zero.

- **Stale Cursor and IDE chats age out.** Hook-only conversations that live
  under the editor Helper (no agent process of their own) used to stay
  "working" for as long as that Helper was up, so a missed Stop left phantom
  rows in the list and held the Mac awake. Past the usual stale window those
  records are dropped; CLI sessions with a live agent process still keep the
  long-turn trust they need.

- **Working agent sessions show first.** The brewing menu truncates the agent
  list, so idle rows above could hide the ones that are actually holding the
  Mac awake. Working sessions now sort to the top.

- **Agent status labels are shorter.** Detail tokens are short enough to fit
  beside the session name (run, write, read, search, browse, permission, wait,
  tool, subagent) instead of truncating mid-phrase.

## [1.19.1] - 2026-07-27

### Changed

- **"Only while brewing" now has the final say.** With it on, closed-display
  mode turns itself on and off with the session, even if you had switched it on
  by hand and forgotten. Before, a manual override was left alone, so the Mac
  could stay awake with nothing running and a MacBook could run itself flat.
  While the option is on, the switch shows what the automation is doing and
  says so underneath, and clicking it shakes that line instead of doing nothing.

## [1.19.0] - 2026-07-25

### Added

- **Cursor connection.** The AI-agent condition can now connect to Cursor the
  way it already connects to Claude Code, so a session reports exactly when it
  is working instead of being guessed at from CPU use. This also covers the
  agent built into the Cursor app, which runs inside the editor and has no
  process of its own, so nothing could see it before. Connect it under the AI
  agent condition in Preferences ▸ Triggers. Keepresso only observes: it adds
  hooks that cannot allow, deny, or block anything Cursor does, and never
  touches the steps where Cursor asks you to approve a command.

- **Codex connection.** Codex can be connected the same way, so its sessions
  report working and waiting exactly. Codex asks you to review new hooks before
  it runs them, so approve them there once after connecting. Keepresso will not
  approve them on your behalf: that decision is yours to make.

- **pi is detected.** The AI-agent condition now recognises pi sessions and
  judges them the way it judges any agent without a deeper connection, from
  what its process is actually doing.

- **Agent tools are offered during setup.** Choosing "Agentic coding" in the
  welcome window now offers to connect the coding tools on your Mac right
  there, the way choosing cloud gaming offers its own setup. Connecting happens
  in place: no password, no permission prompt, and a second click undoes it.

- **Lid-closed mode and the safety nets are offered during setup.** On a laptop,
  the last step of the welcome window now offers the two things most people came
  for: keeping the Mac awake with the lid shut, and the battery and heat safety
  nets that let it sleep anyway if the charge runs low or it stays hot behind a
  closed lid. Both sit under the administrator helper, so approving that first
  is what makes the lid switch prompt-free. The thresholds stay in Preferences,
  where there is room to explain them.

### Changed

- **Each tool wears its own session mark.** A working session now spins the
  mark its own tool spins: Claude's sunburst in its terracotta, Cursor's dot
  grid in its olive, and Grok's braille cell, Antigravity's orbiting gap, and
  Codex's slow breathing dot in the menu's own black or white. They are drawn
  rather than typed, so they match each console's spinner and look the same on
  every Mac, where the old glyphs relied on characters no system font actually
  has and came out as whatever face macOS substituted. Idle sessions all show
  the same small dot, so a quiet list stays quiet and motion means one thing:
  that session is working right now. Any tool without a mark of its own wears
  the plain breathing dot.

- **Connections are checked and kept working.** A connection is reported as
  working only when every one of its hooks is present, current, and there
  exactly once, rather than as soon as any trace of one is found. If some go
  missing, get doubled up, or still point at where Keepresso lived before you
  moved it, they are quietly put right, so moving the app no longer leaves a
  connection that looks fine and does nothing. Only connections you already
  made are maintained: a tool is never connected for you. If a repair cannot
  be written, the row says so and offers to retry.

- **Only tools you have are offered.** The connect row appears only for agent
  tools that are actually on this Mac. Going through with it writes that
  tool's config file, so a Mac that had never seen the tool could end up with
  a config for it containing nothing but Keepresso's entries. A tool that is
  already connected still shows its row, so it can always be disconnected.

### Fixed

- **Cursor's command-line agent went undetected.** Cursor installs it under two
  names, `cursor-agent` and a plain `agent`, and a session started with the
  short one was never recognised as an agent at all.

- **Connecting could remove hooks you had configured yourself.** If an agent's
  settings held anything Keepresso could not read (an empty value left by an
  editor, a shape written by a newer version of the tool), connecting could
  drop every hook you had set up for that event, or leave a second copy of
  Keepresso's own hook that fired twice and could not be removed again.
  Anything unrecognised is now left exactly as it was.

- **Connecting loosened the settings file's permissions.** Writing the hooks
  reset the file to the default permissions, so one deliberately restricted to
  your account became readable by anyone on the Mac. Its permissions are now
  put back as they were.

## [1.18.0] - 2026-07-24

### Added

- **Wake for scheduled AI runs.** Keepresso can now sync the recurring tasks
  your local AI tools schedule (Claude Desktop local routines, Codex
  automations), wake the Mac a few minutes before each run, and hold it awake
  for a short window so the run isn't skipped, even with the lid shut. It reads
  only the schedule and name, never the task's prompt, and ignores cloud
  routines (those run on the vendor's servers whether the Mac is awake or not).
  For a run longer than the window, an agent can hold a Keepresso lease to keep
  the Mac awake until it finishes. Turn it on in Preferences ▸ Automation ▸
  Scheduled AI runs, then switch on each tool you want woken for (Claude
  Desktop, Codex), each off until you opt in so nothing you don't use is ever
  woken for. See `docs/AUTOMATION_SYNC.md`. Inspired by @quasar2333's
  power-orchestration work in #3, reworked into an extensible framework that
  syncs several schedulers.
- **Keep awake for calls in a specific app.** A new trigger holds the Mac
  awake only while a chosen app is using the microphone, that is, while it is
  on a call (Slack, Discord, Zoom, and the like). A foreground app or an
  always-connected external microphone no longer counts on its own. Add it in
  Preferences ▸ Triggers under "Microphone in use by app", choosing the app
  that is on the mic right now, a common call app, or any app you pick. No
  extra permission needed. Suggested by @joshuas99 (#5).
- **Dim the display instead of leaving it lit.** When a session is holding the
  display awake, Keepresso can drop the built-in screen to its dimmest a few
  minutes after you step away, keeping it awake but dark, then restore your
  brightness the moment you return or the session ends. Kinder to the panel and
  the battery on overnight sessions than a screen left fully lit. Turn on "Dim
  the display when idle" under Prevent display sleep.

### Changed

- **Ending automation leases is now a menu action.** While leases are live,
  the menu offers "End Automation Leases" in place of "Pause Triggers", so
  stopping agent work and pausing triggers are two deliberate steps. Pausing
  or turning off triggers no longer stops a session that live leases are
  sustaining: the leases keep it, and ending them is the explicit gesture.
- **A clearer first-run welcome.** The welcome window is now a short three-step
  flow that explains how Keepresso works as you go (the cup, triggers, and the
  built-in battery and heat safety), instead of one long page. You can reopen it
  any time from the menu under "Welcome to Keepresso…".
- **Cloud Gaming preset holds through downloads.** The built-in Cloud Gaming
  preset now also stays awake while Steam is downloading, matching the local
  Gaming preset.

### Fixed

- **"Until a time" keeps the Mac awake instead of sleeping it.** Choosing a
  stop time while triggers were on, but no trigger was currently met, could
  start and then immediately end the session, running your end-of-session
  action (sleep or lock) moments later. It now takes manual control first,
  like the menu's Keep Awake, so the Mac stays awake until the time you picked.
- **Your settings survive an unrecognized trigger.** Opening settings written
  by a newer version (after a downgrade, or importing an exported file) no
  longer resets everything to defaults when they contain a trigger this
  version doesn't know. The unknown trigger is skipped and the rest of your
  configuration is kept.
- **Automation commands no longer pop the Setup window.** A `keepresso://`
  URL arriving with no window to claim it (the lease doorbell, a Shortcuts
  command) could make macOS present the Setup checklist out of nowhere.
- **The menu tells leases "held" from "waiting" apart.** During a battery or
  thermal pause the lease rows now say the leases are waiting for the pause
  to lift instead of claiming the Mac is held awake. `keepresso lease
  heartbeat` also reports whether the Mac is actually being held right now.
- **Waking no longer triggers a stale end action.** A lease that expired
  while the Mac slept used to run your end-of-session action (sleep, lock)
  moments after you woke the Mac. A lease end noticed late now skips the
  action, matching timed sessions.
- **Lease expiry survives clock changes.** Setting the clock backwards no
  longer extends live leases by the size of the jump; their horizons stay
  anchored to the present.
- **The MCP server accepts null request ids.** Requests with a JSON-RPC
  null id are answered, and notifications carrying one are ignored instead
  of being answered with an error.

## [1.17.0] - 2026-07-23

### Added

- **Automation leases.** Scripts and AI agents can now hold the Mac awake
  through bounded leases: `keepresso lease acquire` with a time limit the
  owner must keep renewing, `heartbeat`, `release`, and `list`. Live leases
  show in the menu with their countdowns, Stop ends them all, and the Mac
  can sleep again (running your end-of-session action) after the last one
  finishes. A crashed tool's lease simply expires. Governed by a new
  Preferences ▸ Automation switch, on by default. The lease concept was
  inspired by a proposal from @quasar2333 in PR #3.
- **MCP server for agents.** The app bundle now ships `keepresso-mcp`
  (Contents/Helpers), a Model Context Protocol server any MCP-capable agent
  can use to manage leases, read Keepresso's status, and read the system
  wake schedule.
- **Bundled agent skill.** A ready-to-install skill folder
  (Contents/Resources/AgentSkill/keep-awake) teaches an agent the whole
  protocol, both the `keepresso` command line and the MCP server.
- **Wake schedule for automation, opt-in.** `keepresso wake status` reads
  the system's scheduled wakes for anyone. `keepresso wake set` / `clear`
  (and the matching MCP tools) can change the schedule, but only while the
  new "Allow automation to change the wake schedule" switch is on. It is
  off by default because a scheduled wake is a system-wide change applied
  by the administrator helper.
- **Teach your agent in one click.** Preferences ▸ Automation reveals the
  bundled skill so you can install it straight from disk. For agents
  without a skills folder it copies the full skill as paste-ready
  instructions, and MCP setup snippets are ready for Claude Code, Gemini
  CLI, Grok, and Codex.
- **Game controller trigger and display comfort.** A new "Game controller
  connected" trigger counts any connected gamepad, including the Steam
  Controller, which macOS itself never reports as one (detected
  permission-free at the hardware level, and only while the controller is
  actually on, not just its receiver plugged in). An opt-in switch reports
  user activity during controller play, so gamepad-only sessions stop
  dimming the display mid-game.
- **Steam download trigger.** A new "Steam is downloading" condition keeps
  the Mac awake while a game actually downloads or updates, in any Steam
  library, and lets it sleep once it finishes or you pause it. Reads
  Steam's own bookkeeping plus live download activity, with no permission
  needed.
- **Gaming preset.** A new built-in preset covers a gaming session end to
  end: playing (or a cloud client), a controller in hand, a Steam download
  running, or sustained traffic above 1 MB/s (launcher patches). Cloud
  Gaming gains the controller condition too.
- **High CPU priority for the game, opt-in.** The Gaming & Streaming
  Setup can raise the active game or streaming client's CPU priority
  through the administrator helper while you play, so background work
  cannot steal frames. Normal priority comes back when you stop playing,
  and always when the game quits.

### Changed

- **A tidier menu panel and Setup window.** The panel's live statuses
  (automation leases, fan boost, AWDL pause) now share one card instead of
  trailing as loose captions. The AWDL watchdog introduces itself as the
  stutter fix it is, with a plain-words explainer and a live animation
  while pausing, and helper-only controls show a lock with an inline
  install instead of a dead switch.

### Fixed

- **Closed-display mode restores your exact sleep setting.** Releasing a
  sleep hold (or recovering after a crash) now puts `pmset disablesleep`
  back to the value it had before the hold, instead of always 0. If you
  keep the setting enabled yourself, Keepresso no longer switches it off
  behind your back.

### Security

- **Imported settings can't run commands unseen.** Importing a settings file
  now brings in any shell-command event hooks switched off. Review and
  re-enable the ones you trust under Preferences ▸ Automation, so a shared or
  downloaded settings file can't run a command behind your back.
- **Safer updates and tighter internals.** The auto-updater is pinned to an
  exact Sparkle version with its signing tools verified by checksum, and the
  agent-hook and administrator-helper commands are hardened against untrusted
  input. No change to how the app behaves day to day.

## [1.16.1] - 2026-07-18

### Fixed

- **Improved performance and reduced CPU usage.** Animations and status
  refreshes now pause whenever their window is closed or hidden.

## [1.16.0] - 2026-07-18

### Added

- **Outbound event hooks.** Preferences ▸ Automation can run a Shortcut, POST a
  webhook, or run a shell command when something happens: session started or
  ended, a trigger fired or released, the battery or thermal pause hit, the
  thermal stage changed, or an AI agent went idle. Useful for a push to your
  phone (ntfy, or a Shortcut) when an overnight agent finishes.
- **Count waiting as working.** The AI agent rule can optionally treat a hook
  `waiting` state as still working, for unattended overnight runs that sit on
  a prompt. Off by default, and a pending approval still always counts as working.
- **Scheduled wake.** Preferences ▸ Automation can install a one-shot or
  repeating system wake through the administrator helper, then optionally
  start a keep-awake session (or leave triggers in charge) when the Mac
  actually wakes, so overnight jobs do not lose the race to idle sleep.
  Reliable on AC power. On battery the firmware may skip the wake.
- **Activity that survives a relaunch.** Preferences ▸ Activity keeps the
  decision log on disk and shows a simple seven-day summary of how long
  Keepresso held the Mac awake (and battery drop when both ends of a session
  had a reading).

### Changed

- **The thermal safety net now guards the closed lid.** "Pause when running
  hot" is a protection for a Mac that cannot help itself: one held awake with
  the lid shut (closed-display mode) and then forgotten, maybe slid into a
  bag. The net now acts only in that trapped state, lid closed with the sleep
  override on. When sustained heat reaches the pause stage it always switches
  the override off as well, so the Mac can truly sleep and cool (the separate
  "Also switch off closed-display mode" toggle is gone, that lift is the
  point of the pause). Opening the lid ends the emergency on the spot: fans
  return to the system and the session resumes. With the lid open, macOS's
  own thermal management is in charge, as it should be, and desktops (no lid
  to trap heat behind) no longer show the Thermal section.
- **Richer end-of-session actions.** When a session ends on its own, Keepresso
  can now also lock the screen or sleep the Mac (alongside sleep the display
  and start the screen saver). Battery and thermal pauses no longer fire the
  action, a brief restart cancels it, and waking after the Mac slept past a
  timer no longer re-locks or re-sleeps the display. The picker lives under
  Preferences ▸ Automation with the new event hooks.

## [1.15.0] - 2026-07-17

### Added

- **Right-click the cup.** The menu-bar icon now has a native context menu
  (right-click or control-click) with the app entries: Preferences, Headless
  Setup, Gaming & Streaming, About, Check for Updates, and Quit. Left click
  keeps opening the panel as always. Thanks to @ruzickap for the suggestion
  (#1).
- **Show less.** A slim disclosure row at the bottom of the menu panel folds
  the option toggles and app entries away, leaving just the status and the
  keep-awake controls. The choice sticks across launches, and everything
  hidden stays one right-click away.
- **The battery pause explains itself when poked.** Turning Keep awake on
  while the low-battery pause is holding can't start a session (it would only
  die again on the next battery reading), so the switch snaps back. The status
  card now shakes on each attempt, pointing at the line that explains the
  pause, instead of appearing to ignore the click.
- **A thermal safety net.** Keepresso can hold a Mac awake through heavy load,
  with the lid closed, even on battery. Now it can also watch the heat.
  Preferences ▸ General ▸ Thermal watches either macOS's own thermal pressure
  (works on every Mac) or temperature sensors you pick from a live list, and
  once the reading stays over your threshold for a sustained time it
  escalates: first, optionally, it boosts the fans to a chosen strength
  (never below what the system already chose, silent through the
  administrator helper), and if the Mac stays hot, it pauses the session,
  refuses restarts with the same explanatory shake as the battery pause, can
  switch off closed-display mode, and tells you why in a notification.
  Everything restores itself once temperatures recover, with hysteresis so a
  reading hovering at the threshold never flaps. Fans are forced through a
  new helper verb that fails safe: the boost dies with the app connection,
  and a crash marker restores auto control at the next daemon start.
- **Prove the fans before you need them.** Next to the boost strength slider,
  a "Test Fans" check steps the fans through 50, 70, and 90 percent for about
  12 seconds, reading every fan's speed at each level and the hottest sensor
  along the way, then hands control back and answers plainly whether the
  whole path (helper, firmware, readings) can be trusted: "All good. Fan 1:
  0 → 4800 rpm (max 5348)." A real heat emergency always outranks the test:
  the safety net cancels it and takes the fans for itself.
- **The privileged thermal controls know their place.** Watching temperatures
  and pausing the session never need the administrator helper. Boosting fans
  and lifting closed-display mode do (fan writes are root-only, and an
  unattended safety action must never ask for a password). Those two now sit
  behind a single lock row while the helper isn't installed, with Install one
  click away right there and the approval step walked through in place,
  instead of live-looking toggles warning underneath.
- **Glass, your way.** Preferences ▸ General ▸ Appearance adds a see-through
  slider for the menu-bar dropdown. At 0% its glass is fully frosty, backed
  by blur and a wash that guard readability on any wallpaper. Sliding
  toward 100% thins that backing away until the panel is the system's bare
  Liquid Glass and the desktop shines through. The default is halfway, 50%.
  Changes apply live, only the dropdown is affected (windows keep their
  standard look), and the system's Reduce Transparency accessibility
  setting always wins.
- **Helper updates take care of themselves.** The helper service ships inside
  the app, so an app update replaces it on disk automatically. The only
  leftover is the pre-update service still running in memory, which Keepresso
  now recognizes by version, retires in the background, and reports in
  Preferences while it lasts (usually under a minute). No reinstall, no
  password, no new approval, and no more risk of the updater mistaking the
  old-but-healthy service for a broken one.

## [1.14.0] - 2026-07-16

Theme: Keepresso learns when your AI agent is actually working.

### Added

- **Stop in 15, one click.** While a session runs, the menu shows a row of quick
  "Stop in" buttons (15 min, 30 min, 1 h out of the box) that convert the running
  session to end that much later, so the Mac goes back to sleeping on its own and
  you don't have to remember to toggle it off. The countdown continues the
  session rather than restarting it, clicking another button simply replaces the
  countdown, and the durations are editable (up to four) in Preferences ▸
  General. An optional heads-up in Preferences ▸ Reminder warns you a few minutes
  before any timed session ends.
- **A trigger that knows when your AI agent is actually working.** The new
  "AI agent is working" condition (Preferences ▸ Triggers ▸ Add ▸ Apps &
  Activity) detects coding-agent sessions (claude, codex, gemini, grok, agy,
  aider, goose, and friends) in your terminals and keeps the Mac awake only
  while one is actually working. Where an agent streams a session transcript
  to disk (claude, grok, codex), a fresh write counts as direct proof of
  work, even through long zero-CPU network waits; everywhere else the
  decision uses the CPU of the agent's processes and tool calls, measured
  against each session's own learned idle level, so a TUI that animates
  while idle and a near-silent one are both judged fairly. Once every
  session goes idle, the Mac may sleep after a configurable grace
  (instantly, 1, 3, 5, or 10 minutes, three by default) with a gaming-style
  countdown in the menu. The menu lists each detected session with a live working / idle
  state, and the built-in "AI Agent" preset now applies this rule instead
  of its old process-name rules, so an agent left open no longer pins the
  Mac awake around the clock. If you applied the old AI Agent preset, apply
  it once more to move your live rules to the new condition.
- **Claude Code can tell Keepresso exactly what it's doing.** An opt-in
  integration (Preferences ▸ Triggers ▸ the AI agent rule) installs Claude Code
  hooks that report each session's real state, so there's no guessing from CPU
  at all: a session is working when Claude says it is, and at rest when it says
  that. A pending permission prompt counts as working, so the Mac stays awake
  while it waits for your answer, but an abandoned prompt settles back to rest
  instead of pinning the Mac awake forever. Sessions are listed by where they
  run ("claude (Claude app)", "claude (IDE)", or the terminal), and background
  subagents count as work even when the main turn has ended.
- **The menu panel does more, in less space.** The low-battery pause moved out
  of Preferences and into the menu, as a switch with an inline 10-90% slider
  that shows the level you're picking (it only commits when you let go, so
  dragging past the current charge can't stop your session). "Only while
  brewing" joins it, the battery rows appear only on machines with a battery,
  and small (i) buttons explain what each one does. Every switch
  in the app now lines up flush right at one size, in the menu, the Gaming &
  Streaming window, and the welcome screen. Working sessions pulse with Claude
  Code's console spinner, in Claude's terracotta for Claude rows and green for
  other agents.
- **Every setting explains itself.** Small (i) buttons now sit beside each
  Preferences section, the trigger conditions, and the any/all rule: a click
  explains what the setting actually does, when it doesn't apply, and what it
  costs (a password prompt, a permission, battery). The explanations that used
  to sprawl under a section as fine print are in there now, so each section
  keeps one plain line of caption and the tabs stay scannable. New ground gets
  covered too: what a trigger is and when it overrides the manual switch, what
  a preset is and what renaming a built-in does, what "any" and "all" mean,
  what each condition category watches and which ones ask for a permission,
  what the reminder is for (and that it never stops a session itself), and why
  a drive needs keeping awake at all.
- **Preferences reads as one window.** The Triggers tab is now a grouped form
  like every other tab, with its own Triggers and Presets sections. Every tab
  leads with a section header (Reminder, Disk, Presence, Menu bar, Battery,
  Welcome), and General is ordered by what you reach for most: Startup, the
  global shortcut, and Language right under Keep awake, hardware-specific
  settings further down, maintenance last. The battery threshold is the same
  slider as the menu's, so the two always agree.
- **Desktops get the sleep override under an honest name.** On a Mac with no
  battery (mini, Studio, Pro) the closed-display switch used to talk about
  lids. It's now called "Disable system sleep" in the menu and Preferences,
  with wording to match: the same pmset switch, presented as what it is on a
  desktop, a hard never-sleep override you turn off when you're done.

### Fixed

- **Built-in presets keep up with updates.** An improved built-in preset (the
  AI Agent preset gaining the new working rule) never reached you if an older
  version had already seeded it, so the welcome screen and the presets menu
  offered two different rule sets under one name. Un-renamed built-ins now
  refresh to their current definitions on launch. Renamed ones are yours and
  stay untouched, deleted ones stay deleted.
- **Windows opened from the menu are properly in front.** A window opened from
  the menu bar could come up half active, drawn in the inactive gray style with
  clicks inside it doing nothing until you switched away and back. Keepresso now
  detects that state and repairs it, and only that state: clicking into another
  app right after a window opens no longer pulls focus back.
- **"Only while brewing" says what it means in Chinese and Korean.** The label
  read as a bare "only while running", which could mean the app or anything
  else. It now names the keep-awake session in Simplified Chinese, Traditional
  Chinese, and Korean, in the switch and everywhere the text quotes it. Thanks
  to @ivoidcat for the report and first fix (#2).

### Notes

- **Downgrading resets settings.** Settings saved by 1.14 include the new
  agent-activity rule, which older versions can't read: launching 1.13 or
  older afterwards starts Keepresso from defaults.

## [1.13.0] - 2026-07-12

Theme: Keepresso now speaks fifteen languages.

### Added

- **Keepresso speaks fifteen languages.** English, German, Spanish, French,
  Hungarian, Italian, Japanese, Korean, Russian, Brazilian Portuguese, Turkish,
  Polish, Ukrainian, Simplified Chinese, and Traditional Chinese. A Language
  picker in Preferences and on the Welcome screen switches between them, or
  follow the system language (the default). Everything is translated: the menu,
  the Setup and Gaming & Streaming screens, notifications, VoiceOver labels, and
  the desktop widgets.
- **The battery pause explains itself.** When Keepresso pauses a session because
  the battery ran low, it now says so in a notification (the charge level, and
  that plugging in resumes it) instead of just going quiet. The menu-bar cup
  shows the pause as a last sip of coffee in the system's low-power yellow, and
  the dropdown's cup matches. Desktops with no battery hide the battery controls
  entirely.
- **Readiness rows lead with their subject.** Each row on the Setup and Gaming &
  Streaming screens now opens with its own icon (Wi-Fi, Ethernet, game
  controller, lock, bell) tinted by its status, with a small corner badge so ok,
  tip, and warning still read by shape.

### Fixed

- **Clicking a notification no longer opens a second Keepresso.** A click on one
  of Keepresso's notifications could make macOS launch a duplicate copy that ran
  alongside the first, each holding its own power assertions. A launch that finds
  an older copy of itself already running now hands back to it and quits.
- **The welcome window comes back until you press Get Started.** Switching your
  language on the Welcome screen (which relaunches the app) no longer counts as
  finishing onboarding, so the welcome returns on each launch until you confirm
  in the language you settled on.
- **Old copies stuck in the Trash are handled properly.** When an update leaves a
  previous copy in the Trash and macOS blocks Keepresso from removing it,
  Keepresso now posts a notification you can click to open the Trash and delete
  it yourself, instead of letting the leftover copy quietly disable the
  background helper.

## [1.12.0] - 2026-07-09

Theme: a livelier cup, and updates that clean up after themselves.

### Added

- **The cup now pours.** Starting a session fills the menu panel's cup with
  a short pour animation, the steam rising once the pour lands, and stopping
  drains it. The welcome window leads with the same brewing cup and pours it
  the moment you pick how you use your Mac.
- **The menu panel moves like it means it.** Countdowns roll their digits
  like a timer, trigger checkmarks swap in place, and the panel morphs
  smoothly between its states instead of jump-cutting. Everything respects
  the system's Reduce Motion setting.
- **Liquid Glass, where it belongs.** On macOS Tahoe the primary buttons and
  the accented cards use the real glass material with the same warm copper
  tint everywhere; earlier systems keep the familiar frosted look.
- **Readable on ultra-dense screens.** On native 4K/5K resolutions and
  laptop More Space modes, where a point is physically tiny, the menu panel
  and the welcome window scale their text and layout up based on the
  screen's actual density. Normal configurations are untouched.
- **Windows open where you expect.** Preferences, Setup, Gaming & Streaming,
  About, and the welcome open centered and in front now, instead of wherever
  macOS last left them (or behind the app you were using), and they don't
  stay on top of anything afterwards.

### Fixed

- **Updates remove the old app copy properly.** The previous version that an
  update pushes into the Trash is now deleted before Keepresso first talks
  to macOS's background-task records, closing the last gap that could get
  the helper disabled after an update (previously that could take a manual
  Trash empty).
- **The helper hands off cleanly across updates.** The app no longer keeps
  the old helper process serving after an update: the freshly installed
  binary takes over within moments, and anything the helper was holding
  carries over without a password prompt.
- **The welcome window fits every screen.** On low resolutions it scrolls
  inside the visible screen, with a clear "more below" cue and the Get
  Started button always in view, instead of running off under the Dock; it
  also adapts when the resolution changes while Keepresso is running.
- **The Triggers tab sits left like every other tab** instead of floating
  centered while the trigger switch is off.

## [1.11.2] - 2026-07-09

Theme: the helper stays on.

### Fixed

- **The helper's background switch no longer keeps turning itself off.** Old
  copies of Keepresso left in the Trash by an update (Homebrew upgrades and
  manual reinstalls both put one there) made macOS re-disable the helper
  minutes after every repair or reinstall, over and over. Keepresso now finds
  those stale copies, by remembering where it last ran from and by reading
  macOS's own background-item records, and deletes them by itself before
  repairing, so the fix finally sticks.
- **The repair window tells the truth now.** Before offering a reinstall,
  Keepresso checks the system's records: if the real problem is that the
  background switch is off, the window says exactly that (System Settings,
  Login Items & Extensions, App Background Activity) and flips to "All set"
  by itself the moment you turn it on, even when macOS's status API never
  notices the change.
- **Removing the helper explains what you'll see.** After a removal, System
  Settings can keep showing a leftover Keepresso row under App Background
  Activity until macOS refreshes its list (a restart clears it). The status
  in Keepresso now says so instead of looking like the removal failed.
- **Development builds keep their hands off.** A copy of Keepresso running
  from outside the Applications folder no longer touches the helper's
  registration at all; even a status check from one could hand the
  registration to the wrong copy and get the helper disabled.

## [1.11.1] - 2026-07-08

Theme: the helper heals itself.

### Fixed

- **The helper survives updates and reboots for real now.** macOS could lose
  the helper's launch registration after an app update followed by a restart
  (the system record kept pointing at the old app copy), leaving the helper
  installed but unreachable: closed-display mode and AWDL pausing then failed
  with a confusing flag-file error. Keepresso now checks the helper at launch
  and whenever a privileged switch fails, and repairs the registration by
  itself, silently and without a password, in the common case. Errors from
  the helper path now say what actually happened ("the helper isn't
  responding") instead of blaming a flag file.
- **When the repair does need you, it's unmissable.** If macOS insists on a
  fresh approval, or the helper stays unresponsive after a repair, a small
  window opens front and center and walks through the single step (approve in
  Login Items, or reinstall), updating live and confirming success on its
  own. The menu also shows a warning row with a Fix button until it's
  resolved, and a failed engage retries in the same session once the helper
  is back.

### Added

- **Pick the AWDL resume delay.** Gaming & Streaming now has a "Resume AWDL
  after leaving the game" picker (10 seconds to 5 minutes, 1 minute as
  before), so quick alt-tabs don't flap the radios but AirDrop and Handoff
  can come back as fast as you like. Changes apply immediately, even to a
  countdown already running.

## [1.11.0] - 2026-07-07

Theme: one password, ever.

### Added

- **The administrator helper: one password, ever.** A small privileged helper
  service (Preferences > General > Administrator helper) now handles
  closed-display mode and AWDL pausing. Install it once, approve it under
  System Settings > Login Items (macOS asks for your administrator password
  that one time), and every privileged switch after that is instant and
  silent: no more password prompt on each app launch for "Only while brewing"
  or the AWDL watchdog. The helper survives restarts and app updates, can
  only flip those specific switches, restores everything if the app quits or
  crashes, and can be removed again from the same place. Without it,
  everything keeps working the old way, with the per-run prompt. The helper
  sits at the top of Preferences > General, and the welcome screen offers it
  as a one-time setup step on first launch.
- **The CLI on PATH for DMG installs.** The helper also creates the
  `/usr/local/bin/keepresso` link (and re-heals it after the app moves or
  updates), so the command-line tool just works on a drag-installed copy, not
  only via Homebrew. It never touches a file it didn't create.

### Fixed

- When the old-style password prompt is triggered in the background (a
  trigger-started session engaging "Only while brewing"), Keepresso now also
  posts a notification saying the password is needed and why, instead of
  leaving an unexplained dialog behind other windows. That notification was
  previously dropped by macOS whenever Keepresso was the active app; it now
  shows reliably. The in-app notes point at the helper as the way to stop
  the prompts for good, and no longer flash under a toggle during quick,
  prompt-free operations.

## [1.10.0] - 2026-07-07

Theme: closed-display mode that follows the session, and the website's copper
inside the app.

### Added

- **Closed-display mode, only while brewing.** A new "Only while brewing"
  option (Preferences > General > Closed-display mode) ties the lid-closed
  keep-awake to the session: it switches on when a keep-awake session starts
  and back off when the session ends or the app quits (even after a crash),
  instead of staying on globally until you remember to turn it off. Your
  administrator password is asked once per app run, not at every flip;
  enabling the option authorizes right away so a trigger-started session
  never pops a surprise password dialog. The manual toggle still works and
  still wins mid-session.

### Changed

- The app's accent now matches the website's burnt-copper palette (copper in
  light mode, soft copper in dark), across the menu, Preferences, the setup
  windows, and the widgets.

## [1.9.0] - 2026-07-06

Theme: a command-line tool, and reliability fixes from a full-history review.

### Added

- **The `keepresso` command-line tool.** A caffeinate-style CLI, shipped inside
  the app bundle and linked onto PATH by the Homebrew cask. `keepresso start /
  stop / toggle / status` drive the app; `keepresso -t <seconds>`, `-w <pid>`,
  `-i`, `-d`, and `-u` hold a power assertion directly, so scripts and
  pipelines can block on it even when the app is not running. `keepresso help`
  lists everything.
- The app now mirrors its session state to
  `~/Library/Application Support/Keepresso/status.json` (JSON, ISO 8601 dates)
  for the CLI and other tooling to read.

### Fixed

- Battery auto-pause no longer fights a manual start. Starting a session (menu,
  hotkey, widget, or URL) while paused on low battery used to activate for one
  second and then stop again, firing the session-end notification or action;
  the pause now holds, the menu explains it, and plugging in lifts it.
- The desktop widget buttons and the Control Center toggle now launch Keepresso
  when it isn't running, instead of silently doing nothing.
- The widgets no longer show "Brewing" after a crash or force quit: they check
  that the app is actually running, and a timed session whose end already
  passed renders as off.
- Idle widget text is readable in light mode (it could blend into the dark
  tile before).
- On a first launch from the DMG, the welcome window now appears after the app
  moves itself to Applications, not in the copy that is about to quit (which
  lost it forever).

## [1.8.0] - 2026-07-06

Theme: onboarding, portability, and two new triggers.

### Fixed

- App-based trigger conditions now show the app's name instead of its raw bundle
  identifier. The menu's condition list and the rules editor read "NVIDIA
  GeForce NOW is running" rather than "App com.nvidia.gfnpc.mall is running";
  the Cloud Gaming and Remote Control presets and any rule added from the
  running-apps menu carry a friendly name.
- The global keep-awake shortcut no longer springs back when triggers are
  active. Pressing it now pauses trigger gating (the same in-memory pause as the
  menu's Pause Triggers), so the toggle sticks and the menu shows "Resume
  Triggers", instead of the gate turning the session back on a second later.

### Added

- **Export and import settings.** Back up your settings, triggers, and presets
  to a JSON file, or move them to another Mac, from Preferences > General. The
  file is version-stamped and validated on import.
- **Keep awake until a download finishes.** A new trigger that watches a folder
  you pick (Downloads by default) and holds the Mac awake while an in-progress
  download file (.crdownload, .download, .part, and the like) is present, then
  lets it sleep once the transfer completes. Holds for 30 seconds between files
  in a batch. Add it from Triggers > Apps & Activity > Downloads.
- **Network-activity trigger.** Keep awake while a large transfer is running,
  even when no single app or process rule fits. Fires while smoothed throughput
  stays above a threshold you choose, with the same moving-average and hysteresis
  the CPU-load trigger uses so a brief burst doesn't start a session. Add it from
  Triggers > Network & Devices > Network activity.
- **Welcome window.** A short first-run window points out that Keepresso lives in
  the menu bar (no Dock icon) and offers one-click setup: pick how you use your
  Mac (agentic coding, gaming and streaming, meetings and calls, remote access)
  to apply the matching triggers, plus launch-at-login and notifications. Shown
  once on a new Mac; reopen it any time from Preferences > General. Existing
  users aren't shown it on upgrade.
- **Liquid Glass app icon.** A new macOS 26 app icon built with Icon Composer,
  with light, dark, and tinted appearances and the Liquid Glass material.

## [1.7.0] - 2026-07-06

Theme: remote-work presence and everyday control.

### Added

- **Keep me active (defeat idle detectors).** A plain power assertion keeps the
  Mac awake but doesn't reset app-level or enterprise idle detection, so
  remote-desktop and VDI sessions, meeting presence (Teams, Slack), and
  corporate idle-logout still mark you away. An opt-in "Keep me active" mode
  reports activity to macOS too, on the supported prompt-free path. It only
  steps in once you've been idle a few seconds, so it never nudges the pointer
  while you're using the Mac or gaming.
- **Global hotkey.** A system-wide keyboard shortcut to toggle keep-awake from
  any app, recorded in Preferences. Carbon-based, so it needs no Input
  Monitoring or Accessibility permission.
- **Start on launch.** Optionally begin a keep-awake session the moment
  Keepresso launches, for an always-on Mac that shouldn't need a rule.
- **"Held by <app>" in the menu.** When Keepresso is idle but the Mac still
  won't sleep, the dropdown names the app holding it awake (Chrome, coreaudiod).
- **Session-end notification and action.** Optionally get notified when a
  session ends on its own (a timer expiring, triggers dropping), and run an
  action: sleep the display or start the screen saver. Off by default.

### Gaming & Streaming

- **Auto AWDL pause just works.** Automatic mode now watches for a game (or a
  cloud-gaming app) on its own, with no "Playing a game" trigger to set up.
- **One password, up front.** Enabling auto mode authorizes the AWDL helper once,
  right then, so it never pops a password dialog over a running game. The prompt
  now explains what it's for (and that the "osascript" dialog is Keepresso).
- **Live status.** The Gaming & Streaming window and the menu show whether AWDL
  is paused for a game, paused manually, or counting down a grace after a game
  closes; a manual "Pause AWDL now" off cancels the countdown instead of letting
  it re-engage.
- **Optional notifications** when auto mode pauses and resumes, plus an always-on
  notice when your password is needed (even behind a fullscreen game).
- **Clearer Wi-Fi channel advice.** The 5 GHz suggestion now names the right
  social channel by region: 44 in the EU, 149 in the US, Canada, and elsewhere
  UNII-3 is allowed. The 2.4 GHz warning points at the 5 GHz channel to move to.
- A trigger condition in its grace window now shows amber with a countdown in the
  menu, so a lingering "Playing a game" reads as timed rather than stuck.

### Fixed

- The menu dropdown no longer stays open behind the windows it opens
  (Preferences, Setup, Gaming & Streaming, About).
- Battery auto-pause now only kicks in while actually running on battery: a low
  charge on AC (even while charging up) no longer pauses the session, and a
  gate-held session no longer flaps right at the cutoff. The menu explains a
  battery pause instead of just looking idle.
- The 5-minute gaming grace (and other grace windows) is no longer silently lost
  when combined with other conditions under "any"/"all".
- URL, Shortcuts, and widget stops are logged accurately instead of as "Stopped
  manually".
- Assorted correctness and accessibility fixes, and a house-rule copy pass.

### Under the hood

- Fewer per-second system reads on the common configuration, and a leaner
  internal structure (no behavior change).

## [1.6.0] - 2026-07-05

- **Gaming trigger.** A "Playing a game" condition: stay awake while a game
  is in front. Detects apps that declare a games category, anything running
  from a Steam library (many Steam games skip the declaration), and the
  cloud and game-streaming clients: GeForce NOW, Boosteroid, Parsec,
  Moonlight, Shadow. A five-minute grace means alt-tabbing to Discord or a
  walkthrough doesn't drop the session.
- **Gaming & Streaming Setup.** A new window from the menu, answering "why
  does my stream or cloud game stutter every second". macOS hops the Wi-Fi
  radio off-channel for AWDL (AirDrop, Handoff, Sidecar) about once a
  second, which shows up as 50 to 100 ms ping spikes; the window has a
  built-in jitter test that pings for ten seconds and says in plain words
  whether your connection is clean, congested, or showing exactly that
  once-a-second AWDL signature.
- **AWDL pause.** The fix, session-scoped and no daemon: a toggle keeps AWDL
  off while Keepresso runs, restoring everything (AirDrop, Handoff, Sidecar,
  Continuity Camera) the moment you turn it off or quit, even after a crash.
  Your password is needed once per launch; after that the switch is instant.
  An optional automatic mode pauses AWDL while a game is keeping the Mac
  awake and resumes it when you stop playing.
- **Radio hygiene checks.** The same window checks your setup: wired network
  available (the most reliable fix), Wi-Fi channel alignment with AWDL's
  social channels (149 in the US, 44 most elsewhere, at 80 MHz) with a
  warning on 2.4 GHz, Bluetooth sharing the radio, plus plain-language notes
  on Game Mode (it turns on by itself when a game runs full screen) and
  cloud gaming in the browser (Xbox Cloud Gaming has no app to detect; the
  Audio playing condition covers it). No permission prompts anywhere on this
  screen.
- **Cloud Gaming and Remote Control presets.** Cloud Gaming pairs the gaming
  condition with the GeForce NOW and Boosteroid apps so queueing and
  downloads keep the session alive. Remote Control stays awake while you're
  actively driving another machine over TeamViewer, AnyDesk, or Parsec,
  deliberately only while the app is in front, so a host idling in the
  background never pins your Mac awake.
- **Tidier condition menu.** Adding a trigger condition is now three grouped
  menus (Power & Display, Network & Devices, Apps & Activity) instead of one
  long scrolling list.

## [1.5.0] - 2026-07-04

- **Desktop widgets.** Keepresso on the desktop (and in Notification Center),
  in the brand's caramel-on-roast look with the real cup mark. The small
  widget is a one-tap toggle: the cup fills and steams while brewing, with a
  live countdown for timed sessions. The medium widget adds Start/Stop and
  Pause/Resume Triggers buttons next to the status. Widgets work on macOS 14
  and later; the buttons drive the running menu-bar app.
- **Control Center toggle (macOS 26).** A Keep Awake control for Control
  Center, wearing the brand cup as a custom symbol. Flipping it starts or
  stops the session, launching Keepresso first if it isn't running.
- **Bluetooth device trigger.** Stay awake while a chosen paired device
  (headphones, a keyboard, a controller) is connected; the condition menu
  lists your paired devices. A 30 second release grace rides out the brief
  drop when a device hops between hosts. Uses the system Bluetooth
  permission; the Setup screen warns if a saved rule lacks it.
- **Calendar trigger.** Stay awake while a calendar event is in progress,
  covering scheduled sessions the camera/mic conditions can't see. All-day
  events never count (a birthday shouldn't keep the Mac up for 24 hours).
  Needs full calendar access, requested with one click from the condition
  menu.
- **Restore default presets.** Deleted a built-in preset? The preset menu's
  new "Restore default presets" brings back the missing ones, leaving your
  own and renamed presets untouched.

## [1.4.0] - 2026-07-03

- **Camera and microphone triggers, with a Meetings preset.** Stay awake
  while anything is using the camera or the mic: the same device state that
  drives the menu bar's green dot, read without ever touching the stream, so
  there is no permission prompt. One rule covers every meeting app at once,
  including calls running in a browser tab that app rules can't see. A new
  built-in Meetings preset (camera or mic) sets it up in one click.
- **Audio-playing trigger.** Stay awake while sound is playing: music, a
  video, a podcast. A 30 second release grace rides out track gaps and brief
  pauses so the session doesn't flap.
- **VPN trigger.** Stay awake while a VPN is connected, covering profile
  VPNs (IKEv2, L2TP) and Network Extension tunnels (WireGuard, Tailscale,
  OpenVPN Connect, corporate clients).
- **Activity pane: why is my Mac awake?** Preferences ▸ Activity shows every
  app's live power assertions (the readable version of
  `pmset -g assertions`), so you can see exactly what's preventing sleep,
  whoever's doing it, plus a decision log of why each Keepresso session
  started or stopped: which trigger, a timer expiring, the battery pause, or
  a manual or scripted command.
- **Brand cup in the menu bar.** The menu bar icon is now the actual brand
  mark (espresso cup with the crema stripe, handle, saucer, and steam), drawn
  as a crisp template image: filled with steam while brewing, an outline while
  idle. The dropdown header uses the same cup, so the mark matches from the
  bar to the app icon. The stock SF Symbol cup (and its shimmer, the one
  animation the snapshotted label allowed) is gone.
- **Readable glass on any wallpaper.** The menu panel and the glass windows
  (Preferences, Setup, About) now layer a subtle blur-and-tint plate under
  their content, so text stays sharp over very dark or busy desktops while
  the surfaces still read as Liquid Glass.

## [1.3.0] - 2026-07-03

- **Shortcuts actions.** Keepresso now shows up in the Shortcuts app (and
  Spotlight/Siri) with Start Keeping Awake (optionally for N minutes), Stop
  Keeping Awake, and Toggle Keep Awake, no URL scheme fiddling required.
  They behave exactly like `keepresso://` commands, pausing triggers first
  so the action sticks.
- **Any duration, or until a time.** The menu's duration control now takes a
  custom duration (hours and minutes) alongside the presets, and "Until a
  Time" starts a session that ends at a wall-clock time, later today or
  tomorrow if it already passed. Scripts get the same power with
  `keepresso://start?until=18:00`.
- **Schedule trigger.** A new condition type: a daily time window on the days
  you choose, like weekdays 9:00-18:00 or an overnight 22:00-6:00 that runs
  past midnight. Add it from the condition menu (Work hours and Overnight
  starting points included) and tune the times and days in place.
- **CPU-load trigger.** Stay awake while the machine is actually working: a
  condition that holds while smoothed overall CPU usage sits above a chosen
  threshold (25/50/75/90%). Long builds, renders, and training runs keep the
  Mac up; a momentary spike doesn't, and usage hovering at the threshold
  doesn't flap the session on and off.
- **Volume trigger.** Stay awake while a chosen external drive, SD card, or
  network share is mounted; the condition menu lists what's mounted right
  now. Pairs naturally with disk keep-alive: one holds the Mac awake while
  the drive is there, the other keeps the drive spinning.
- **Three new built-in presets.** Remote Session (SSH) keeps the Mac awake
  only while someone is actually connected over SSH (not while the idle
  listener runs), Backup Running holds it through an in-flight Time Machine
  backup, and Media Render covers ffmpeg jobs. Existing users get the new
  presets once; deleted presets stay deleted.
- **Coffee redesign.** The app now matches the website's coffee palette: a
  caramel accent (warm amber in dark mode) replaces the old periwinkle across
  the menu, Preferences, Setup, and About, and the app icon is redrawn as the
  brand mark, an espresso cup with a crema stripe and steam, on a crema
  squircle (deep roast in dark mode). The menu header shows the cup with
  gently rising animated steam while brewing, plus a faint warm glow behind
  the glass; the steam holds still with Reduce Motion on. The liquid-glass
  surfaces are unchanged.
- **Closed-display mode works right after launch.** The lid-close display
  sleep used to stay inert until the menu was opened once, because the mode's
  on/off state was only read when UI appeared. It's now read at launch, so a
  Mac that reboots with the mode on sleeps the panel when the lid closes.
- **Turning triggers off now stops the session**, matching Pause Triggers,
  instead of silently converting a trigger-held session into a manual one
  with a leftover duration.
- **`keepresso://` commands now stick when triggers are on.** They pause
  triggers first (the same temporary pause as the menu button); before, the
  trigger engine would override the command within a second, making scripts
  silently do nothing. `keepresso://toggle` also starts with your saved
  default duration now, instead of always indefinite after a relaunch.
- **The panel sleeps when the external display is unplugged with the lid
  closed.** Closed-display mode only reacted to the lid closing; unplugging
  the monitor from a closed clamshell left the internal panel lit inside the
  lid. Both edges now put the display to sleep.
- **Smarter first-launch install.** Launching from a DMG now replaces an
  older installed copy instead of silently launching it (so you actually get
  the version you downloaded), and if the installed copy is already running
  it's brought forward instead of starting a duplicate second instance.
- **Editing one trigger no longer resets the others.** Rebuilding the trigger
  engine used to discard every condition's state, so editing an unrelated
  rule (or pausing and resuming) cut short an app rule's in-flight grace
  period, dropping the session instantly. Unchanged rules now keep their
  live state across edits.
- The Headless Setup tip now points at MyAgens.

## [1.2.0] - 2026-07-01

- **Pause Triggers.** A one-click "Pause Triggers" / "Resume Triggers" button
  in the menu bar, for when you want to stop brewing without going into
  Preferences and turning the whole trigger system off. Pausing stops the
  session immediately and hands control to the manual toggle; resuming hands
  it back to your conditions. It's a temporary, in-memory switch: quitting and
  relaunching Keepresso always comes back active, unpaused.
- **The screen actually turns off with the lid closed.** Closed-display mode
  used to keep the Mac running with the lid shut, but the internal panel
  stayed lit inside the closed lid. Keepresso now detects the lid closing and
  puts the display itself to sleep (unless an external display is attached),
  so it's not wasting battery or trapping heat against a closed screen. The
  display wakes normally the instant you open the lid.
- **Cleaner menu bar.** Reworked button styling so the one action that matters
  (Pause/Resume Triggers) stands out, and navigation items (Preferences,
  Headless Setup, About, Check for Updates, Quit) read as quiet menu rows
  instead of competing boxed buttons. Minor copy fixes to some captions.

## [1.1.1] - 2026-07-01

- Fixed a crash in the headless-readiness Setup screen.
- Corrected stale distribution docs.

## [1.1.0] - 2026-07-01

- **Battery-aware auto-pause.** Let the Mac sleep once charge drops below a
  threshold you choose, even mid-session, so it never runs the battery flat.
- **Menu-bar countdown.** An optional live countdown next to the cup icon for
  timed sessions.
- **URL scheme.** Drive a session from Shortcuts, Raycast, Alfred, or a shell
  script with `keepresso://start?duration=60`, `stop`, or `toggle`.
- **Presets.** Apply a named trigger bundle in one click, built-in (AI Agent,
  On AC Power, External Display Connected) or your own saved rule sets.

## [1.0.0] - 2026-07-01

Initial public release.

- Keep system sleep and/or display sleep at bay, indefinitely or for a timed
  session, with an "allow the screen saver after N minutes idle" yield.
- Trigger engine: stay awake only while charging or on battery, an external
  display is connected, you're on a chosen Wi-Fi network, or a specific app is
  running (any/all combine logic).
- Auto app detection with a grace period, reminders for a forgotten session,
  disk keep-alive, closed-display mode (keep running with the lid shut, no
  external display), and a headless Setup checklist.
- Signed, notarized, self-updating via Sparkle; distributed as a DMG on
  GitHub Releases and via Homebrew Cask.
