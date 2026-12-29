# OpenJKDF2 for iOS: notes for Claude Code sessions

An unofficial iPhone/iPad build of OpenJKDF2 (Jedi Knight: Dark Forces II), with
touch controls. The owner plays it on an iPhone, isn't a programmer, and reads
everything on a phone.

- **Build branch:** `claude/openjkdf2-ios-build-2gcr9s` (the default branch); its
  pushes are the test builds. Compile checks go to `exp/*` branches (CI run by hand,
  nothing published). Links to files in the repo use `HEAD`, not a branch name, so
  they keep working.
- **iOS code:** `src/Platform/iOS/` (`iosTouch.m` overlay, `iosSafeArea.c` HUD
  margins). The enhanced gameplay shared by every platform (`JK_ENHANCED`:
  sabers, stances, photo modes, `iosGame.c` engine helpers) is in `src/Enhanced/`.
  Cheats are in `src/Main/jkDev.c`.
- **Docs:** `docs/ios/README.md` (setup guide), `docs/ios/RELEASE_NOTES.md` (the
  release text). **CI:** `.github/workflows/ios.yml`.
- **This port's own controls** (not part of the shared touch standard below):
  - FORCE WHEEL is a small button beside FORCE, labelled POWERS, 16 pt from it
    where that fits comfortably, else 10 (a touch between them is FORCE's; on
    the smallest screens, where FORCE lies under the open wheel, it goes under
    MENU instead).
  - LAST WPN sits right of NEXT WPN: tap = the weapon held before; again = back;
    dimmed, a tap doing nothing, with none to go back to, or if it's gone or
    empty. A slide or hold opens NEXT WPN's weapon wheel, dimmed or not.
  - LIGHT and IR, as pictures, replace the game's own top-right item tiles
    (`jkHudInv` leaves those two out: `iosItemIcons_SetHudStandIn`): lit
    wherever the game would show one; with the touch controls hidden (a
    controller, keyboard and mouse) or in AUTOPLAY with HUD ON, the lit picture
    alone, display only. The text-button fallback keeps the game's tiles.
    BACTA's count is on its glass, from 1 up, in the HUD's own health digits
    (`ui\sft\HelthNum16.sft`, read like the icons; lilac, a soft dark edge;
    else a lilac rounded number); a tap on BACTA uses a tank (one a
    tap, the liquid flashing; slid off, none), no hold.
  - Uniform top row (the owner's ask): every top-row button is the same
    round (22 pt, times its MOVE & SIZE size; the same touch area), and the
    pictures standing alone on theirs (LIGHT, IR, BACTA, CHEAT's emblem) all
    fill it alike: the longest side `IOSTOUCH_PIC_SHARE` (1.64) of the
    radius, up to the inside of the hold's ring (`iosTouch_ItemPt`, from the
    items' longest sides measured on the game's own pictures, 21.25 / 21 /
    20.5 grid units; the emblem's corners at 0.82 r). CAMERA and SABER keep
    their round and edge, like the text buttons. MOVE & SIZE's dashed and
    gold rings are on every button's own edge (r - 1.75), the same circle
    for all. The places and spacing are unchanged.
  - QUICK SAVE / QUICK LOAD are labelled SAVE / LOAD, and a tap opens the game's
    own Save or Load screen (iOS; Android's overlay is still hold only).
  - CHEAT (sithewok): the Sith emblem alone, no round or edge (the touch area
    the round's), white 0.85 with a soft dark shadow off, red with a soft red
    glow on (`refreshButtonLooks`); the hold's ring and the editor's pick ring
    still show. Held 0.5 s = sithewok on/off (as ever); a tap = the
    **cheat menu** (the Half-Life port's design, its
    `Documentation/ios-cheat-menu.md`): a dark rounded panel under CHEAT (above
    it without room), a row per switch of the games' own cheats: Fly
    (eriamjh/freebird: PF_FLY, JUMP rises, DUCK sinks), Noclip (noclip), Slow
    motion (slowmo/gospeedgo), Freeze enemies (whiteflag/statuesque: AI
    events off), Full map (5858lvr/cartograph); name, a line, ON/OFF (gold).
    A row tap switches it, the menu stays; a touch elsewhere closes it and
    does nothing more; the game held still (`IOSGAME_HOLD_CHEATMENU`); single
    player. Independent of sithewok; all off at a new level or loaded save
    (`jkDev_Custom_SithEwokRestored`) and when cheat mode is left; only what a
    switch turned on is turned off (`jkDev_Custom_SetSwitch` and friends in
    `jkDev.c`, `iosGame_*CheatSwitch*`). No invincibility row: sithewok's.
    JUMP, ACT and DUCK are plain (the old JUMP/ACT fly and noclip holds and
    the red labels are gone on iOS; Android's touchUi.c keeps its holds).
  - MOVE BUTTONS (MOVE & SIZE in the tray's HUD panel: one editor for the
    buttons and the HUD's pieces together): the DOOM 3 port's, the shared
    standard and C core in jk-files `docs/move-buttons/`
    (`src/Platform/iOS/IOSTouchLayout.c/.h`, with two fixes made here in
    Dec 2026 for the shared core too: a kept move up to 4096 pt, not the
    drop search's 480, and a kept button off the screen brought to its
    edge first; test
    `src/Platform/iOS/tests/IOSTouchLayoutTest.c` with JK's names). The game
    held (`IOSGAME_HOLD_MOVE`); every button in play (FIRE..VIEW, the items,
    SABER and POWERS too; CAMERA, CHEAT and VIEW if switched on) dragged on its
    own; tap = picked (gold ring), SIZE then sizes it alone; empty screen or
    ALL = every button (only the buttons, never the HUD's pieces: each of
    those sized on its own, the owner's call); 70-150%, 5% steps; double tap = that one back; RESET
    held 0.5 s = all back; DONE. MENU moves too (its tray opens from its
    normal place). Kept per screen size (`iosTouchButtonOffsets_<w>x<h>`); the
    buttons round FIRE kept unswapped (CONTROLS SWAPPED mirrors them). Sizes:
    the view scaled, drawn at its normal radius inside, `.radius` the drawn
    size (touches, clearances); words whole on a line (`fitLabel:`, not the
    pictures). `applyMoves` runs after the layout, before the FPS label, the
    top text and the stand-in places. The HUD's two corner gauges are in it
    too (outlines HEALTH, AMMO): only up and down, each against its own
    screen edge (the art's straps end in a straight cut), never lower than
    normal (the home bar), top on screen; SIZE 70-150% (picked; ALL leaves
    them), double tap, RESET. Kept beside the buttons (`iosTouchGaugeOffsets_<w>x<h>`,
    "LGAUGE:0,dy,size"). Plain C `src/Platform/iOS/iosHudGauges.c` (test
    `tests/IOSHudGaugesTest.c`) holds the moves, sizes and the HUD strength
    and places them (`iosHudGauge_Place`) for both the editor and `jkHud.c`
    (`jkHud_IosPlaceGauges`: the HUD scale times the size while a gauge's
    parts are drawn, `jkHud_IosUseGauge`; the getters keep the normal place,
    so FIRE is laid out by it). AUTOPLAY and pad play draw them moved too.
    The HUD's pills (below) are its pieces in SPLIT and STRIP (outlines
    HEALTH, AMMO; STRIP's HUD): up and down only, the left and right against
    their sides, STRIP's centred, never lower than normal; 70-150% (picked;
    ALL leaves them), double tap, RESET; kept with the gauges
    ("LPILL", "RPILL", "CPILL"); FIRE's cluster laid out again when one is
    let go or sized.
  - HUD (tray, after LOOK; label the look, "HUD\nCLASSIC"; lit while its
    panel is out): tap = a panel under the tray (the other ports' HUD panel:
    dark, rounded, 1.5 pt white border at 40%, 40 pt rows, the row's name
    78 pt at the left, chips radius 15, the chosen gold): LOOK SPLIT /
    STRIP / CLASSIC / NONE (default CLASSIC, `iosTouchHud` 0-3); FONT
    DIGITAL / MODERN (SPLIT and STRIP only, `iosTouchHudFont` 0/1); HUD,
    the HUD's opacity slider (`iosTouchHudOpacity`; not for NONE); then the
    touch buttons' rows (the tray's BUTTONS merged in, the owner's call:
    one panel for the HUD and the buttons): BUTTONS, the buttons' opacity
    slider (`iosTouchOpacity`, below); MOVE & SIZE (closes the panel and the
    tray, opens MOVE BUTTONS' editor); ICON (below). Hidden rows close up;
    the panel's rows are in a scroll view (`IOSTouchPanelScroll`: a slider's
    drag is never taken over by the scroll), and where the panel, 6 rows at
    most (248 pt), would pass the safe bottom it stops there and scrolls
    (an iPhone SE with a two-row tray). A chip applies at once (a light
    haptic); a row's name = its default (LOOK, FONT, HUD, BUTTONS; ICON's =
    the first icon; MOVE & SIZE has no name: the editor's RESET); HUD held
    0.45 s (ring) = everything back (classic, digital, both opacities 100%,
    every button and HUD piece in its normal place and size for this screen
    size; the icon left alone), a toast, a success haptic, the panel
    closed. CLASSIC is the game's dials.
    SPLIT: two pills bottom left and right (the approved mockups, "5"),
    40 pt high on a 393 pt screen (0.8-1.25x with the height), 16.3 pt over
    the bottom (8 with no home indicator), 2.4 pt inside the HUD frame the
    other ports use: left a red cross + health | a green shield + shields;
    right the ammo (red, "---" with none) | a battery glyph with 6 green marks
    (battery / 200) over the Force badge (the game's `stfrc16.bm`, fullest
    frame, in a dark disc; else a drawn flame) and an orange-gold Force bar
    (pale gold while surging; rank x 50, as FORCE's ring): battery on top,
    Force below, the original dial's order (the owner's call). STRIP:
    all of it in one pill in the middle. DIGITAL is upright seven-segment
    digits with the unlit segments very faint (11/255, a third of the
    mockup's); MODERN the system's bold figures (SF, monospaced digits). No
    glow anywhere (the owner's call: cleaner). Health under 25 pulses, number
    and cross, between its red and a light red (255,170,150) twice a second;
    ammo under 25% of its maximum (or 0) turns a light red (255,140,120).
    In SPLIT, STRIP and NONE `jkHud_DrawGPU` leaves out the dials only
    (`iosHudGauge_Shows`); the rest of the HUD stays. The pills are UIKit
    views of the overlay (`src/Platform/iOS/iosHudPills.m`, Core Graphics,
    ARC), fed each frame from `iosGame_GetHud` and shown only while the game
    draws its HUD (`jkHud_IosDialFrames`, so not in menus, CAMERA's photo
    views or AUTOPLAY with HUD OFF; pad play keeps them through its mask).
    CAMERA's HUD photos get them drawn into the frame
    (`iosCapture_pfnDrawOverHud`). FIRE and its arc sit 14 pt above the
    right pill in SPLIT (the left one mirrored when swapped); in STRIP only
    if they would come over it (`iosTouch_PillLift`). Places and sizes:
    `iosHudPill_Homes` / `iosHudPill_Layout` in `iosHudGauges.c` (tested).
  - The weapon wheel (NEXT WPN, LAST WPN) shows pictures of the weapons, drawn
    at run time from the player's own 3D pickup models (the owner's approved
    previews' recipe: `src/Enhanced/iosWeaponPics.c`, plain C: a .3do/.mat
    parser, a flat-shaded software renderer with the palette, colours lifted,
    a light rim and soft shadow, the saber's hilt upright with a green or
    purple blade; where each fits in its slice, `iosWeaponPics_Fit`; test
    `src/Platform/iOS/tests/IOSWeaponPicsTest.c`, its PNGs never in the repo).
    Read through the game's files at the first frame of play, drawn and
    fitted off the main thread (`prepareWeaponPics` in `iosTouch.m`), then
    the wheel's glass look (`layoutWheelPictures`, `layoutWheelCentre`):
    frosted dark disc, slices edged in their group colour, the one pointed at
    (else in hand) filled, ammo in HUD green, the middle the weapon big with
    its name and ammo. A weapon with no picture keeps its name; the Force and
    saber wheels are unchanged.
- **Mysteries of the Sith** is a separate app, **OpenMoTS**
  (`packaging/ios/make_mots_app.sh`), with its own bundle id and Files folder.
- **AUTOPLAY** (both apps), a self-playing show for screen recordings: MENU's
  tray's AUTOPLAY (single player) opens a panel (`iosAutoplayPanel.m`; seven
  remembered rows: LEVELS SHUFFLE ALL / PICK ONE from the cheat's level list,
  DIFFICULTY, CROWD, ALARM, WEAPONS with a picker of the weapon wheel's names and
  colours (default LIGHTSABER only; LIGHTSABER held 0.5 s opens the saber wheel,
  and that look is kept, "YOUR LOOK", until a tap on LIGHTSABER), HUD, CONTROLS;
  START, an X, "Double tap: new fight · Hold: exit").
  The show is `src/Enhanced/iosAutoplay.c`: START saves ("Before AUTOPLAY",
  `autoplay.jks`), turns sithewok on silently (god mode, everything, ammo and
  Force full, falls caught), sets the difficulty and loads a level row straight
  in (no mission-text wait; a level finished goes to the show's next one, never a
  cutscene: `jkMain_EndLevel`). One of the level's top groups is picked, Kyle or
  Mara placed safe near it with a clear view, copies of its kinds added (CROWD;
  only kinds the level has twice; capped), everyone near woken (ALARM), waves
  from out of sight once it's down; a boss duel's waiting boss is woken. The
  autopilot plays through the game's own input (keys in `stdControl.c`, mouse
  counts, `iosGame_SelectWeapon`, `iosGame_SelectPower` + the use-force key):
  spring turning with a reaction delay, settling aim, eased footwork, bursts,
  glances away from walls, weapon changes in lulls, detonators at bunches, saber
  melee and Saber Throw, Force powers now and then. Each fight a new saber look
  (one or two, random hilts, the wheel's RANDOM colours), unless the look is kept
  (`bKeepLook`). A duel (every foe a boss) with no safe spot is fought where the
  scene leaves Kyle; it is never left while a dark Jedi lives, Kyle is placed
  near the bosses (one is called to him only when still, his script's move done,
  and not invulnerable), it lasts at most 4 min of game time, and the saber is
  used most of the time (a pulled saber is given back); after a fall Kyle is put
  back where the duel last had him. In every level the autopilot checks the floor
  as far ahead as it is moving (stick, motion, jumps, Force jump and speed) and
  goes along an edge or stops rather than step off a drop. A weapon pulled away is swapped for another
  allowed one (re-armed at most 3 times a fight). A level with no one left goes
  to the next (PICK ONE reloads its row); MotS's opening movies are skipped.
  Double tap
  (`iosAutoplay_Next`) = new fight; a 0.5 s hold still (not at an edge) = exit:
  the cheat, difficulty and saber look put back and the save loaded. The overlay
  shows nothing, or with CONTROLS ON the stick and lit buttons (display only).
  Linux rig: build with `-DIOSAUTOPLAY_RIG` and drive it with `APTEST_*`.

**First, read the house style guide** in the owner's private files repo
(`docs/HOUSE_STYLE.md`), if you have access. The rules below apply even without it.

## Rules

- **Pushing publishes.** A push to the build branch (except docs-only changes)
  updates the public `ios-latest` release (its tag moved to the built commit),
  which is the repository's Latest release and the top entry of the
  SideStore/AltStore source: every build goes to everyone (the owner's call, Dec
  2026). Those runs take turns and are never cancelled, so the source's checksums
  match the files. Other branches publish nothing (run artifacts only). Push only reviewed work, when the owner wants a
  build. Back up unreviewed work as a patch in the owner's private files repo
  (that also answers the uncommitted-changes stop hook).
- **Releases:**
  - Numbered releases are optional. A release is Latest until the next build-branch
    build, whose `ios-latest` takes Latest back.
  - `vX.Y` tags, made by a manual run of `ios.yml` on the build branch with input
    `release=<tag>` (`gh workflow run ios.yml --ref <build branch> -f release=<tag>`).
    A pushed `v*` tag also makes a release, so never push tags by hand. The notes
    need the exact line `### What's in <tag>`, one line per paragraph or list item,
    and absolute links. Commit and push them only after the owner's go.
  - **Before a numbered release or other public text** (README, website wording,
    release notes), build a preview (phone and desktop widths) and wait for the
    owner's explicit go, such as "Publish v0.4". Ordinary builds need no preview.
  - Every build and release run commits the updated SideStore/AltStore source
    (`packaging/ios/altstore-source.json`) to the build branch: pull before
    pushing again, and never force-push it.
  - After publishing, download the IPA and verify: bundle id, no game data, the new
    code present, Latest marked, the tag on the built commit.
- **Game data:** never commit, upload, bundle or publish game files (installers,
  `.goo`/`.gob` files, extracted folders, zips), here or anywhere public. Work on
  local copies only.
- **Commits:**
  - Identity `Claude <noreply@anthropic.com>` (already configured); never the
    owner's email or name. Subject `iOS: ...`, then a plain wrapped body.
  - End with the attribution trailer lines your session provides. Apart from those,
    no AI model names in commits, code or docs.
  - No PRs unless asked. Never stash, reset or check out over a working tree that
    another job may be editing.
- **Touch controls standard** (shared with the owner's other ports; keep it the same):
  - Move stick where the left thumb lands; drag elsewhere to look.
  - QUICK SAVE / QUICK LOAD: a 0.3 s hold with a ring. Sliding off cancels; QUICK
    SAVE wins a tie.
  - MENU: tap = game menu; hold 0.45 s = tray with SENS, GYRO, HUD (its
    panel has the buttons' opacity, MOVE & SIZE and ICON too), FPS,
    AUTOPLAY, keyboard.
  - BUTTONS (a row of the tray's HUD panel; the BUTTONS tray button, which
    replaced OPACITY and MOVE BUTTONS, is gone, merged into HUD's panel):
    the buttons' opacity, a slider 20% to 100% in 5% steps, live, saved on
    lift (`iosTouchOpacity`, default 100%), its value at the right (Jedi
    Knight: the HUD's opacity is the panel's HUD row, drawn by the game at
    that strength: `std3D_IosSetUIAlpha`, the UI's vertex colour
    premultiplied, and the pills likewise). Every control in play follows
    it; the tray, its rows and the wheels stay at full. HUD held puts it
    back with everything else.
  - ICON (the HUD panel's last row, only when the app has two or more
    icons; the owner's standard for every port): the app's icons as small
    pictures, the one in use ringed gold; a tap = that icon on the home screen
    (`setAlternateIconName`, iOS's own notice); ICON's name = the first (the
    default); HUD held leaves the icon alone. The icons are PNGs in
    `packaging/ios/icons/jk/` and `.../mots/`, named in the row's order
    (`1-red.png`...; the first is the app's icon); `packaging/ios/icon_choices.sh`
    makes the asset catalog (actool), the icon keys, `SWIconChoices` and
    `IconChoice-<name>.png` thumbnails. Jedi Knight: red, blue, green, purple,
    yellow (the owner's). MotS: one (Mara Jade with her violet saber, the owner's; the stained glass one before) until the owner adds more
    icons: drop the PNGs in and the row appears.
  - FPS (tray): tap = show/hide the FPS readout; hold 0.45 s (ring) = 60 <-> 120
    ("FPS 60", default 60) with a toast and a haptic. Remembered
    (`iosTouchMaxFps`). A display link asks the screen for it; `iosAngle_FrameCap`
    keeps frames 1/60 s apart at 60, and the saved r_fpslimit/vsync are ignored.
    The game's physics, AI and scripts step at a fixed 150 Hz, so 120 doesn't
    change game speed. A log line every 5 s of play gives fps and ms per frame.
  - GYRO: OFF (default) / TOUCH (aims while either thumb is down; lifting both
    freezes the view) / ALWAYS. SENS 1.0/1.5/2.0/3.0, default 1.5. Remembered.
  - FORCE WHEEL and NEXT WPN: tap = next; a 10 pt slide opens the wheel at once; a
    0.3 s hold opens it to tap. The gap at the bottom cancels. The game holds still
    while a wheel is open. A haptic tick per slice. 4 gold stars per power level.
  - HUD and buttons stay clear of the corners, the notch or Dynamic Island, and the
    home bar.
- **Testing:** a real-engine Linux rig with the real data (local only) and the real
  overlay (scripted touches, mock UIKit), plus compile checks. Then independent
  reviews and a fix pass. The owner tests on the device. Say plainly what was and
  wasn't tested.
- **Lean mode:** small contexts, no full log or file dumps (use grep/sed/head/tail),
  reuse builds, one full final run.
- **Talking to the owner:** plain words, short messages, direct links, and honesty
  about mistakes and untested things. If they skip a question, choose a sensible
  default and say what you chose.
