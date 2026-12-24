# OpenJKDF2 for iOS: setup guide

Play **Star Wars Jedi Knight: Dark Forces II** (1997) on an iPhone or iPad,
with on-screen touch controls, using your own copy of the game. Its expansion,
**Mysteries of the Sith**, has an app of its own.

- **Download:** `OpenJKDF2-iOS-unsigned.ipa` from the
  [latest release](https://github.com/sithewok13-dev/OpenJKDF2-iOS/releases/latest),
  or, easiest, add the source in SideStore or AltStore (see
  [2. Install the app](#2-install-the-app))
- **Mysteries of the Sith:** a separate app, OpenMoTS
  (`OpenJKDF2-MotS-iOS-unsigned.ipa`, new in v0.4). See
  [Mysteries of the Sith](#mysteries-of-the-sith).
- **New in v0.9-beta4: a new HUD, buttons where you want them, and
  pictures of the weapons.** Pick a HUD of dark rounded pills or keep the
  game's own dials, move and size every button (see
  [MENU's tray](#menus-tray-tilt-aiming-running-look-speed-the-hud-and-buttons-fps-camera-cheat-mode-view-and-keyboard)),
  see each weapon on the weapon wheel (see
  [The weapon wheel](#the-weapon-wheel)), tap CHEAT for a cheat menu (see
  [Cheats](#cheats)), and pick one of five icons for the app.
- **Problems?** [Open an issue](https://github.com/sithewok13-dev/OpenJKDF2-iOS/issues)
  (see [Reporting bugs](#reporting-bugs))

Contents: [What this is](#what-this-is) ·
[What you need](#what-you-need) ·
[1. Get your game files ready](#1-get-your-game-files-ready) ·
[2. Install the app](#2-install-the-app) ·
[3. Copy the game files to your iPhone](#3-copy-the-game-files-to-your-iphone) ·
[4. Play](#4-play) ·
[Touch controls](#touch-controls) ·
[Game controllers](#game-controllers) ·
[Keyboard and mouse](#keyboard-and-mouse) ·
[The camera](#the-camera) ·
[Tilt aiming](#tilt-aiming) ·
[The Force wheel](#the-force-wheel) ·
[Force Jump](#force-jump) ·
[The weapon wheel](#the-weapon-wheel) ·
[The lightsaber: SABER](#the-lightsaber-saber) ·
[Saving and loading](#saving-and-loading) ·
[Cheats](#cheats) ·
[Settings worth knowing](#settings-worth-knowing) ·
[Troubleshooting](#troubleshooting) ·
[Mysteries of the Sith](#mysteries-of-the-sith) ·
[Known issues and limitations](#known-issues-and-limitations) ·
[Reporting bugs](#reporting-bugs) ·
[Credits and legal](#credits-and-legal)

---

## What this is

This is an **unofficial iOS build of [OpenJKDF2](https://github.com/shinyquagsire23/OpenJKDF2)**,
the open-source re-implementation of the Jedi Knight: Dark Forces II engine by
shinyquagsire23 (Max Thomas) and the OpenJKDF2 contributors. Upstream OpenJKDF2
can already be built for iOS. This build adds the parts you need to actually
play it on a phone:

- on-screen touch controls (move stick, look, buttons, a Force power wheel,
  save and load, with quick save and quick load), and optional tilt aiming
- a camera for photos and selfies, lightsaber colours and two sabers, and a
  cheat mode
- a HUD that stays clear of rounded screen corners and the home bar
- sound fixes
- a ready-made (unsigned) `.ipa` that GitHub builds automatically
- a second app, OpenMoTS, for the expansion, Mysteries of the Sith

Please keep in mind:

- **It's experimental.** Expect bugs, and keep backups of your saves.
- **No game files are included.** You need your own copy of Jedi Knight from
  GOG or Steam (and of Mysteries of the Sith, for OpenMoTS). Nobody here can
  give you the game files, so please don't ask.
- **It is not affiliated with or endorsed by Lucasfilm, Disney or LucasArts.**
  It's also not an official OpenJKDF2 release. Please report problems with
  this build here, not to the OpenJKDF2 developers (see
  [Reporting bugs](#reporting-bugs)).

## What you need

- **An iPhone or iPad running iOS / iPadOS 18 or newer.** On iPhone that means an
  iPhone XS / XR or newer, including the iPhone SE (2nd generation) and later.
- **Your own copy of Star Wars Jedi Knight: Dark Forces II**, installed on a
  computer, from
  [GOG](https://www.gog.com/game/star_wars_jedi_knight_dark_forces_ii) or
  [Steam](https://store.steampowered.com/app/32380/STAR_WARS_Jedi_Knight_Dark_Forces_II/).
  The GOG version is a good choice: it's DRM-free and comes with the
  soundtrack as music files.
  **No Windows PC?** Both stores sell the game for Windows. On a Mac, GOG's
  offline installer (the `.exe` from your GOG library) can usually be unpacked
  with the free tool *innoextract*, but that hasn't been tested with this game.
- **A way to sideload an app** (install an app that isn't from the App Store).
  The free options need an Apple ID and, at least for setup, a Mac or Windows
  PC. See [2. Install the app](#2-install-the-app).
- **Free space on your phone** for the game files: about as much as the
  `Episode`, `Resource` and `MUSIC` folders take on your computer (check their
  size there).

**Mysteries of the Sith** (the expansion) has an app of its own, OpenMoTS, new
in v0.4: see [Mysteries of the Sith](#mysteries-of-the-sith). In this app
(OpenJKDF2), please ignore *Install Mysteries of the Sith* on the main menu's
*Expansions & Mods* screen, and never copy expansion files into OpenJKDF2.

## 1. Get your game files ready

Find the folder Jedi Knight is installed in on your computer:

- **GOG:** the folder you installed the game to. In GOG Galaxy: select the
  game, open the settings menu next to Play, then *Manage installation* > *Show folder*.
- **Steam:** right-click the game in your Library, then *Manage* > *Browse local files*.

Inside it you need these folders and files. Capital letters don't matter
(`Episode` and `episode` both work), but the folder structure does:

| Folder | What's in it | Needed? |
| --- | --- | --- |
| `episode` | `JK1.gob`, `JK1CTF.gob`, `JK1MP.gob` | **Required** |
| `resource` | `Res1hi.gob`, `Res2.gob`, `jk_.cd` | **Required** |
| `resource/video` | the cutscenes (`.SMK` files) | Recommended: without it you get no cutscenes |
| `MUSIC` | the soundtrack (`Track12.ogg` ... `Track32.ogg` in the GOG version) | Recommended: without it there's no music. Copy it if your copy has it. |

The easiest thing is to copy the whole `Episode`, `Resource` and `MUSIC`
folders. You don't need `JK.EXE` or anything else from the game folder.

## 2. Install the app

### Easiest: add the source in SideStore or AltStore

If you use **SideStore** or **AltStore** (AltStore Classic), you don't have to
download anything by hand. Add this project's *source* once, and you can
install both apps from it, and later update them, inside SideStore or
AltStore:

1. Set up SideStore or AltStore first, with its own instructions (see
   [Sign and install it](#sign-and-install-it) below).
2. On your iPhone, tap **[Add to SideStore](https://sithewok13-dev.github.io/OpenJKDF2-iOS/#add-sidestore)** or
   **[Add to AltStore](https://sithewok13-dev.github.io/OpenJKDF2-iOS/#add-altstore)**, and confirm. If that doesn't
   open the app, open it yourself, go to *Sources*, tap **+**, and paste
   this address:
   `https://raw.githubusercontent.com/sithewok13-dev/OpenJKDF2-iOS/HEAD/packaging/ios/altstore-source.json`
3. Open the new source, *OpenJKDF2 for iOS (unofficial)*. It lists
   **OpenJKDF2** (Jedi Knight) and **OpenMoTS** (Mysteries of the Sith).
   Install the one for the game you have, or both.
4. Then copy your game files: [3. Copy the game files to your iPhone](#3-copy-the-game-files-to-your-iphone).

The source always has the newest numbered release, betas included (not the
"iOS latest build" below). The rest of this section is for installing the
`.ipa` file yourself, with any tool.

### Download the .ipa

Go to the [latest release](https://github.com/sithewok13-dev/OpenJKDF2-iOS/releases/latest)
and download `OpenJKDF2-iOS-unsigned.ipa` from its *Assets*. You can download it
on the phone in Safari (it goes to Files > Downloads) or on your computer,
depending on the tool you use below. (The other file there,
`OpenJKDF2-MotS-iOS-unsigned.ipa`, is the Mysteries of the Sith app: see
[Mysteries of the Sith](#mysteries-of-the-sith).)

There is also an
["iOS latest build"](https://github.com/sithewok13-dev/OpenJKDF2-iOS/releases/tag/ios-latest)
pre-release. It's rebuilt automatically every time the code changes, so it
has the newest fixes, but it may also be broken. Use the latest release unless
you're testing a fix.

### Sign and install it

The `.ipa` is **unsigned**, and an iPhone only runs apps signed with an Apple
certificate, so you sign it yourself with a sideloading tool. Any tool that can
install your own `.ipa` file works. Some common free ones:

- **[AltStore](https://altstore.io)** (AltStore Classic). You install AltServer
  on a Mac or Windows PC and use it to put AltStore on your phone. Then in
  AltStore, go to *My Apps*, tap **+** and pick the `.ipa`. AltStore refreshes
  your apps over Wi-Fi when AltServer is running on your computer.
  (*AltStore PAL*, the EU app marketplace, is a different thing and can't
  install this file.)
- **[SideStore](https://sidestore.io)**. A version of AltStore that, after a
  one-time setup with a computer, signs and refreshes apps on the phone itself.
- **[Sideloadly](https://sideloadly.io)**. A Mac or Windows program: connect
  your phone, drop the `.ipa` in, sign in with your Apple ID, and it installs
  the app.

These tools ask for your **Apple ID and password**, because they sign the app
with it. They're widely used, but they're made by third parties, not Apple;
some people use a separate Apple ID just for sideloading. On Windows, AltServer
and Sideloadly also need Apple's iTunes and iCloud for Windows installed:
follow each tool's own setup instructions.

Other ways: an Apple Developer Program membership (Apple's paid account) lets you sign
apps for a year at a time, and there are third-party signing services. This
guide doesn't recommend any paid service. If you use one, it's your call
whether you trust it.

**With a free Apple ID, apps only stay signed for 7 days.** After that the app
won't open until you refresh it (AltStore and SideStore can do this for you)
or install it again with the same tool. Your game files and saves are kept
when you refresh. A free Apple ID can also only have 3 sideloaded apps
at a time (AltStore or SideStore itself counts as one, and OpenJKDF2 and
OpenMoTS count as one each).

The first time, iOS may ask for two more things:

- **Developer Mode:** go to *Settings > Privacy & Security > Developer Mode*,
  turn it on, restart the phone, and confirm.
- **"Untrusted Developer":** go to *Settings > General > VPN & Device Management*,
  tap your Apple ID under *Developer App*, and tap *Trust*.

**Updating:** if you installed from the source, update the app in SideStore or
AltStore. Otherwise, sideload the new `.ipa` with the same tool and
Apple ID. It replaces the app and keeps your game files and saves. If you
switch to a different tool or Apple ID, iOS may install it as a separate
app with an empty folder. If that happens, open the new app once, copy
everything from the old app's `jk1` folder into the new app's `jk1` folder
in the Files app (see below), and only then delete the old app. (If your game
files are somewhere else in the old app's folder, copy them and the `player`
folder next to them instead.)

## 3. Copy the game files to your iPhone

1. **Open OpenJKDF2 once.** It will tell you the game files are missing and
   ask you to copy your installation into the app's "Documents folder", with a
   long path that ends in `Documents/jk1`. That's normal: it has just created
   its folder. In the Files app, the app's Documents folder is
   *On My iPhone > OpenJKDF2*, and your files go **one level deeper, inside
   `jk1`** (step 4). The app can't go any further without the files, so close
   it (swipe up from the bottom of the screen and swipe OpenJKDF2 away).
2. **Get the folders from step 1 onto your phone**, any way you like:
   iCloud Drive (or another cloud drive that shows up in the Files app), a USB
   stick, or a `.zip` file (for example, zip the folders on a Mac and AirDrop
   the `.zip` to your phone).
3. **Open the Files app** and go to *Browse > On My iPhone* (*On My iPad*)
   *> OpenJKDF2 > jk1*.
4. **Copy (or move) `Episode`, `Resource` and `MUSIC` into `jk1`.** For example,
   long-press a folder > *Copy*, then long-press an empty spot in `jk1` > *Paste*.
5. **Check that it looks like this**, with `episode` and `resource` directly
   inside `jk1` and not in another folder:

   ```
   On My iPhone
   └── OpenJKDF2
       └── jk1
           ├── episode
           │   ├── JK1.gob
           │   ├── JK1CTF.gob
           │   └── JK1MP.gob
           ├── resource
           │   ├── Res1hi.gob
           │   ├── Res2.gob
           │   ├── jk_.cd
           │   └── video        (cutscenes)
           └── MUSIC            (soundtrack)
   ```

   The game adds its own `player` folder (your player profile and saves),
   plus empty `mods` and `expansions` folders. Leave those alone.
6. **Open OpenJKDF2 again.**

Things to know:

- **Capital letters don't matter** for anything inside `jk1`. The game finds
  `Episode` or `episode`, and `RES2.GOB` or `Res2.gob`. But use the `jk1` folder
  the app made (all lower case). Don't make your own.
- **Not in `jk1`?** Since v0.4 the app also finds the files when `Episode` and
  `Resource` are straight in the *OpenJKDF2* folder itself, or in a folder of
  their own inside it (for example one made by unpacking a `.zip`). `jk1` is
  still the best place, and the app looks there first. Wherever the files
  are, the game keeps your saves (the `player` folder) and its settings next
  to them, so keep just one copy of the game files, and if you move them
  later, move `player` with them. A folder inside `jk1`, or two folders deep,
  is still too deep.
- **Using a .zip:** tapping a `.zip` in the Files app unpacks it. Unpacking can
  create an extra folder around your files. If that happens inside `jk1`, move
  `Episode`, `Resource` and `MUSIC` out of it so they sit directly inside
  `jk1`.
- **With a cable instead:** on a Mac, open Finder, select your iPhone and go to
  the *Files* tab. On Windows, use the Apple Devices app (or iTunes) and its file sharing.
  Drag a folder named `jk1`, containing `episode`, `resource` and `MUSIC`, onto
  OpenJKDF2. If OpenJKDF2 already has a `jk1` folder, it may ask to replace
  it, and replacing it deletes your saves (`jk1/player`). Back those up first.
  If your computer won't copy folders this way, use the Files app steps above
  instead.
- **Deleting the app deletes its folder too**, `jk1` and your saves included.
  Copy `jk1/player` somewhere safe first if you want to keep them.

## 4. Play

When the game files are in place, the game starts like the PC version:
the intro plays, then the main menu.

- **Menus:** tap buttons and lists the way you'd click them with a mouse.
- **Text boxes** (for example your player name): tap the box to bring up the
  keyboard.
- **Cutscenes:** tap the screen to skip.
- **The objectives screen** at the start of a level: tap *Ok*.
- The game runs in **landscape**, either way round.

The touch controls appear once you're actually playing a level, and they hide again in menus
and cutscenes.

### Skipping a level's own scenes

Some levels play a short scene with the game itself before a fight: the camera
flies round a dark Jedi before the duel (Yun, Gorc and Pic, Maw, Sariss, Boc,
Jerec; in Mysteries of the Sith the rancor, Abron, the last level), or shows a
level's end. You can't move during one.

- **Tap anywhere** to skip it. *Tap to skip* shows at the bottom for a few
  seconds as the scene starts.
- The screen goes black with *Skipping…* for a moment, then the fight starts.
- The scene isn't cut short: the game plays the rest of it unseen and very
  fast, with its sounds off (the music goes on). So everything ends up as if
  you had watched it: the dark Jedi wakes, doors and music are where the scene
  leaves them, and the game saves as it normally does after the scene.
- **MENU** and holding **SAVE** or **LOAD** (quick save, quick load) still work
  during a scene; a tap on SAVE or LOAD does nothing then. A tap on any other
  button skips the scene and does nothing else (it doesn't fire).
  A finger still down when the fight starts works straight away (the stick,
  looking).
- With a **game controller**, **A** (Cross on a PlayStation controller) skips
  too, and so does a tap on the screen, while the touch controls stay hidden.
- You can quick save in the middle of a scene; after loading that save the
  scene goes on, and a tap still skips it.
- Not in multiplayer or co-op: there the scenes play as always.
- **AUTO PLAY**'s show skips these scenes by itself, from their first moment,
  and each fight's lightsaber look (or the one you picked: see AUTO PLAY in
  MENU's tray, below) is already in Kyle's (Mara's) hands as the level opens,
  so it doesn't change after a scene.
- In these scenes, Kyle (or Mara) holds your own lightsabers, as in play.

## Touch controls

The layout looks roughly like this. Exact positions shift a little to fit your
screen, the camera cutout and the HUD.

```
 NEXT   LAST    LIGHT  IR  BACTA  CAMERA  SABER  CHEAT  VIEW  (FPS)  SAVE   LOAD   MENU
 WPN    WPN     (the items' own pictures,
                 only items you have)
      [GYRO] [RUN] [LOOK] [HUD] [FPS] [CAMERA] [AUTO PLAY] [CHEAT] ([LEVEL]) [VIEW] [JUMP] [CONTROLS] [keyboard]
                  (MENU's tray, when held; LEVEL only while sithewok is on; in co-op, the host's)
                                build 80 · Nov 9            (which build this is, under the tray)
                             [MODE] [SENS]             (GYRO held in the tray)
                             [PHOTO] [SELFIES] [FREEZE] (CAMERA held in the tray)
                             [LOOK  SPLIT STRIP CLASSIC NONE]  (HUD tapped in the tray)
                             [FONT  DIGITAL MODERN]
                             [HUD     ==o==== 100%]
                             [BUTTONS ==o==== 100%]
                             [   MOVE & SIZE      ]
                             [ICON  (R)(B)(G)(P)(Y)]   (Jedi Knight: its icon)
                                                       POWERS (small)
      (^^)  run marker                              JUMP   FORCE
       |                                     ACT
     ( o )  move stick: appears                            ALT
            under your left thumb         DUCK     FIRE
                                                         [ammo gauge]
```

You can move and size every button yourself, and pick how the HUD looks:
hold MENU, tap **HUD**, then **MOVE & SIZE** or **LOOK** (see
[MENU's tray](#menus-tray-tilt-aiming-running-look-speed-the-hud-and-buttons-fps-camera-cheat-mode-view-and-keyboard)).
Buttons are slightly see-through until you touch them. SABER shows once you
have the lightsaber, and CHEAT only in cheat mode (see [Cheats](#cheats)).
Where the top row gets crowded, the FPS counter moves to the bottom middle of
the screen. The game's messages
and mission text appear just below the top row of buttons, so the buttons
never cover them, and long lines wrap between words.

### Moving and looking

- **Move:** put your left thumb down anywhere on the left side of the screen
  (a bit less than half of it). The stick appears under your thumb. Push it to walk
  forwards, backwards and sideways. It walks at the same speed however far you
  push it, and it disappears when you lift your thumb.
- **Run:** while the game's *Always Run* option is off (the default), a small
  circle with **^^** in it sits above the stick, joined to it by a line. Push
  your thumb up past the stick's ring onto that circle to **run straight
  ahead**. It lights up blue and you feel a light tap. Slide back down to walk
  again. If your thumb lands near the top of the screen, the circle sits closer
  to the stick, and if there's no room at all, there's no circle that time.
  With *Always Run* turned on (*Setup > Controls > Options*), there's no circle
  and you always run, in every direction.
- **Look / aim:** drag anywhere else on the screen, which mostly means the
  right side. Dragging on FIRE, ALT, DUCK, ACT, JUMP or FORCE also turns
  the view, so if your thumb lands on one while you're aiming, keep dragging.
  You can also aim by turning the phone: see [Tilt aiming](#tilt-aiming)
  (it starts switched off).

### Buttons

| Button | Where | What it does |
| --- | --- | --- |
| **FIRE** | bottom right, the big one | Fires your weapon, for as long as you hold it. |
| **DUCK** | left of FIRE | Crouches while held. |
| **ACT** | up and left of FIRE | Activate: doors, switches, elevators, consoles. |
| **JUMP** | above FIRE | Jumps. |
| **ALT** | up and right of FIRE, just above the ammo gauge | Secondary fire (each weapon's second mode). |
| **FORCE** | right of JUMP, or above it (a little to its left) on smaller screens with the camera cutout on the right. With Display Zoom, where there's no room there, it can sit further left, between DUCK and ACT. It always keeps a little space from the top row, so holding it can't set off SAVE or LOAD. | Uses your selected Force power, for as long as you hold it. Tap for a single use, hold for powers that charge up (Force Jump: see [Force Jump](#force-jump)) or keep going (Lightning). The button shows just the power's name, as big as fits (two-word names, such as DEADLY SIGHT, on two lines). Until you have a power it says FORCE, dimmed. The **blue ring** around it is your Force meter: it shrinks as you use the Force, and glows and pulses when the meter is full. |
| **NEXT WPN** | top left | **Tap:** switches to your next weapon. **Slide** or **hold:** opens the weapon wheel to choose one: see [The weapon wheel](#the-weapon-wheel). |
| **LAST WPN** | top left, right of NEXT WPN | **Tap:** back to the weapon you held just before this one. **Tap again** to swap back. It keeps up with every change, however it happened: the weapon wheel, NEXT WPN, a key or a controller, or the game switching by itself (a new weapon picked up, or one out of ammo). A Saber Throw doesn't count (your fists while the saber flies aren't a change), and loading a game or starting a level starts it afresh. Dimmed, and a tap does nothing, until you've changed weapon once, or while the one before is gone or out of ammo. **Slide** or **hold:** opens the weapon wheel, the same one as NEXT WPN, even while LAST WPN is dimmed: see [The weapon wheel](#the-weapon-wheel). |
| **POWERS** (the Force wheel button) | small, beside FORCE (above it or next to it, wherever it fits best), with a 16 pt gap, or 10 pt where there's less room (as on the iPhone 15 and 16). On most iPhones it leaves the game's messages at the top their full width; on the iPhone 12 to 14, the XS, 11 Pro and minis, and the SE it narrows them a little. A touch in that gap, or on the edge of POWERS next to FORCE, counts as FORCE, so a hurried press on FORCE never changes your power. On the smallest iPhones it sits under MENU instead. Where MENU's tray opens over its place, it hides while the tray is open. | **Tap:** selects your next learned Force power (FORCE shows which). **Slide** or **hold:** opens the Force wheel to choose one: see [The Force wheel](#the-force-wheel). |
| **LIGHT**, **IR**, **BACTA** | top left, after LAST WPN | Field light, IR goggles and bacta tank, shown as the game's own pictures of them, made bigger and smoother from your game files (just the item, with a soft dark edge). **Tap** LIGHT or IR to switch it on or off: the lamp lights up with a glow, and the goggles' two eyes light up red. While off they're dimmed. They take the place of the game's own small light and goggles squares at the top right, which no longer show: wherever the game would show one, the lit LIGHT or IR shows instead. With a controller or a keyboard (the touch buttons hidden) a lit LIGHT or IR still shows on its own in its place, just to see (gone when off). In AUTO PLAY's show they show the same way when its HUD row is ON, and not with HUD OFF. **Tap BACTA** to use a bacta tank: the liquid in the tank flashes brighter for a moment. The game only uses a tank when you're hurt; when it does, you feel a light tick and the liquid drops a step. At full health nothing is used. One tank a tap: two quick taps use two (if you're still hurt after the first). A long press is the same as a tap (one tank when you lift), and sliding off before you lift uses none. The liquid shows how many tanks you carry (full with five, a fifth with one), and the number is on the tank itself, from 1 up, in the game's own HUD digits (the font of your health and shield numbers, read from your game files) in the tank's pale lilac with a soft dark edge. A mod's own HUD digits are used too, as long as they still look like digits (ten 5 by 7 figures); if not, or if they can't be read, it's a plain rounded number in the same lilac. When you use your last tank, the empty tank stays a moment, then fades away (gone about half a second after); pick up another and it's back at once. Each button only appears once you have that item, and always in the same spot. Until the pictures are ready (a moment after you first start playing), or if they can't be read from your game files (or a mod changed those icons), the buttons show their names instead (LIGHT, IR, BACTA: yellow while on; a tap on BACTA uses a tank, as with the picture), and the game's own squares at the top right stay. |
| **SAVE** | top right | **Tap:** opens the game's own Save screen. **Hold** for about a third of a second: a ring fills, then the game quick saves. See [Saving and loading](#saving-and-loading). |
| **LOAD** | top right | **Tap:** opens the game's own Load screen. **Hold** for about a third of a second: a ring fills, then your quick save loads. To cancel, slide off before you lift. |
| **MENU** | top right corner | **Tap** opens the game's menu (objectives, map, Jedi powers, save, load, setup and more). **Hold** opens a small tray just under it, see below. |
| **CAMERA** (the camera symbol) | top, in the middle | **Hold still:** a selfie. **Tap:** a photo. **Slide sideways:** a burst. **Slide down:** Action Freeze. **Slide up:** the cinematic burst. See [The camera](#the-camera). |
| **SABER** (your sabers) | top, right of CAMERA (once you have the lightsaber) | Opens the saber wheel: one saber or two, each hand's hilt, each blade's colour. With a FOLD in your hand, a **tap** flips it (with one in each hand: a tap the right one, a double tap both). See [The lightsaber: SABER](#the-lightsaber-saber). |
| **CHEAT** (the Sith emblem) | top, right of SABER (cheat mode only) | **Hold** for half a second: `sithewok` off or on. Red, with a soft red glow, while it's on; white while it's off. **Tap:** the cheat menu (fly, noclip, slow motion, freeze enemies, full map). See [Cheats](#cheats). |
| **VIEW** (1P or 3P) | top, right of CHEAT (once switched on in MENU's tray) | **Tap:** first person or third person, at once. |

FIRE, ALT, DUCK, ACT, JUMP and FORCE act as soon as you touch them.
LIGHT, IR, BACTA, MENU, SAVE, LOAD, CAMERA and the tray buttons act when you **lift**
your finger on them (SAVE and LOAD, held, quick save and quick load instead),
so if you touch one by mistake, slide off before you lift (on CAMERA, a slide
starts a burst or Action Freeze instead: see [The camera](#the-camera)).
CHEAT switches `sithewok` only on a hold, so a brush past can't; a tap
opens its cheat menu. Every button along the top is the same size, and the
pictures on LIGHT, IR, BACTA and CHEAT fill their buttons alike. NEXT WPN, LAST WPN
and POWERS act on a quick tap when you lift, or open their wheel when you slide
or hold (see [Tap, slide or hold](#tap-slide-or-hold)). SABER opens its wheel
however you touch it, but with a FOLD in your hand a quick tap flips the FOLD
(with one in each hand, a tap flips the right one and a double tap both;
slide or hold to open the wheel). JUMP, ACT and DUCK only ever jump, act
and crouch, in cheat mode too (flying and noclip are in the cheat menu: see
[Cheats](#cheats)).

### MENU's tray: tilt aiming, running, look speed, the HUD and buttons, FPS, camera, cheat mode, view and keyboard

**Tap MENU** for the game's menu. **Hold MENU** until its ring fills (about
half a second), and a small tray opens just under it with twelve buttons, from
left to right **GYRO**, **RUN**, **LOOK**, **HUD**, **FPS**, **CAMERA**,
**AUTO PLAY**, **CHEAT**, **VIEW**, **JUMP**, **CONTROLS** and the **keyboard**.
While `sithewok` is on (in co-op, only for the host) there's a thirteenth,
**LEVEL**, between CHEAT and VIEW.
Either keep your thumb down, slide it onto a tray button and lift, or lift
first and then tap one. Anywhere on the tray's dark backing counts as the
nearest button.

Just under the tray (or the row open under it), small dim text shows which
build you have: the build number and the day it was built, such as
*build 80 · Nov 9*. The first line of each release's description (and of
the "iOS latest build") has the same number, such as *Build 80 ·
2026-11-09*, so you can tell whether yours is the newest. It's only text,
not a button. OpenMoTS shows its own the same way.

- **GYRO:** a **tap** switches tilt aiming on or off. It comes back on in the
  mode you last used (TOUCH the first time), and it's lit yellow while it's
  on. **Touch and hold** GYRO until its ring fills for a row under the tray
  with **MODE** (**TOUCH** or **ALWAYS**) and **SENS** (**1.0x**, **1.5x**,
  the default, **2.0x** or **3.0x**). See [Tilt aiming](#tilt-aiming).
- **RUN** (the move stick's run marker, `^^`): a tap switches the game's own
  **Always Run** option on or off (the same checkbox as in the game's
  control options, saved with your settings). It's lit yellow while Always
  Run is on; then the stick always runs and has no run marker. Off, push the
  stick onto the marker to run.
- **LOOK:** how fast dragging your finger turns the view, shown on the button
  (**LOOK 1x**). Each tap goes up a step: **0.5x**, **0.75x**, **1x** (the
  default), **1.25x**, **1.5x**, **2x**, **2.5x**, **3x**, then round to
  0.5x; the tray stays open. **Touch and hold** it until its ring fills to go
  back to 1x. The app remembers it. (Tilt aiming has its own SENS, under GYRO.)
- **HUD:** the HUD and the touch buttons, in one place. Its label shows the
  HUD's look in use (*HUD CLASSIC*). A **tap** opens a panel just under the
  tray (HUD is lit while it's open), with these rows:
  - **LOOK:** **SPLIT**, two dark rounded pills at the bottom corners (on
    the left a red cross with your health and a green shield with your
    shields; on the right your ammo, then the battery's six green marks
    above the Force, the game's own Force badge and a bar, as on the game's
    own dial); **STRIP**, all of it in one pill in the middle; **CLASSIC**,
    the game's own round dials (the default); or **NONE**, no readouts. In
    SPLIT, STRIP and NONE only the two dials are left out: the rest of the
    game's HUD stays. With SPLIT, FIRE and the buttons round it sit just
    above the right pill.
  - **FONT** (SPLIT and STRIP): **DIGITAL**, upright digital-clock numbers,
    or **MODERN**, plain bold numbers. Under 25 health the health number and
    its cross pulse between red and a lighter red, twice a second, and the
    ammo number turns a lighter red when it's under a quarter of the most
    you can carry.
  - **HUD:** how see-through the readouts are (the pills, or the game's
    dials with CLASSIC), from **20%** to **100%** in 5% steps, kept when you
    lift your finger.
  - **BUTTONS:** the same for the touch controls (100% is the default): the
    buttons, their labels, the move stick and its run marker change as you
    slide. The tray, the rows under it, the Force, weapon and saber wheels
    and the FPS counter always stay at full strength, and the lowest is 20%,
    so MENU never disappears.
  - **MOVE & SIZE:** closes the tray and lets you move and size the buttons
    and the HUD yourself. The game holds still, every button shows (the
    items, SABER and POWERS too, so you can place them) and a bar appears
    under the top row. **Drag** any button to where you want it; it's kept
    on the screen, clear of the camera cutout and the other buttons. **Tap**
    a button to pick it (a gold ring), then use **SIZE** to size just that
    one, from 70% to 150% in 5% steps. **Tap ALL**, or an empty part of the
    screen, and SIZE sizes every button at once (the buttons only, never the
    HUD). **Double-tap** a button to put just it back. **Hold RESET** until
    its ring fills to put every button and the HUD back where they started,
    at their normal size. **DONE** closes it. MENU can be moved too, and its
    tray still opens in its usual place. The HUD shows as outlines: the two
    dials with CLASSIC (HEALTH and AMMO), the pills with SPLIT (HEALTH and
    AMMO) or STRIP (HUD). Drag one **up or down**, or tap it and size it
    with SIZE; none goes lower than where it starts, so they stay clear of
    the home bar. Each screen size keeps its own layout, so an iPhone and an
    iPad each keep theirs.
  - **ICON** (OpenJKDF2): the app's home-screen icon, the hooded figure with
    a red (the default), blue, green, purple or yellow saber. Tap one and the
    icon changes; iOS shows a notice saying so. Sometimes iOS only shows the
    new icon after the phone restarts, and the app says so. OpenMoTS has one
    icon for now (Mara Jade with her violet saber), so no ICON row.

  A tap on a choice changes it at once, and a tap on a row's name puts that
  row back (CLASSIC, DIGITAL, 100%, 100%; ICON's name goes back to red). On
  a small phone the panel may be taller than the room under the tray: then
  it scrolls up and down. Tap HUD again to close the panel. Any other touch
  closes it too, including one on another tray button, which then does its
  own thing; a touch on the panel's dark backing does nothing. **Touch and
  hold** HUD until its ring fills to put everything back: CLASSIC, DIGITAL,
  both opacities 100%, and every button and HUD piece in its normal place
  and size (the icon stays).
- **FPS:** shows or hides a frame-rate counter, to the left of SAVE. The FPS
  button is yellow while the counter is on.
- **AUTO PLAY** (single player): opens the panel for a self-playing show, for
  screen recordings. Its **WEAPONS** start with only the LIGHTSABER picked.
  There, **touch and hold LIGHTSABER** (a ring fills, half a second) to open
  the saber wheel and pick its look: the show then keeps that look for every
  fight (the tile says *YOUR LOOK*) instead of a new one each fight, and you
  keep it afterwards. Tap LIGHTSABER once to go back to a new look each fight
  (it stays picked; tap it again to take it off the list).
- **CAMERA** (the camera symbol): a tap shows or hides the CAMERA button
  (yellow while it's shown). Touch and hold it until its ring fills for
  CAMERA's options, **PHOTO**, **SELFIES** and **FREEZE**: see
  [The camera](#the-camera).
- **CHEAT:** cheat mode on or off. On, the CHEAT button appears and
  `sithewok` goes on. Off, `sithewok` goes off and the button goes away.
  Yellow while cheat mode is on. See [Cheats](#cheats).
- **LEVEL** (only while `sithewok` is on; in co-op, only for the host, who
  picks the level for everyone):
  a **tap** opens a list of the game's levels, numbered in order, each with
  its name and its file under it (read from your own game files; Jedi Knight
  and Mysteries of the Sith each list their own). Jedi Knight's levels 15
  and 16 have a light side and a dark side version, and both are listed,
  under the same number: the one you tap goes on along its own path. In
  Mysteries of the Sith, the last row is **Bonus**, the secret level, once
  it's set up ([The secret level](#the-secret-level-bespin)). The game holds
  still while it's open (not in co-op). Tap a level to go there, or tap the X
  or anywhere off the list to close it. Or **hold** LEVEL to count to a level. After
  half a second it shows **LEVEL 1**, then counts up one every 0.4 seconds
  (with a tick each, and *Level 7 of 21* on the message line, which sits just
  under the tray while it's open), going round to 1 again after the last
  level. Lift your finger to go to that level (the tray closes). Slide off, or close the tray, to cancel.
- **VIEW:** shows or hides the **VIEW** button on the top row, after CHEAT
  (yellow while it's shown). **Tap VIEW** to switch between first person
  (**1P**) and third person (**3P**) at once. The app remembers both, and
  starts in first person; hiding the button keeps the view you picked. The
  game's own idle camera still swings round to show you after 30 seconds
  without a touch, and goes back to your view when you play on.
- **JUMP:** how Force Jump works, **STEPS** (the default), **SMOOTH** or
  **CLASSIC**. Each tap goes on to the next, and the tray stays open. See
  [Force Jump](#force-jump).
- **CONTROLS:** **NORMAL** (the default) has the move stick on the left and
  FIRE and its buttons on the right. **SWAPPED** puts the move stick where
  your right thumb lands and mirrors FIRE, ALT, DUCK, ACT, JUMP and FORCE to
  the left, same sizes and spacing. It takes effect at once and the tray
  stays open. The top row stays as it is.
- **Keyboard** (the keyboard symbol, at the right end of the tray): opens the
  game's typing line with the iPhone keyboard, for [cheats](#cheats). Tap it
  again to close the line. While it's open, MENU and the keyboard button are
  lit yellow.

GYRO, LOOK, JUMP and CONTROLS show their setting on the button (for example
*GYRO OFF*, *LOOK 1.5x*), and MODE and SENS show theirs. Each tap on JUMP, CONTROLS, MODE or SENS
goes on to the next setting, and the tray (or row) stays open so you can tap
again.

The app remembers GYRO, SENS, LOOK, the HUD's look, font and opacity, the
buttons' opacity, where you moved the buttons and the HUD, FPS, CAMERA and its
options, CHEAT, VIEW, JUMP and CONTROLS next time you open it. The `sithewok` cheat itself always starts off when you open
the app: hold the CHEAT button to switch it on.

The tray usually sits right under MENU. On smaller screens (with the camera
cutout on the right, with Display Zoom, or at a large HUD Scale) it sits
further left, so that it stays clear of FORCE and the buttons around FIRE.
Where one row can't do that, or would run off the screen (some iPhones, more
often with `sithewok` on or the controls SWAPPED), the tray takes two rows
instead, the second starting under the left end of the first (under its
right end, with the controls SWAPPED). The tray closes after you pick FPS, CAMERA, CHEAT, VIEW, MOVE & SIZE or the keyboard, or when you
touch anywhere else. That touch still counts: touching FIRE closes the tray
and fires. Touching MENU again just closes it. If you slide off MENU while
holding it, nothing happens.

## Game controllers

Xbox, PlayStation, Backbone-style and other controllers that work with iOS
(pair them in the iPhone's Bluetooth settings, or clip the phone into a
Backbone) play the whole game, menus included. As soon as you use one, the
touch buttons disappear; touch the screen (that touch does nothing else) or
switch the controller off and they come back.

| Button | What it does |
| --- | --- |
| Left stick | Move |
| Right stick | Look |
| RT / R2 | Fire |
| LT / L2 | Alt fire |
| A / Cross | Jump |
| B / Circle | Duck |
| X / Square | Use (doors, switches) |
| Y / Triangle | Use the Force power |
| LB / L1 | Tap: next Force power. Hold: the Force wheel |
| RB / R1 | Tap: next weapon. Hold: the weapon wheel |
| D-pad left | The saber wheel (once you have the saber) |
| D-pad up / right / down | Use item / next item / previous item |
| L3 (press the left stick) | Run (press again, or stop moving, to walk) |
| R3 (press the right stick) | First or third person |
| Start / Options / Menu | Tap: the game menu. Hold: controller options |
| Back / View / Share | Tap: the map. Hold: quick save. On the saber wheel: RANDOM |
| Back + D-pad down, held | Quick load |

- **The wheels:** hold LB or RB (or push the right stick while you press it)
  and the wheel opens, as on the touch screen, and the game holds still. Point
  the right stick at a power or weapon and let go of the button to pick it.
  Point at the gap at the bottom, or press B, to cancel. If you open it without
  pointing anywhere, it stays open: point and press A, or step round with the
  D-pad. On the saber wheel:

  | Button | On the saber wheel |
  | --- | --- |
  | Right stick | Point at a colour (D-pad right steps round) |
  | A / Cross | Set the colour (the wheel stays open) |
  | Y / Triangle | The next card or blade: the RIGHT card, its blades, the LEFT card, its blades (only the cards with SAME COLOR on). Picking blade 2 doesn't split joined dots: a colour different from blade 1's does |
  | LB / L1 | The next hilt for the card you picked |
  | X / Square | Add the second saber, or go back to one |
  | RB / R1 | SAME COLOR on or off (two sabers) |
  | LT / L2 | SAME HILT on or off (two sabers) |
  | RT / R2 | AUTO OPEN on or off (with a FOLD) |
  | D-pad up | FILM on or off |
  | D-pad down | SABER THROW on or off (Jedi Knight only) |
  | L3 | CLASSIC or REFORGED |
  | R3 | Take the saber in hand ("equip") |
  | Back / View / Share | RANDOM: a new hilt and new colours. Hold it (0.3 s, RANDOM's ring fills): new colours only |
  | B / Circle, D-pad left | Close (D-pad left sets the colour pointed at first) |

  The line at the bottom of the screen shows what each button does right
  now (on two lines when it's too long for one). With a FOLD in your hand,
  picking the lightsaber again on the weapon wheel flips it (with one in each
  hand, both).
- **Quick save and quick load** need a short hold (a ring fills at the top of
  the screen), so a stray press never saves or loads.
- **Controller options** (hold Start): look speed across and up and down,
  the stick's response (SMOOTH by default; LINEAR feels more direct, PRECISE
  slower near the middle), invert look, turn acceleration (off by default),
  vibration, the FPS readout, and the keyboard for cheats. Use the D-pad and A,
  or tap them. They are remembered. If holding Start only opens the game menu
  (some controllers can't hold it on iOS), hold Back and press Start instead.
- **Your own buttons:** Setup > Controls > Joystick changes any of them, with
  the controller's own button names. Whatever you put on next/previous power
  or weapon gets the wheel when held. D-pad left only opens the saber wheel
  while nothing else is on it.
- **Menus:** the D-pad or left stick moves, A picks, B goes back. On a text box
  (a name, an address) A brings up the keyboard.
- **Updating from an older version:** if you never changed the controller
  buttons, you get this layout. If you did, yours are kept.

## Keyboard and mouse

A hardware keyboard and a mouse or trackpad (an iPad's Magic Keyboard, a
Bluetooth or USB keyboard and mouse) play the whole game, menus included. As
soon as you use them, the touch buttons disappear; touch the screen (that
touch does nothing else) and they come back. A mouse click never counts as a
touch.

**iPad:** during play the game takes the pointer: it disappears and the mouse
turns the view, round and round, as on a computer. In the menus, while the app
is in the background, during a selfie, Action Freeze or the cinematic burst,
and while MENU's tray is open, you get the pointer back (and a click works the
touch buttons there).

**iPhone:** iPhones use a mouse through AssistiveTouch (Settings >
Accessibility > Touch > AssistiveTouch, then pair the mouse). Whether iOS lets
the game take the pointer on an iPhone, and whether mouse look works there,
**hasn't been tested yet**. The keyboard should work the same as on an iPad.
Turn on FPS in MENU's tray to see what the app gets (below).

| Key or button | What it does |
| --- | --- |
| W A S D | Move (arrows turn) |
| Mouse | Look |
| Left button / Ctrl | Fire |
| Right button / Z | Alt fire |
| Middle button / X | Jump |
| C | Duck |
| Space | Use (doors, switches) |
| Shift | Run |
| Scroll wheel | Next weapon (down) / previous weapon (up) |
| 1 to 0 | Weapons |
| E / Q | Tap: next / previous Force power. Hold: the Force wheel |
| F | Use the Force power |
| G | Tap: next weapon. Hold: the weapon wheel |
| L | The saber wheel (once you have the saber) |
| H | First or third person (F1 too) |
| P | Tap: a photo. Hold: a selfie |
| O | Action Freeze on and off (P takes its photos) |
| Tab | Map |
| T | Typing line (cheats, chat) |
| Enter | Use item |
| F9 | Quick save |
| F10, held | Quick load (a ring fills at the top) |
| Esc (or Cmd-.) | Game menu, back in menus |

- **The wheels:** hold E, Q or G and the wheel opens and the game holds still.
  Move the mouse toward a power or weapon and let go of the key to pick it.
  If you let go without pointing anywhere, the wheel stays open: point with
  the mouse or the scroll wheel and click. Right click or Esc cancels. On the
  saber wheel:

  | Key | On the saber wheel |
  | --- | --- |
  | Mouse, scroll wheel | Point at a colour |
  | Click | Set the colour (the wheel stays open) |
  | 1 | Add the second saber, or go back to one |
  | 2 | The next card or blade: the RIGHT card, its blades, the LEFT card, its blades (only the cards with SAME COLOR on) |
  | 3 | Take the saber in hand ("equip") |
  | 4 | CLASSIC or REFORGED |
  | 5 | FILM on or off |
  | 6 | SABER THROW on or off (Jedi Knight only) |
  | 7 | The next hilt for the card you picked |
  | 8 | SAME COLOR on or off (two sabers) |
  | 9 | SAME HILT on or off (two sabers) |
  | 0 | AUTO OPEN on or off (with a FOLD) |
  | R | RANDOM: a new hilt and new colours. Hold it (0.3 s, RANDOM's ring fills): new colours only |
  | Esc, right click, L again | Close |

  The line at the bottom of the screen shows what each key does right now
  (on two lines when it's too long for one). With a FOLD in your hand,
  picking the lightsaber again on the weapon wheel flips it (with one in each
  hand, both). In Jedi Knight, so does pressing its key (0) again while it's
  in your hand: with a FOLD in each hand, once flips the right one, twice
  quickly both. In Mysteries of
  the Sith the lightsaber shares key 1 with the fists, and 1 switches to the
  fists as it always has: flip a FOLD there with SABER or the weapon wheel.
- **Your own keys and buttons:** Setup > Controls > Keyboard and Setup >
  Controls > Mouse change any of them; the mouse sensitivity is there too.
  Whatever key you put on next/previous power or weapon gets the wheel when
  held. H, L, P, O and F10 only do the above while nothing else is put on
  them. The scroll wheel switches weapons while nothing is put on it in
  Setup > Mouse.
- **Cmd:** while you hold Cmd, keys don't reach the game, so iPad shortcuts
  like Cmd-Tab don't open the map. Cmd-. works as Esc, for keyboards without
  an Esc key. You can also make Caps Lock an Esc key in the iPad's Settings >
  General > Keyboard > Hardware Keyboard > Modifier Keys.
- **Updating from an older version:** if you never changed the mouse buttons,
  the right button becomes alt fire and the middle one jump (the original game
  had them the other way round), and the scroll wheel switches weapons instead
  of looking up and down. If you did change them, yours are kept.
- **What the app sees:** with FPS on (MENU's tray) and a keyboard or mouse
  connected, two small lines near the bottom of the screen show: MOUSE and
  KEYS (connected or not), RELMODE (the game asking for mouse look), LOCK
  (whether the game wants the pointer locked, and whether iOS locked it), then
  how many mouse movements came in (REL: mouse look, and how far in all;
  ABS: the pointer), clicks, wheel turns (and the size of the last one) and
  key presses, and whether the last touch on the touch buttons was a click
  (POINTER) or a finger (FINGER).

## The camera

The camera button (**CAMERA** in this guide, the camera symbol in the middle
of the top row) takes selfies with everyone nearby, frozen mid-fight and
posing for you, ordinary photos and bursts of your game, and since v0.6 it
can stop time with **Action Freeze**. Everything goes straight into your
Photos app.

**It's there from the start.** To hide it (or show it again), hold **MENU**
and tap the **camera symbol** in the tray; the app remembers. The first time
you use it, iOS asks whether the app may **add photos** to your library: say
yes. The game holds still while iOS asks. The app can only add photos; it
can't see the ones already in your library.

What CAMERA does depends on how you touch it:

| Gesture | What it does |
| --- | --- |
| **Hold still** (half a second, a ring fills) | A selfie (1, 3 or 5 photos). |
| **Tap** | A photo of the game. |
| **Slide off sideways** | A burst: a photo every fifth of a second while your finger stays down. |
| **Slide down** (a long slide) | [Action Freeze](#action-freeze): stop the game and move the camera round it. |
| **Slide up** (towards the top edge) | [The cinematic burst](#the-cinematic-burst): five photos as the camera sweeps round the action. |

With **FREEZE** switched off (in [CAMERA's options](#cameras-options)), a
slide in any direction is a burst.

### Selfies

**Hold CAMERA still** for half a second (a ring fills around it).

- The whole game freezes, enemies and bosses included, and the HUD and touch
  buttons hide.
- The view switches to the phone, held out at arm's length and facing you.
  Up to **8 people near you**, in sight, turn to it and strike a **random
  pose**: wave, fist up, hand on hip, point, flex, salute, hands behind the
  head, victory sign, shrug, hand on the chin or the heart, arms crossed, an
  arm round a neighbour, and more. Some of the front row kneel on one knee or
  crouch, some turn three-quarters to the camera or lean, and now and then a
  whole group strikes the same pose. Droids and creatures just turn to the
  camera.
- **You** (Kyle, or Mara Jade in her levels of Mysteries of the Sith) hold
  the phone out in your right or left hand, strike a pose with the other, and
  look toward the lens. Sometimes you show off your gun or lightsaber
  instead. The camera angle changes from shot to shot: a little higher or
  lower, sometimes slightly tilted.
- **Now and then something unexpected happens:** someone points at
  something, someone hasn't noticed the photo, someone stares, or a
  passer-by photobombs.
- **1, 3 or 5 photos:** a selfie takes **3** unless you change it with
  **SELFIES** in [CAMERA's options](#cameras-options). Everyone poses afresh
  for each one, and the game stays frozen the whole time.
- **The flash** lights everyone up, and shots or blasts flying in front of
  someone's face are left out of the photo.
- After the flash and the shutter, the photo stays on screen for a moment.
  Then everyone goes back to exactly what they were doing and the game carries
  on. A selfie changes nothing in your game.
- **Nobody nearby?** It's a selfie of you alone. If people are spread out too
  far to fit in one photo, the ones furthest away are left out.
- Selfies are always clean photos (*... selfie.png*), whatever PHOTO is set
  to.
- **When it can't:** with no room to hold the camera out (right up against a
  wall), during a cutscene, through a scope or another camera, or when you're
  dead, it says *Can't take a selfie here*. If the last photos are still
  being saved, it says *Still saving the last photo*: try again in a moment.
  While the typing line is open, holding CAMERA does nothing (a tap still
  takes a photo).

### Photos and bursts

- **Tap CAMERA:** a white flash, the shutter sound, and the photo. A line at
  the top of the screen says when it's saved (*1 photo saved*).
- **Burst:** touch CAMERA and slide your finger off it sideways (a short
  slide is enough). The app takes a photo every fifth of a second while your
  finger stays down, up to 10, with a quick tick for each and a counter
  beside the button. Lift to stop. Burst photos are always clean ones.

### Action Freeze

New in v0.6. Touch CAMERA and slide your finger **down**, further than for a
burst.

- The game stops exactly where it is: blaster bolts, explosions, flying
  debris and everyone mid-move. The buttons hide, apart from CAMERA, and an
  **X** appears at the top right.
- **One finger** turns the camera round what it's looking at. **Two
  fingers** move it, and **pinch** to zoom in or out.
- The camera stays out of walls, closed doors and lifts. If it can't go
  somewhere, it stops. Close to a wall it moves in a little, and glides back
  out when there's room.
- **Tap CAMERA** to take a clean photo, as many as you like. **Tap the X** to
  go back to the game, which carries on from exactly the same moment.
- If it can't freeze (a cutscene, a scope, while dead), it says *Can't freeze
  here*.

### The cinematic burst

New in v0.6. Touch CAMERA and slide your finger **up**. Reaching near the top
edge of the screen is enough.

- The game freezes for a moment and the camera takes **five photos** as it
  sweeps round the action, then the game carries on by itself.
- The first photo is exactly what you saw. The other four go round the most
  interesting thing in front of you: someone you're fighting, a shot in
  flight or an explosion. In a duel or a boss fight, you and your opponent
  are both in the shots, seen from the side. With nobody around, it goes
  round you.
- The sweep picks the side with the most room, so the camera doesn't end up
  inside a wall or behind someone. In a cramped spot it sweeps less, or just
  zooms in.

### CAMERA's options

Open the tray (hold MENU, then lift), then touch and hold the **camera symbol
in the tray** until its ring fills. A row opens under the tray with three
buttons:

- **PHOTO:** what a tap takes. Tap PHOTO for its three tick boxes: **CLEAN**
  (just the game: ticked unless you change it), **HUD** (with the health and
  ammo gauges) and **HUD+BTNS** (with the touch buttons too, as you see the
  screen). Tap each to tick or untick it; at least one stays ticked. With
  more than one ticked, each tap of CAMERA takes one photo of each, of the
  same moment.
- **SELFIES:** how many photos a selfie takes: **1**, **3** (the default) or
  **5**. Each tap goes on to the next.
- **FREEZE:** **ON** (the default) or **OFF**. Off, sliding CAMERA down or up
  is just a burst, as before v0.6.
- Touch anywhere else to close the row and the tray.

### Where the photos go

- Photos are full-screen PNGs named after the app and the time, for example
  *OpenJKDF2 2026-10-12 14.05.09 clean.png* (a burst's are numbered:
  *... burst 01.png*; *OpenMoTS ...* in Mysteries of the Sith).
- **If Photos access is off,** they go to the Files app instead, in
  *OpenJKDF2 > Screenshots* (or *OpenMoTS > Screenshots*), and the message
  says so. To use the Photos app again: *Settings > Privacy & Security >
  Photos*, then the app, then *Add Photos Only*.

## Tilt aiming

You can also aim by turning and tilting the iPhone, on top of dragging. **Tilt
aiming starts switched off.** Hold **MENU** and tap **GYRO** in its tray to
switch it on or off. It comes back on in the mode you last used (TOUCH the
first time). To choose between TOUCH and ALWAYS, or change the sensitivity,
hold GYRO in the tray until its ring fills, then tap **MODE** or **SENS**:

- **GYRO OFF** (the default): no tilt aiming. The app doesn't read the
  motion sensor at all.
- **GYRO TOUCH:** turning the phone aims while either thumb is touching the
  game: your left thumb on the move stick (even resting there without moving),
  or your right thumb on the look area (resting or dragging) or on FIRE, ALT,
  DUCK, ACT, JUMP or FORCE. So while your left thumb is on the stick, moving
  your right thumb from the look area to FIRE doesn't interrupt aiming, and
  while you walk, turning the phone always aims. To move the phone back to a
  comfortable position, lift both thumbs: the view stays exactly where it is,
  and when you touch again it carries on from there, like lifting a mouse off
  the desk. The buttons along the top (NEXT WPN, LAST WPN, SAVE, MENU
  and the rest) and POWERS don't count.
- **GYRO ALWAYS:** turning the phone always aims, with or without a thumb down.

**SENS** sets how far the view turns: 1.0x, 1.5x (the default), 2.0x or 3.0x.
At 1.0x the view turns exactly as far as the phone does. GYRO is lit yellow
while tilt aiming is on.

Good to know:

- **The view never resets or springs back.** Tilt aiming only adds the way
  the phone turns. There's no "straight ahead" position it returns to, so
  however you hold the phone when you start, that's where you start from.
- Turning left and right works however far back you tip the phone, even lying
  flat on a table. It also works lying down with the screen facing you from
  above, or on your side. Tilting the top of the phone toward you looks up.
- Tilt aiming pauses while a wheel (Force, weapon or saber), the cheat typing
  line or MENU's tray is open, and for a moment after you turn the phone round
  to the other landscape side.
- The game's mouse sensitivity (*Setup > Controls > Mouse*) doesn't change it.
  Use SENS instead (hold GYRO in the tray).
- If the device has no motion sensor, GYRO says **NO GYRO** and does nothing.

## Force Jump

Force Jump jumps when you **lift** your finger off FORCE, and how long you
held it decides how high. It has 4 levels (the stars on the Force wheel):
each star raises the highest jump, and gives you a little longer to reach it
(0.35 s a star, so 1.4 s at 4 stars). Choose how holding works with **JUMP**
in MENU's tray:

- **SMOOTH:** a **tap** is the lowest Force Jump (a bit under
  half the full height). The longer you hold, the higher it goes, smoothly,
  up to the highest for your stars. A **gold ring** fills inside FORCE as you
  hold, with a light tick when it's full: lift whenever the ring shows the
  height you want.
- **STEPS** (the default): the same heights in clear steps, one a star. A tap is the lowest
  step, and every 0.35 s you hold goes up a step, with a tick and a quarter
  more of the gold ring (at 4 stars), to the highest.
- **CLASSIC:** exactly as the original game: a quick tap is the **highest**
  jump, and so is a hold past the highest; only a hold in between is lower.
  No ring.

In every style the jump costs the same Force and needs you on the ground (or
on water), and the other Force powers work as before.

## The Force wheel

**POWERS**, the small button by FORCE, opens the Force wheel (see
[Tap, slide or hold](#tap-slide-or-hold) for the three ways to use the button). **The game pauses while the wheel is
open.** Every Force power always has the same slot, whether you've learned it
yet or not (powers you haven't learned are dark):

- **Left side, blue: light side.** From the top: Healing, Persuasion,
  Blinding, Absorb, Protection.
- **Across the top, gold: neutral.** From the left: Jump, Speed, Seeing, Pull.
- **Right side, red: dark side.** From the top: Throw, Grip, Lightning,
  Destruction, Deadly Sight.
- **The gap at the bottom** means *cancel*.
- **Saber Throw** (Jedi Knight, with **SABER THROW** on in the saber wheel, or
  while `sithewok` is on): at the very top, between Speed and Seeing. The
  slices get a little narrower to make room, so on most screens the stars are
  a little smaller, and so are the names Destruct and Deadly Sight. Every power
  still shows its stars. See [SABER THROW](#the-lightsaber-saber).

**Stars:** under the name of each power you've learned, a row of four stars
shows its level, one gold star per level (a power at level 2 shows two gold
stars and two empty ones).

Once you've picked a power, use it with **FORCE**.

### Tap, slide or hold

POWERS, NEXT WPN and LAST WPN work the same way (NEXT WPN and LAST WPN open
the same weapon wheel). Each has three gestures:

- **Quick tap** (lift within about a third of a second, without sliding):
  POWERS selects your **next learned Force power**, skipping the ones you
  haven't learned (the FORCE button shows which one you have now). NEXT WPN
  switches to your **next weapon**, LAST WPN **back to the one before** (if
  there is one: dimmed, a tap does nothing). No wheel opens.
- **Touch and slide (quickest):** as soon as your thumb slides away from the
  button, the wheel opens. Keep sliding towards a slot. A short slide in the
  right direction is enough, but you can also slide all the way onto it. The
  slot pops out, its name shows in the middle, and you feel a light tick.
  **Lift to select it.** To change nothing, lift in the gap at the bottom, in
  the middle of the wheel, or back where you started. A slide too short to
  point at anything leaves the wheel open for tapping.
- **Touch and hold still** for about a third of a second: a ring fills round
  the button, and the wheel opens and **stays open**. Lift, then tap a slot to
  select it. (Or, without lifting, slide your thumb out from the button to
  pick by sliding after all.)

With the wheel open for tapping: tap a slot to select it. Tapping a power you
haven't learned, or a weapon you can't switch to, does nothing. Tapping
anywhere else (the middle, the gap, outside the wheel, or the buttons at the
top left) closes the wheel without changing anything.

## The weapon wheel

**NEXT WPN** and **LAST WPN** open the weapon wheel when you slide or hold
them (a quick tap switches to the next weapon, or back to the one before). It works like the Force wheel (see
[Tap, slide or hold](#tap-slide-or-hold)), and **the game pauses while it is
open** too.

Every weapon always has the same slot, whether you've found it yet or not, in
the order of the number keys on PC, clockwise from the bottom left: Fists,
Bryar Pistol, Stormtrooper Rifle, Thermal Detonator, Bowcaster, Repeater,
Rail Detonator, Sequencer Charge, Concussion Rifle, Lightsaber. The gap at the
bottom means *cancel*. The colours show the kind of ammo: gold for the fists
and the lightsaber (no ammo), blue for energy cells, green for power cells and
red for explosives.

- **Pictures of the weapons** (new in v0.9-beta4, both apps): each slice
  shows its weapon, drawn the first time you play from the game's own 3D
  models in your game files (nothing from the game comes with the app). The
  wheel is dark glass: the weapon you point at (or, until you point, the one
  in your hand) lights up in its colour, and the middle shows it big, with
  its name and ammo. If a weapon's model can't be read, its slice shows its
  name instead.
- **Under each weapon you have, its ammo count** shows (in green, near the
  middle of the wheel): the same number the
  HUD shows with that weapon in hand (energy cells for the Bryar and the
  rifle; power cells for the bowcaster, repeater and concussion rifle; rail
  charges for the rail detonator; how many thermal detonators and sequencer
  charges you're carrying). Weapons that share ammo show the same number. The
  fists and the lightsaber show no count.
- **Weapons you haven't found yet are grey**, with no count.
- **A weapon you have but can't fire is dark in its own colour**, with its
  count (usually **0**), and can't be selected. The bowcaster needs more than
  1 power cell and the concussion rifle more than 7, as in the game, so they
  can be dark at 1 or 7. Thermal detonators and sequencer charges are their own ammo: when
  you have none left they show as not found.
- The weapon in hand has a white edge.

If you pick a weapon while the game is still switching weapons (just after a
switch), it switches as soon as the game is ready, within a second or so. That
includes the weapon you're putting away: pick it to switch straight back. A
quick load drops a pick that is still waiting.

## The lightsaber: SABER

New in v0.6. Once you have the lightsaber (or while `sithewok` is on), a
**SABER** button appears on the top row, right of CAMERA. Its picture shows
your sabers as they are: each in its hilt's shape (a plain blade, CROSS with
its guard, STAFF with a blade out of each end, FOLD folded or open) and each
blade in its own colour, two crossed in an X when you hold two.

Tap or hold SABER to open the **saber wheel** and then tap a colour, or slide
off it towards a colour and lift. The gap at the bottom cancels, and the game
holds still while the wheel is open. **With a FOLD in your hand, a tap on
SABER flips it** (open or folded) instead. With a FOLD in each
hand, a tap flips the right one and a quick second tap the left one too, so
a double tap flips both. A slide, or a short hold until its ring fills,
still opens the wheel.

While the saber wheel is open, JUMP, ACT, ALT, FIRE, DUCK, FORCE and POWERS
are hidden to make room (they can't be used while a wheel is open anyway), and they come
back when it closes. The buttons along the top stay. A tap on an empty spot
closes the wheel and changes nothing.

### A card for each hand

Beside the colour ring there's a card for each hand: **RIGHT** on the right of
the ring, and with two sabers **LEFT** on the left. Each card shows that
hand's colours and has its own **HILT** button.

- **Tap a card** to choose which hand the ring paints: its edge turns gold.
  The line under the colour's name, in the middle of the wheel, says where a
  colour goes: "right saber color", "left saber color", "color for both", or
  "right saber, blade 2".
- **Each blade has its own colour.** A card shows a dot and the colour's name
  for each blade. NORMAL and CROSS have one blade, STAFF and FOLD two.
  - A new STAFF or FOLD starts with both blades the same colour: two joined
    dots and one name.
  - **Tap the second dot** to pick blade 2: a gold ring goes round it and the
    middle says "right saber, blade 2" (or left). The dots stay joined until
    you tap a colour that's different from blade 1's: then blade 2 takes it
    and the dots split, each with its own name. Tap the first dot for blade 1
    alone. Tapping the colour's name picks the whole saber, like the card.
  - **Tap the card itself** to paint the whole saber again: both blades take
    the colour and join up.
- **HILT** on a card changes only that hand's saber. Tap it for the next one:
  **NORMAL** (the game's own saber), **CROSS** (Kylo Ren's crossguard saber),
  **STAFF** (Darth Maul's double-bladed saber) or **FOLD** (Dark Rey's
  folding double saber), then round again. Each hand can have its own, for
  example CROSS in the left hand and STAFF in the right. Fighting and hits
  are the same for every hilt. If you picked CROSS in an older version, you
  get one saber with the CROSS hilt, in the same colour.
- **One saber or two:** with one saber there's only the RIGHT card, and a
  dashed **+ 2ND SABER** box where the LEFT card goes. Tap it for a second
  saber in your left hand (it comes back the way you left it). With two, the
  LEFT card has a small **x** in its top right corner: tap it to go back to
  one saber. It's a separate small spot above the colour, so a tap on the
  card or its colour can't drop your saber by mistake.
- **SAME COLOR and SAME HILT**, two switches under the LEFT card (with two
  sabers). With SAME COLOR on, a colour you tap goes to every blade of both
  sabers, and a tap on a dot picks its whole card. With SAME HILT on, a HILT
  tap changes both sabers. Both are off to start, so nothing changes unless
  you switch them on. They only work while you hold two sabers: with one,
  they wait, still on, for the second saber to come back.
- Every tap on a card, a dot, HILT, + 2ND SABER, the x, a switch or RANDOM
  gives a small tick and leaves the wheel open, so you can set everything in
  one go.
  Your sabers, colours and switches are remembered at once. The card you
  picked lasts until you close the game: it starts on the RIGHT card.

### The rest of the wheel

- **The colours:** ORIGINAL (the game's own, unchanged: green in Jedi
  Knight, orange in Mysteries of the Sith), red, crimson, orange, amber,
  yellow, lime, green, teal, cyan, light blue, blue, purple, magenta, pink,
  white, and black with a bright edge.
- **CLASSIC or REFORGED**, at the top of the wheel's middle (above the
  colour's name), picks how every colour looks. Tap it to switch. The wheel
  stays open and changes at once, and so does the blade in your hand. The
  app remembers it.
  - **CLASSIC** (the default): every colour's earlier look, from before the
    film-style glow, with green on the wheel in both games (17 colours).
    If you picked REFORGED before, you keep it.
  - **REFORGED:** most colours glow like the film blades, a white-hot middle
    in a haze of colour. In Jedi Knight there's no green on the wheel,
    because ORIGINAL is the game's own green (16 colours).
  - In Jedi Knight, a green you kept (picked in CLASSIC) shows as
    ORIGINAL while REFORGED is on, and is shown to other players as
    ORIGINAL too. Switch back to CLASSIC and it's green again.
- **FILM** (it was called BEAM), an on/off switch under the RIGHT card, picks
  the blade's look. Tap it to switch. The wheel stays open, and the blade in
  your hand changes at once. The app remembers it (a BEAM you set before
  stays on). It changes every hilt's blades, CROSS's too (see the CROSS
  hilt below).
  - **Off** (the default): the game's own blade, which narrows to a point.
  - **On:** a blade as in the films, as long as the game's own (switching
    doesn't change the length) and slim to the films' proportions, the same
    width all the way, with a rounded end. Its core is white hot, its colour
    is at the edges and in a soft glow close round it, and it shimmers very
    faintly (still while the game is held). The glow only adds light: it's
    strong in the dark and gentler on bright walls, and never darkens what's
    behind it. White's glow is a softer, cool silver blue (thrown too), and
    so is the coloured edge of its core; only its middle stays white, so it
    looks as slim as the other colours'.
  - Hits work as the game's always have, and the game's hits already reach
    past its own blade: a normal swing hits a quarter further than the blade
    it draws, the strongest attacks up to two and a half times as far, and
    the sparks show where a hit lands. That's the same with FILM on or off.
  - It works with every colour, ORIGINAL included, in both CLASSIC and
    REFORGED. It shows in first and third person, with two sabers, in selfies
    and Action Freeze. A thrown saber gets the glow too (Saber Throw in
    Mysteries of the Sith, and SABER THROW in Jedi Knight).
  - **Two sabers crossing** in first person: each saber is drawn whole, the
    nearer one over the other (never cut in steps), and with FILM their
    white-hot middles shine through each other where the blades cross, as
    light does.
  - **Depth in first person:** with FILM, the glow round your own blades in
    first person is softer the further off that part of the blade is, so a
    blade pointing away fades a little toward its tip and the further of two
    sabers glows less. The blade itself, its middle included, stays as it
    is all the way to the tip. Third person and everyone else's sabers look
    as before.
  - It's a setting for your own screen. It changes your blade, and in
    multiplayer the blades of players whose game sends their saber choice.
    Players on other builds keep the game's blade.
  - **Enemies get it too.** With FILM on, the enemy Jedi's sabers have the
    same film look: Yun, Gorc and Pic, Maw, Sariss, Boc and Jerec in Jedi
    Knight, and in Mysteries of the Sith the Sith statues and the dark
    visions of Kyle and Mara. So do the other characters the game gives a
    saber, like Kyle and Mara in the final scene of Mysteries of the Sith,
    in that scene's own colours. Each keeps its own colour (Maw's dark red,
    Jerec's red, Gorc's and Pic's orange, Yun's yellow, Sariss's blue,
    Boc's purple) and the length the game gives it, and big Gorc keeps his
    broad blade. A saber in a colour the game doesn't have (from a mod)
    stays as the game draws it. CLASSIC or REFORGED doesn't change them.
    With FILM off they look exactly as before.
  - Only the look changes: the reach and damage of every attack stay as the
    game has them.
- **AUTO OPEN**, an on/off switch under FILM, shows only while a FOLD is in
  either hand (see below). On to start.
- **RANDOM** (a small die), under the RIGHT card's switches, always in the
  same spot: just under AUTO OPEN's spot, even when AUTO OPEN isn't
  showing. So nothing moves, and a second tap can't land on AUTO OPEN when a
  random FOLD makes it appear.
  - **Tap it:** every saber you hold (one or two) gets a different hilt and
    a different colour (never the one it has, and never one that looks the
    same). A STAFF or FOLD with joined dots gets one new colour; with split
    dots, two new ones. A saber that becomes a STAFF or FOLD from a one-blade
    hilt starts with joined dots, as with HILT (a STAFF with split dots that
    becomes a FOLD stays split).
  - **Hold it** for 0.3 s (a gold ring fills round it, like SAVE's):
    new colours only, the hilts stay. Let go sooner and it's a tap. Slide
    off it and nothing happens.
  - With **SAME HILT** on, both sabers get the same new hilt. With **SAME
    COLOUR** on, every blade gets the same new colour.
  - It never changes how many sabers you hold, CLASSIC or REFORGED, FILM,
    AUTO OPEN or SABER THROW. The colours come from the wheel you see (this
    game's, in this look), and the hilts are the four on HILT.
  - Like the switches, it gives a tick, is remembered at once and leaves the
    wheel open. On a controller it's Back (View, Share); on a keyboard, R.
    (On the smallest iPhones, 320 points tall, the controller's or the
    keyboard's button line along the bottom leaves no room for the RANDOM
    chip while they have the wheel open: Back and R still work.)
- **The wheel stays open** after you pick a colour, so you can change every
  blade in one go. Close it with the gap at the bottom, or by tapping an empty
  spot.
- **EQUIP**, in the middle of the wheel, closes it and puts the lightsaber in
  your hand. It's dim while you don't have the saber.

### The hilts, two sabers and Saber Throw

- **STAFF and FOLD:** a blade out of each end of the hilt, each in its own
  colour. Only the look changes: the saber hits as the game's own, and the
  second blade doesn't hit anything.
- **FOLD** folds its two halves side by side, or opens into a staff. It
  lights folded.
  - **AUTO OPEN on** (the default): it opens on your first swing and folds
    again 5 seconds after your last (never before a swing). Two FOLDs open
    and fold together.
  - **AUTO OPEN off:** it only changes when you flip it, and stays the way
    you left it, across levels and loads. With two, each stays the way you
    left it.
  - **Flip it yourself:** tap SABER, or pick the lightsaber again on the
    weapon wheel while it's in your hand (touch or controller). On a
    keyboard in Jedi Knight, its key (0) again does it too (in Mysteries of
    the Sith, key 1 switches to the fists instead). Your flip always wins:
    folded by hand, it stays folded until 5 seconds go by without a swing;
    opened by hand, it stays open until you swing and then 5 seconds go by.
  - **With a FOLD in each hand,** each is its own: a tap on SABER flips the
    right one, and a quick second tap the left one too (a double tap flips
    both: two open ones fold, one open and one folded swap). The key (0)
    works the same way, once or twice quickly. The weapon wheel flips both.
    With one FOLD and another hilt, every tap flips the FOLD.
  - A thrown FOLD flies the way it left your hand (a folded one snaps open
    just after the throw). With AUTO OPEN off it comes back the way you left
    it (thrown folded, it snaps shut as you catch it); with AUTO OPEN on it
    comes back open and folds 5 seconds later if you don't swing.
  - **Its sounds:** when you open it yourself, a saber whoosh as the second
    blade swings out, then a heavy clunk as it locks open. When AUTO OPEN
    opens it on a swing, you hear your swing and the clunk. Folding, a
    lighter click as it shuts, so you can tell the two apart. A FOLD thrown
    folded clunks as it locks open in the air (one that comes back very
    quickly makes its sound in your hand instead).
- **Mixed pairs:** with two sabers each arm holds its own saber its own way:
  a CROSS low at the side, a STAFF or FOLD as a staff, a NORMAL in the usual
  two-saber stance. Only CROSS crackles.
- **The CROSS hilt:** a jagged blade that crackles and comes to a point,
  two short blades coming out of two small dark metal vents either side of
  the top of the hilt, and a glow in the blade's colour (on a bright wall
  it only tints). A CROSS looks the same however you hold it: on its own,
  beside another hilt, as one of two CROSS sabers, in either hand, and
  thrown. (Before, only two CROSS sabers had this softer, slightly narrower
  glow, so they don't wash together where they cross; a CROSS on its own
  glowed wider and brighter.) It works with every colour, in both CLASSIC and
  REFORGED, and shows in first and third person and in Action Freeze. With
  two sabers you can hold two of them, one in each hand. A thrown CROSS saber (Saber Throw in Mysteries
  of the Sith, SABER THROW in Jedi Knight, each of the two with two sabers) gets the
  glow, the vents and the two short blades too. With FILM on, a CROSS is
  Kylo Ren's blade as the films show it: FILM's white-hot core and glow,
  narrowing over its last third to a sharp, ragged tip, but unstable. Its
  edges crackle in fine, rough bits right up to the tip, which flickers out
  a little past the end, while its white-hot middle keeps a steady width
  (only its rounded end moves with the tip), and now and then, at no set
  beat, a small spark in its own colour spits off it or a side blade and
  fades close by; its two short blades are the same, each narrowing to a
  ragged point, their glow running into the blade's at the hilt. A
  thrown one looks the same. With FILM off it's the jagged blade above, as
  before. Only the look changes: the main blade hits as usual, and the
  vents and the short side blades don't hit anything.
  - **Lighting it:** as in the films, the main blade comes on first, as any
    saber's does; the two short blades stay dark, then spark on together
    0.8 seconds later, growing out in a tenth of a second with a brief
    brighter glow. Putting it away, the short blades go first, quickly, then
    the main blade. The same with FILM on or off, in first and third person,
    and when you change a lit saber's hilt to CROSS on the saber wheel. The
    timing follows the game's clock, so it's the same at 60 or 120 frames a
    second and holds still whenever the game does.
  - **Kylo Ren's low guard:** between swings Kyle (or Mara) carries a CROSS
    saber low, the hand by the hip and the blade angled down and out to the
    side, the free hand hanging (with two, both sabers low, the hands
    further apart), standing, walking, running, crouching and
    jumping alike. In first person the blade leans out a little to the side
    and stands as tall as your other blades, and the crossguard always
    faces you side on. A swing starts from the guard
    and is the game's own swing exactly (the same reach, timing and
    damage), and he settles back into the guard after. Blocks, Force powers
    and drawing or putting the saber away play as the game has them.
  - **Its sound:** the hum is rougher and lower than a plain saber's, never
    quite steady, and it crackles, with a sputter as it ignites; its swings
    and switching off are a little lower too. It's made from the game's own
    saber sounds, and plain sabers sound as they always did.
  - In multiplayer, other players who pick the CROSS hilt on this build (or
    CROSS on an earlier one) are carried and heard the same way on your
    screen.
- **Two sabers fight for real:** the second blade strikes, deals damage and
  throws sparks like the first. In first person both arms move, and between
  swings he holds the two sabers casually, hands apart and a little low,
  blades tipped out, the middle of the view clear; now and then he shifts
  to a forward-and-back guard or lets his hands wander, and the sabers
  cross only in a quick X now and then. They rise and fall with Kyle's
  breathing, each hand drifts on its own and now and then makes a small
  adjustment. The longer he stands still, the more restless he gets: he
  leans in with one saber leading, flicks a wrist, feints, half raises a
  block and lets it go, changes his guard, and very rarely rolls a saber
  loosely in his hand. Never more than one of these every 8 to 10 seconds,
  never the same as the last three, and any swing, block, weapon change,
  run, jump or Saber Throw takes over at once. A faint shimmer plays on each blade. Kyle has no new animations, so in his
  two-handed swings the blades come from nearly the same place.
  With a STAFF (or an opened FOLD) in one hand and another saber in the
  other, that arm stays where it holds any saber at rest, coming up from
  its bottom corner of the view, and only the STAFF turns in your hand to
  lie across the view (before, the arm was raised mid-screen and the
  cut-off end of its sleeve showed). The STAFF turns back for a swing and
  across again after it, so swings look as before.
- **Only the look changes,** and only in your own single-player game: the
  saber's damage, your saves and the levels are untouched. The colours show
  in first and third person, in selfies and in Action Freeze. The app
  remembers one saber or two, each hand's hilt, every blade's colour and the
  switches.
- A lightsaber that only `sithewok` gave you goes away again when the cheat
  goes off (see [Cheats](#cheats)). One the game gave you stays.
- **Saber Throw** (Mysteries of the Sith): a thrown saber flies in its own
  colour, any of the 17. **With two sabers, each tap of FORCE throws one:**
  the right saber first, then the left (at least a quarter of a second
  later, on a slightly different path). Mara fights on with the one still
  in her hand, and each saber comes back to its own hand when she catches
  it. Each throw costs the power's usual Force, and with both thrown she's
  on her fists until one comes back, as in the original. With one saber,
  Saber Throw is exactly the original.
- **SABER THROW** (Jedi Knight only), an on/off switch at the top right of
  the saber wheel, gives Kyle Mysteries of the Sith's Saber Throw. Tap it to
  switch. The wheel stays open, and the app remembers it. It's off to start.
  - **On:** Saber Throw is on the Force wheel for the whole game, at the top
    between Speed and Seeing. Pick it there and use it with **FORCE**. Off
    again, it leaves the wheel, and if it was your power, the power you had
    before comes back.
  - **Stars:** it follows Kyle's Jedi rank, one star for every two ranks
    (rank 1 or 2: one star, up to rank 7 or 8: four). It never uses your
    stars: it isn't on the star screen between levels, and your ranks,
    powers, light or dark side and the ending stay as they were.
  - **Force:** 100, 80, 60 or 40 at one to four stars, as in Mysteries of the
    Sith, and a full Force bar always throws (at rank 1 the bar holds 50, so
    one throw empties it). It's neither light nor dark side.
  - **It needs the lightsaber:** with none (levels 1 to 3, or when a level
    takes it away), it's dimmed and won't throw.
  - **The throw:** Kyle throws his saber, which spins out, hits whatever it
    meets with sparks, and flies back to his hand. With no saber left in his
    hand he's on his fists until it's back, then draws it again. You can't
    pick the saber while it's out. Five seconds after the throw it's back
    whatever happens, and a game saved mid-throw keeps the saber. (An older
    version of the app loading that game leaves a saber on the floor to pick
    up.)
  - **With two sabers, each tap of FORCE throws one,** the right first, then
    the left, as in Mysteries of the Sith. The thrown saber has your colour,
    look, FILM and hilt.
  - With `sithewok` on, Saber Throw is on the wheel at four stars even with
    SABER THROW off, and costs no Force. The switch then shows on (a little
    dim) and a tap leaves your own setting alone: with the cheat off it's
    back the way you set it. It's never in multiplayer or co-op, and
    Mysteries of the Sith has no SABER THROW switch (it has its own Saber
    Throw).

## Saving and loading

- **Tap SAVE** to open the game's own Save screen, the one in the game's
  menu: type a name (or keep the one it offers) and save, or cancel. Either
  way you're back in the game straight after.
- **Tap LOAD** to open the game's own Load screen and pick any of your saves
  (a save from another level loads that level), or cancel to go back to the
  game.
- **Hold SAVE** until the ring fills (about a third of a second) to quick
  save, to the game's quick-save slot, the same one F9 uses on PC. It saves
  once, as soon as the ring is full (even if you lift just then).
- **Hold LOAD** until the ring fills to load that quick save, once, as soon
  as the ring is full. If the quick save is from another level, that
  level is loaded. If you haven't quick saved yet, it says *No quicksave yet*.
- **Slide off** SAVE or LOAD before you lift and nothing happens, even if
  you slide back on. Neither works while the cheat typing line is open.
- **Holding with more than one finger** still saves or loads only once. To do
  it again, touch and hold the button again. If you hold SAVE and LOAD
  together, only the one whose ring fills first goes off (if both fill in the
  same frame, it saves).
- **Where the game doesn't offer saving or loading**, a tap does nothing, as
  before: in multiplayer and co-op, during one of a level's scenes (holding
  still quick saves there), during AUTO PLAY's show, and SAVE while you're
  dead. In Mysteries of the Sith, also while a cutscene plays or Mara can't
  move, as in its own menu.
- The game's menu (tap MENU) still has its Save and Load too, as on PC.
- Your player profile and all saves are stored in *Files > On My iPhone >
  OpenJKDF2 > jk1 > player* (or in the `player` folder next to your game
  files, if they're somewhere else in the OpenJKDF2 folder). Copy that folder
  somewhere safe now and then.

## Multiplayer

**New, and not yet tested on two iPhones.** It has been tested with two to
four copies of the game on a computer. Please report what happens on your
phones.

Up to four players on the same Wi-Fi. Every player needs the same app
(Jedi Knight or OpenMoTS) and the same game files. The desktop builds of
this port use the same networking, so a computer can join too.

### Hosting

1. Tap **Multiplayer**, then **Host Game**.
2. Pick **Deathmatch** (fight each other) or **Co-op Campaign** (play the
   story together).
3. Pick an episode and a level, and tap **OK**. A password is optional.
   **Advanced** has **Allow Cheats** (off unless you tick it): each player
   may use cheats on themselves, the Sith button too.
4. The first time, you make a multiplayer character (your name is filled
   in; tap **OK**, pick a look, tap **Save**, then **OK**).

Players on the same Wi-Fi see your game by themselves. A line at the top
also shows your address (for example `192.168.1.20`), for friends joining
from elsewhere.

The first time, iOS asks to let the app find devices on your network.
Say **Allow**, or nobody can find or join your game. (If you said no:
*Settings > Privacy & Security > Local Network*. Join Game also tells you
when it isn't allowed to look.)

### Joining

1. Tap **Multiplayer**, then **Join Game**.
2. Games on the same Wi-Fi are listed by themselves. Tap one to join.
   - **Played before** lists hosts you joined before, and says if they
     aren't answering. If a host's address has changed, it shows up as
     found on the Wi-Fi instead.
   - For a friend elsewhere, type their address in the **Address** box and
     tap **Join**.
3. If the game has a password, type it. If it's wrong, it says so and you
   can type it again.
4. Pick your character (the first time, you make one), and you're in.

If joining fails, the message says why: a mistyped address, no game at
that address, a full game, or a wrong password.

To change who you play, tap **Multiplayer Characters** on the Multiplayer
screen (in co-op the host always plays Kyle, or Mara).

### Joining a game of the original 1997 Jedi Knight

You can also join a game hosted by the original Jedi Knight (JK.EXE) on a PC,
for example one announced for a community game night. This is new and
experimental: it has only been tried against a stand-in on a test computer,
not yet against a real PC game or a real router.

1. Tap **Multiplayer**, then **Join Game**.
2. Type the host's address (numbers or a name) in the **Address** box and
   tap **Join**. The app tries our own games and the original game's at the
   same time and uses whichever answers.
3. If that address has several games, a list shows each one's name, level
   and players. Pick one and tap **Join**.

Things to know:

- **Your home internet, not mobile data.** For a game on the internet, the
  original game's host connects back to you, so the app asks your router to
  let that through (usually TCP 2300 and UDP 2350) while you play, and gives
  the ports back afterwards. Most home routers allow this.
- **If your router can't be asked,** the app still tries to join. It works if
  you forwarded those ports to your phone yourself, or if your phone has an
  address of its own on the internet.
- **To forward the ports by hand,** give your phone a fixed address on your
  Wi-Fi in the router's settings, then forward TCP 2300 and UDP 2350 to it.
  The app usually uses those two; if it can't get through, the message names
  the exact ports it used.
- **If it can't get through,** the message says so: turn on UPnP or NAT-PMP
  in the router's settings, or forward the ports as above. On mobile data it
  can't work.
- **Jedi Knight only.** OpenMoTS can't join original Mysteries of the Sith
  games yet.
- **Joining only.** You can't host a game for the original to join.

### Co-op

- The host plays the story's own character (Kyle, or Mara in OpenMoTS).
  Everyone else plays the multiplayer character they picked.
- Objectives are shared. When the level ends, everyone goes to the next
  level together.
- After a level, the two score screens and the Force powers screen go on
  by themselves (30 s each, and 90 s). Stars you don't spend are kept.
- Each player keeps their own weapons, ammo, items and Force powers from
  level to level. Keys and objectives stay with the level, as in single
  player.
- Your weapons follow the story, as in single player. In Jedi Knight you
  start with your fists and the Bryar pistol, and the lightsaber comes in
  level 4.
- When a level takes your weapons, it takes them from everyone: on the
  light side path in Jedi Knight, Sariss's level takes the lightsaber
  until its end, and Mara's prison in OpenMoTS takes everything but her
  fists.
- If you die, you come back at the level's start with what you had when
  the level began, but not what the level has taken from you.
- If your path differs from the host's (light or dark side), you follow
  the host's level.
- With cheats allowed, the host can pick a level for everyone (sithewok,
  hold LEVEL in MENU's tray), and a level in which you used cheats adds
  nothing to the gear you carry on. In Jedi Knight, everyone has the
  lightsaber from level 4 on, wherever you pick, and not in levels 1 to 3.

### The Force in co-op

Everyone's Force follows the story, as in single player. Each player has
their own.

- Your multiplayer character only gives your looks (and in OpenMoTS its
  class's ammo). Its rank and stars aren't used in co-op, and every class
  plays the story's Jedi Force. The **Max Rank** setting is for deathmatch
  only, so co-op doesn't show it.
- In Jedi Knight you have no Force in levels 1 to 3. Force Speed comes at
  the end of level 3, your rank goes up from level 4, and new powers come
  as the story gives them.
- At the end of a level you get the story's stars, and spend them on the
  Force powers screen. What you buy is kept for the next levels. The
  screen only shows the powers the story has given you so far.
- Secrets count for everyone: when anyone finds one, it counts for the
  whole team. Find them all and everyone gets the extra star.
- Each player picks their own powers and keeps their own light or dark
  side. The host's side decides the levels and the ending. If you are on
  the other side, you still get your side's power where the story splits
  (for example Force Destruction on the dark side).
- Someone who joins a campaign that has already started gets the host's
  rank and as many stars as the host has earned. They spend them on the
  Force powers screen at the end of that level.
- In OpenMoTS, Kyle's levels start with his Force as in single player.
  Mara starts over at rank 2 with 3 stars on her first level. Each level
  gives 2 stars (one more for all its secrets), and your rank comes from
  the stars you have spent.
- With cheats allowed, a level in which you used cheats still gives the
  story's rank, stars and powers, but you don't keep the cheats' Force.
- Killing innocent people counts towards the dark side for whoever did
  it, as in single player, and carries on from level to level.
- The Force energy bar is full at the start of every level.

### Co-op saves

- The host's game saves the campaign at the start of every level: the
  level and everyone's gear. Your single-player saves are never touched.
- The save is in the **coop** folder next to your game files (one file
  per episode).
- To carry on, tap **Multiplayer**, then **Resume Co-op**, and pick the
  campaign. A player who drops out and rejoins gets their gear back.
- A Jedi Knight save from v0.9-beta1 or earlier, at level 1, 2 or 3, has
  a lightsaber it shouldn't. Carrying the campaign on takes it away.
- A save from v0.9-beta1 or earlier keeps everyone's Force as it is (often
  rank 4, with all the powers on offer), but it isn't topped up any more:
  from then on it follows the story.
- Starting a new **Co-op Campaign** on an episode that has a save asks
  first. The old save is kept, with the date and time added to its name
  (the five most recent for each episode). Put the date part back as
  `.txt` to go back to it.

### Your lightsaber in multiplayer

Other players see your saber as you set it on the SABER wheel: every
blade's colour, two sabers if you chose them, each saber's hilt, and a FOLD
open or folded. Players on a build from before
the HILT button see one saber with the CROSS hilt as their CROSS, and two
sabers with the CROSS hilt as two plain sabers. Players on a build from
before CROSS (v0.8-beta2 and older) see a CROSS as one plain saber in its
colour.
CLASSIC or REFORGED changes how you see every saber on your screen, yours
and theirs. FILM is for your screen too:
it changes your blade and theirs as you see them. One thing reaches other
players: in Jedi Knight, a green you kept shows as ORIGINAL while REFORGED
is on, and other players see it as ORIGINAL too. In multiplayer the second saber is only
for looks. It doesn't hit, to keep things fair for players on other
devices.

### Playing over the internet

Use **Tailscale** (a free VPN app) on every device. Join with the host's
Tailscale address, which the host's top line also shows (`100.x.x.x`).
Tailscale encrypts the game, and needs no router setup.

A game with a **password** is encrypted too. Only players who type the
right password get in, and nobody else can read or change the game on the
way. The password itself is never sent. Use a long one (four or more
random words): someone who records a player joining could try to guess
it.

A game without a password isn't encrypted. If you open a port on your
router instead of using Tailscale (UDP 27020), always set a password.

## Cheats

Cheats go into the game's typing line (on PC, that's where chat goes):

1. During a level, **hold MENU** until its ring fills, then tap the
   **keyboard** button at the right end of the tray that appears under it.
2. A typing line opens at the top of the screen, with the iPhone keyboard.
   Type the cheat (autocorrect is off here, so it goes in exactly as typed),
   then tap **return**.
3. To close the line without sending anything, tap **MENU** (or the keyboard
   button in the tray again).

While the typing line is open, most other touch buttons don't work. The
exceptions: **MENU** (and the tray's keyboard button) close the line, and
**POWERS**, **NEXT WPN** and **LAST WPN** close it and open their wheel when
you slide or hold them (a quick tap does nothing while you type). Cheats only work in single
player. Some cheats need `on` or `off` after them.

| Type this | What it does |
| --- | --- |
| `sithewok` | Everything at once, plus picking a level; type it again to switch it off: see [sithewok](#sithewok) below. This one was added by this iOS build. |
| `jediwannabe on` / `jediwannabe off` | Invincibility on / off |
| `eriamjh` | Fly (type it again to stop) |
| `noclip` | Fly through walls (type it again to stop). This one was added by OpenJKDF2. |
| `whiteflag on` / `whiteflag off` | Turns enemy AI off / on |
| `slowmo on` / `slowmo off` | Slow motion on / off |
| `red5` | All weapons and ammo |
| `wamprat` | All items: bacta tanks, IR goggles, field light, keys and so on |
| `bactame` | Full health and shields |
| `yodajammies` | Full Force meter |
| `5858lvr` | Shows the whole level on the map (MENU > Map). Type it again to undo. |
| `imayoda` | All light side and neutral Force powers |
| `sithlord` | All dark side and neutral Force powers |
| `raccoonking` | All Force powers |
| `deeznuts` | Force level-up: sets all your Force powers (and your Jedi rank to match) to 1 star, then 2, 3 and 4 stars on each later use, then back to 1. It starts at 1 star even if you already had more, so late in the game it can make you weaker. |
| `thereisnotry` | Finishes the current level |

`imayoda`, `sithlord` and `raccoonking` also set your Jedi rank to 2 and the
powers they give to 1 star, and `imayoda` takes away any dark side powers you
have (`sithlord`: any light side powers). Late in the game they can make you
weaker, so save first.

### sithewok

`sithewok` is this iOS build's own cheat (the original game doesn't have it).
It gives you everything at once: all weapons and ammo, all items, every Force
power at 4 stars with the top Jedi rank, full health, shields and Force meter,
and invincibility. While it's on:

- **The Force meter never drains**, however much you use your powers.
- **Ammo never runs out:** every kind is filled to its most when it goes on,
  and refills as you fire, the battery for the field light and IR goggles
  too.
- **Falls never hurt you**, however far you drop.
- **The Force catches you** if you fall into a bottomless pit: a soft blue
  flash, and you're back on the ledge you fell from.
- **It stays on** through new levels and loaded games, and puts everything
  back at the start of each level. Your weapon in hand and your selected
  Force power come with you to the next level.
- **JUMP, ACT and DUCK only ever jump, act and crouch.** Flying and noclip
  are in the cheat menu (see
  [Cheat mode: the CHEAT button](#cheat-mode-the-cheat-button) below).
- **Pick a level** with **LEVEL** in MENU's tray (hold MENU; LEVEL is there
  while the cheat is on, right of CHEAT). **Hold LEVEL**: after half a second
  it shows **LEVEL 1**, then counts up one every 0.4 seconds (with a tick
  each, and *Level 7 of 21* on the message line), going round to 1 again
  after the last level. Lift your finger to go to that level. Slide off, or
  close the tray, to cancel. A quick tap only says how. **DUCK only ever
  crouches**, so crouching behind cover never takes you to another level.

**Typing `sithewok` again switches it off** (so does the CHEAT button,
below): no more invincibility, endless Force or safe falls.
You keep the weapons, items and Force powers it gave you, except a lightsaber
you only had from the cheat. Type `sithewok` once more to switch it back on
and fill everything back up. It also goes off when you close the app (swipe
it away).

### Cheat mode: the CHEAT button

Hold **MENU** and tap **CHEAT** in the tray. A **CHEAT** button with the **red
Sith emblem** appears on the top row and `sithewok` goes on. Then:

- **Hold CHEAT** for half a second (a ring fills) to switch `sithewok` off
  (the emblem turns white) or on again (red, with a soft red glow). A tap
  never switches it, so you can't by accident.
- **Tap CHEAT** for the **cheat menu** (single player): a dark panel under
  the button with a row for each of the game's own cheats, its name, a line
  saying what it does, and **ON** or **OFF** (gold while on). Tap a row to
  switch it; the menu stays open so you can switch another. Touch anywhere
  else to close it (that touch does nothing more). The game holds still
  while it's open. The rows:
  - **Fly** (the game's `eriamjh`, `freebird` in Mysteries of the Sith): no
    gravity; forward goes where you look, hold **JUMP** to rise and
    **DUCK** to sink. Walls still stop you.
  - **Noclip** (`noclip`): fly straight through walls; JUMP and DUCK rise
    and sink here too. Switched off, you fall again (or keep flying, if Fly
    is on).
  - **Slow motion** (`slowmo`, `gospeedgo`): the whole game at a fifth of
    its speed.
  - **Freeze enemies** (`whiteflag`, `statuesque`): the enemies' minds
    stop, so they stand where they are and don't fight.
  - **Full map** (`5858lvr`, `cartograph`): the whole level shows on the
    map, every room and everything in it.
- **The cheat menu works with or without `sithewok`.** Its switches are
  separate from it. They all go off when a new level starts or a game is
  loaded, and when you leave cheat mode. The menu only turns off what it
  turned on itself (a cheat you typed stays as you left it). There's no
  invincibility row: that's what `sithewok` gives.
- **Typing works too:** typing `sithewok` while it's off switches it on and
  brings the CHEAT button back. Typing `sithewok` while it's on switches it
  off and the button goes away. Holding the button instead leaves it on
  screen, white.
- **To leave cheat mode,** tap CHEAT in the tray again: `sithewok` goes off
  and the button goes away.
- The app remembers cheat mode, but `sithewok` itself starts off each time
  you open the app: hold CHEAT to switch it on.
- **The Emperor greets you** whenever you switch `sithewok` on: with CHEAT in
  the tray, by holding the CHEAT button, or by typing it. He stays quiet when
  you switch it off. You only hear him if you've added your own sound clips
  (see [Your own Emperor](#your-own-emperor) below). He plays at the game's
  sound effects volume, so turn that down if you'd rather not hear him.

#### Your own Emperor

The app doesn't come with any sound clips. To hear one when you switch
`sithewok` on, add your own:

1. Open the **Files** app and go to *On My iPhone > OpenJKDF2* (*OpenMoTS* for
   Mysteries of the Sith).
2. Make a folder called **`Emperor`** there (long-press an empty spot >
   *New Folder*).
3. Put your clips in it: mp3, m4a, aac, wav, caf or aif files, any names, up
   to 16 MB each. The app picks one at random each time (never the same one
   twice in a row), from the first 16 by name.

An `Emperor` folder in your game files' folder works too: next to `Episode`
and `Resource`, in `jk1` (`mots` for OpenMoTS) or wherever your game files are.
If both have clips, the one straight in the OpenJKDF2 (or OpenMoTS) folder is
used.

Clips you add while the game is running count from the next time you switch
`sithewok` on. With neither folder holding any, cheat mode is silent.

### sithewok's catches in Jedi Knight

(Mysteries of the Sith's are in [its section](#mysteries-of-the-sith).)

- **It can change the story.** With every light and dark power at 4 stars,
  the two sides cancel out, so when the game picks your path (after level 14)
  you get the light side unless you've killed more than about one in five of
  the civilians. Switching it off doesn't undo this, because you keep the
  stars. If you care which side you end up on, keep a save from before you
  first use `sithewok`, or wait to use it until your path has been set after
  level 14.
- On the Force screen after level 14, where your path is set, the game takes
  the other side's stars away one at a time, which takes about 16 seconds if
  you've used `sithewok`. Wait until it stops before you tap OK, or your path
  isn't fully set until a later Force screen.
- **Picking a level** with LEVEL jumps straight there, skipping the story in
  between, and goes to the level itself rather than the cutscene before it.
  Where a level number has a light and a dark side version, the list shows
  both; counting with LEVEL held gets the first (light side). Keep a normal
  save of your real progress.
- Pits that a level's own script uses to end you (rather than an ordinary
  fall) can still kill you.

## Settings worth knowing

All of these are in the game's own *Setup* screens (tap MENU, then Setup, or
use Setup from the main menu):

- **Always Run** (*Setup > Controls > Options*): off by default, which is why
  the stick has its run circle. Turn it on to run all the time, in every
  direction.
- **HUD Scale** (*Setup > Display*): how big the health and ammo gauges are.
  The iOS default is 2.5. Tap the box to type a new value.
- **Performance** (*Setup > Display*): if the game feels slow, try setting
  *SSAA Multiplier* below 1 (for example `0.75` or `0.5`), which draws the game
  at a lower resolution. *Enable SSAO* and *Enable Bloom* are off by default;
  if you turned them on, turn them off again. Turn on the FPS counter (MENU
  tray) to see the effect. (*Enable HiDPI* makes no difference on iOS.)
- **Look speed:** use **LOOK** in MENU's tray (0.5x to 3x). Dragging to look
  also goes into the game as mouse movement, so the *Sensitivity* slider in
  *Setup > Controls > Mouse* changes it too. Changing the sensitivity doesn't
  change any bindings, so it's safe (see the next point).
  Tilt aiming has its own setting, SENS (hold GYRO in MENU's tray, see
  [Tilt aiming](#tilt-aiming)).
- **Keyboard bindings** (*Setup > Controls*): **leave these at their defaults.**
  The touch buttons press the game's default keys, so if you rebind an action,
  its touch button stops working.

## Troubleshooting

- **The app closes as soon as it opens:** its signature has probably expired
  (7 days with a free Apple ID). Refresh it in AltStore or SideStore, or install
  it again. Also check Developer Mode and "Trust" (see
  [Sign and install it](#sign-and-install-it)).
- **There's no OpenJKDF2 folder in Files:** open the app once first, so it
  creates the folder.
- **"OpenJKDF2 is missing the following required assets":** the message lists
  which files it couldn't find and, after *Root dir*, the folder it looked in.
  Check the files are in `jk1/episode` and `jk1/resource`, and not one folder
  deeper (inside `jk1`). The app also looks straight in the OpenJKDF2 folder,
  and in the folders directly inside it, for a `resource` folder with
  `Res2.gob` in it. Make sure the files aren't still zipped.
- **I copied the folders into OpenJKDF2, not into jk1:** since v0.4 that works
  too, as long as `Episode` and `Resource` are straight in the OpenJKDF2
  folder. Your saves then go in a `player` folder next to them. `jk1` is still
  the recommended place: if you'd rather have them there, move `Episode`,
  `Resource` and `MUSIC` (and `player`, if you've played already) into `jk1`.
- **I tapped *Install Mysteries of the Sith*:** the app now asks for the
  expansion's files. Close the app and open it again; it should start Jedi
  Knight again. You may see an empty `mots` folder next to `jk1`, which you can
  leave or delete.
- **No music:** copy the `MUSIC` folder next to `Episode` and `Resource` (into
  `jk1`, see step 1). Not every copy of the game includes it.
- **No cutscenes:** copy `Resource/video` too.
- **I can't see the touch buttons:** they only show while you're playing a level.
  In menus, tap the menu items directly.
- **The view turns when I move the phone:** tilt aiming is on. Hold MENU and
  tap GYRO to switch it off (it says GYRO OFF). Or hold GYRO in the tray and
  set MODE to TOUCH, so it only aims while a thumb is on the move stick, on
  the look area or on the buttons around FIRE (see [Tilt aiming](#tilt-aiming)).
- **Tilt aiming stops for a moment when I move my right thumb to FIRE (GYRO
  TOUCH):** keep your left thumb on the move stick. Tilt aiming then carries on
  while your right thumb is in the air. It only stops when both thumbs are up.
- **A touch button does nothing:** if you changed the key bindings in
  *Setup > Controls*, change them back to the defaults. Also, the typing line
  might still be open: tap MENU to close it.

## Mysteries of the Sith

**Star Wars Jedi Knight: Mysteries of the Sith** (1998), the expansion, has its
own app: **OpenMoTS**, new in v0.4. It's the same game engine and the same
touch controls, in a second app with its own icon and its own folder in the
Files app, so it installs next to OpenJKDF2 and keeps its files, saves and
settings (SENS, GYRO, FPS and CAMERA too) apart from Jedi Knight's. It only
needs Mysteries of the Sith's own files. The camera, SABER and its saber
wheel (for Mara's saber), and cheat mode with the CHEAT button all work
there too.

**How well it's tested:** OpenMoTS has had much less testing than OpenJKDF2.
It has been tested on a computer, with the real game engine, the Mysteries of
the Sith files and simulated touches: the menus, the first level, the HUD,
the main buttons, both wheels, the cheats and `sithewok`, quick save and
quick load, the item buttons, finishing a level and starting the next, and
Mara Jade's first level. Tilt aiming and the sound haven't been checked in
OpenMoTS yet. On an iPhone, it has only been checked to start and run with
the files in its folder so far. It hasn't been played through on one, and it
hasn't been tried on an iPad.

**What you need:** your own copy of Mysteries of the Sith (GOG and Steam sell
it), installed on a computer (find its folder the same way as for Jedi Knight,
in [1. Get your game files ready](#1-get-your-game-files-ready)), and room on
your phone for about 450 MB (under 200 MB without the cutscenes and music).

1. **Download `OpenJKDF2-MotS-iOS-unsigned.ipa`** from the
   [latest release](https://github.com/sithewok13-dev/OpenJKDF2-iOS/releases/latest).
   Sign and install it the same way, with the same tool, as OpenJKDF2
   ([2. Install the app](#2-install-the-app)). With a free Apple ID, it counts
   as one more of your 3 sideloaded apps. If your tool says you've reached the
   limit, **don't delete OpenJKDF2** to make room: that deletes its game files
   and saves too. Deactivate or remove a different app instead.
2. **Open OpenMoTS once.** It tells you the game files are missing, with a
   long path that ends in `Documents/mots`. That's normal: it has just created
   its folder. Close it.
3. **In the Files app, go to *On My iPhone (or On My iPad) > OpenMoTS > mots***
   and copy the `Episode`, `Resource` and `MUSIC` folders from your Mysteries
   of the Sith folder into it, the same way as for Jedi Knight
   ([3. Copy the game files to your iPhone](#3-copy-the-game-files-to-your-iphone)).
   It should look like this:

   ```
   On My iPhone
   └── OpenMoTS
       └── mots
           ├── Episode
           │   ├── JKM.GOO
           │   ├── JKM_KFY.GOO
           │   ├── JKM_MP.GOO
           │   └── JKM_SABER.GOO
           ├── Resource
           │   ├── JKMRES.GOO
           │   ├── JKMsndLO.goo
           │   ├── JK_.CD
           │   └── VIDEO        (cutscenes)
           └── MUSIC            (soundtrack)
   ```

4. **Open OpenMoTS again.** The intro plays, then you make a player and start
   *Single Player > New Game*.

Things to know:

- **Not in `mots`?** Like OpenJKDF2, OpenMoTS also finds the files when
  `Episode` and `Resource` are straight in the *OpenMoTS* folder, or in a
  folder of their own inside it (see
  [3. Copy the game files to your iPhone](#3-copy-the-game-files-to-your-iphone)).
  `mots` is still the recommended place. Your saves go in a `player` folder
  next to the files, wherever they are.
- **Keep the two games apart.** Mysteries of the Sith files go in OpenMoTS's
  `mots` folder only, never in OpenJKDF2's `jk1`, and Jedi Knight files don't
  go in `mots`.
- **Deleting OpenMoTS deletes its folder too**, `mots` and your saves
  (`mots/player`) included.
- **Updating:** install a newer `OpenJKDF2-MotS-iOS-unsigned.ipa` with the same
  tool and Apple ID, as for OpenJKDF2. It replaces the app and keeps your
  files and saves. That includes going from the OpenMoTS test build on the
  "iOS latest build" pre-release to a release.
- *Expansions & Mods* in OpenMoTS has no entry for Jedi Knight: open the
  OpenJKDF2 app instead.
- The **Force wheel** shows the 17 Force powers you can use in Mysteries of
  the Sith, in its four tiers (the four columns of its Force screen),
  clockwise from the bottom left: tier I (gold) up the left side, tier II
  (green) at the top left, tier III (blue) at the top right, and tier IV
  (purple) down the right. Defense is for multiplayer only, so it isn't on
  the wheel.
- The **weapon wheel** shows its 17 weapons, in the order NEXT WPN goes
  through them. The E-Web and the Carbo Gun are purple.
- **Cheats** go in the typing line as in Jedi Knight ([Cheats](#cheats)).
  Mysteries of the Sith's own cheats work: `diediedie` (weapons),
  `gimmestuff` (items), `morelife` (health and shields), `trixie` (Force
  meter), `cartograph` (map), `iamagod` (every Force power), `trainme` (Force
  level-up), `boinga on` / `boinga off` (invincibility), `freebird` (fly) and
  `gameover` (finishes the level). The Jedi Knight names in the table work
  here too, except `imayoda` and `sithlord`, which do nothing in Mysteries of
  the Sith.

### The secret level (Bespin)

Mysteries of the Sith has a hidden bonus level, *Bespin Showdown*, where you
play Luke on Cloud City. Its files are in a zip on the game's disc,
`UNSUPPORTED.ZIP`, in `Resource/Video`. On a computer you have to set it up
by hand. OpenMoTS does it for you:

1. **Check you have the zip.** It's in the `Resource/Video` (or `VIDEO`)
   folder of your Mysteries of the Sith folder or disc. Some downloads (Steam,
   for one) don't have it.
2. **Copy it to your phone with the rest**: it goes in
   *OpenMoTS > mots > Resource > VIDEO*, where it is on your computer. If you
   copied the whole `Resource` folder, it's there already. (`mots/Resource`
   works too.)
3. **Open OpenMoTS.** It finds the zip and makes the folder
   `Episode/MotS Secret Level` from it, as on a computer. This happens once:
   after that, the zip can go.
4. **Start it** from *Single Player > New Game*: pick **MotS Secret Level**
   in the list of episodes. With `sithewok` on, it's also the last row of
   LEVEL's list (**Bonus**).

Without the zip, nothing changes: no new episode, and no Bonus row. If you
already set it up on a computer, copying that `MotS Secret Level` folder into
`mots/Episode` works too. The Jedi Knight app never does any of this.

### Cheats in Mysteries of the Sith

`sithewok` works in Mysteries of the Sith too, with everything it does in
Jedi Knight (see [Cheats](#cheats)): all weapons and ammo, all items, every
Force power at 4 stars with the top Jedi rank, full health and shields,
invincibility, the endless Force, safe falls, the Force catching you in pits,
and picking a level with LEVEL in MENU's tray (and the
secret level, once it's set up: see below).
Cheat mode, the CHEAT button and its cheat menu work the same way. The catches in Mysteries
of the Sith:

- Your Force powers stay through the Force screen at the end of each level.
  Normally Mysteries of the Sith takes back powers beyond what your rank
  allows. This lasts until the app is closed, in any game you play (also after
  you switch `sithewok` off). If you load a game saved with these powers after reopening
  the app, switch `sithewok` on again before the level ends, or the Force
  screen turns them back into stars.
- While you have them, the Force screen's *Choose* numbers and left-over stars
  don't matter: just tap *Ok*.
- When the story switches to Mara Jade (level 5), the game gives her her own
  starting powers, rank and weapons, and `sithewok` puts everything back once
  her level has started. If anything's missing, hold CHEAT to switch it off
  and on again.
- After the opening video of a level, your weapon in hand comes back a moment
  later than in Jedi Knight.

If something doesn't work in OpenMoTS, please say so in your bug report
([Reporting bugs](#reporting-bugs)).

## Known issues and limitations

- **Experimental build.** It has only had limited testing so far. It may
  crash, and the touch layout may not suit every iPhone or iPad screen.
- **Mysteries of the Sith (OpenMoTS) is new, and has had much less testing.**
  On an iPhone, it has only been checked to start and run so far (see
  [Mysteries of the Sith](#mysteries-of-the-sith)). In OpenJKDF2, please
  ignore *Install Mysteries of the Sith* under *Expansions & Mods*.
- **What's new in v0.6 has been tested mostly on a computer**, with the real
  game engine and simulated touches: the saber colours and two sabers, cheat
  mode and its holds (fly, noclip, picking a level), Action Freeze and the
  cinematic burst, and the new selfies. Some of it has been tried on an
  iPhone, but not all of it, and not on an iPad. If something looks or works
  wrong, please report it (see [Reporting bugs](#reporting-bugs)).
- **Two sabers use Kyle's one-saber moves:** there are no new animations, so
  in his two-handed swings the blades come from nearly the same place, and
  the resting stances are in first person only.
- **Action Freeze close to walls:** the camera keeps out of walls and closed
  doors, but very close to one the view behind it can come out black.
- **The selfie camera** (new in v0.5) has been tried on an iPhone (photos and
  lots of selfies in Jedi Knight) and tested on a computer with the real game
  engine, each selfie checked to put the level back
  exactly as it was. Selfies in Mysteries of the Sith have only been tested on
  a computer. With low-detail 1990s models, some poses can look a little odd
  up close. If a selfie looks strange, or the game doesn't carry on as before
  after one, please report it.
- **Finding the files outside `jk1` and `mots`** is new in v0.4, and has
  mostly been tested on a computer. If an app doesn't find your files, put
  them in `jk1` (or `mots`) as this guide shows.
- **Multiplayer is new.** It is tested with copies of the game on a
  computer, not yet on two iPhones. Over the internet, use Tailscale, or
  give the game a password (that encrypts it).
- **Multiplayer cutscenes:** each player watches the between-level
  cutscenes on their own. Whoever finishes first waits to join the next
  level.
- **No in-app file picker.** Game files have to be copied into the app's
  folder (`jk1`, or `mots` for OpenMoTS) with the Files app (or Finder /
  Apple Devices).
- **Not every PC key has a touch button.** There is no previous-power
  button: use the Force wheel (POWERS). For weapons, LAST WPN goes back
  to the one you held before. There is no button for the
  in-game map overlay (MENU > Map shows the map instead), and no button for
  inventory items other than field light, IR goggles and bacta.
- **The run circle only runs straight ahead.** Turn on *Always Run* if you want
  to run in every direction.
- **The touch buttons only know the default key bindings** (see
  [Settings worth knowing](#settings-worth-knowing)).
- **What's new in v0.9-beta4** (the HUD's pills and panel, MOVE & SIZE, the
  weapon pictures, the cheat menu and the icons) has been tested on a
  computer, with the real game engine and simulated touches, and has been in
  the iPhone test builds, but not every part of it has been tried on an
  iPhone, and none of it on an iPad.
- **Game controllers, keyboards and mice** haven't been tested on a real
  iPhone or iPad yet. On an iPhone, mouse look may or may not work (see
  [Keyboard and mouse](#keyboard-and-mouse)).
- **Free Apple ID signing expires every 7 days**, and deleting the app deletes
  your files and saves.

## Reporting bugs

Please report problems with this iOS build on this repository's
[issue tracker](https://github.com/sithewok13-dev/OpenJKDF2-iOS/issues)
(you need a free GitHub account). Please don't report them to the upstream
OpenJKDF2 project, unless the same thing also happens in the desktop version.

To help track a bug down, please include:

- your device model and iOS version, for example *iPhone 15, iOS 18.5*
- which app: OpenJKDF2 (Jedi Knight) or OpenMoTS (Mysteries of the Sith)
- which build you're using: the line under MENU's tray (for example
  *build 80 · Nov 9*), or the release name (for example *v0.9-beta4*). (AltStore
  and Settings show the app's version as 0.9.9: that's the engine's version,
  not the release name.)
- what you did, what you expected, and what happened instead, plus the
  level and roughly where in it, if that matters
- a screenshot or a screen recording, if you can
- whether you copied the cutscenes and music, and whether you changed any
  settings

Please don't attach any of the game's own files.

## Credits and legal

- **OpenJKDF2** is by shinyquagsire23 (Max Thomas) and the OpenJKDF2
  contributors: <https://github.com/shinyquagsire23/OpenJKDF2>. That
  includes the upstream iOS support this build is based on. OpenJKDF2 is
  released under a permissive license: see [LICENSE.md](../../LICENSE.md).
- This build also includes other open-source libraries, each under its own
  license:
  - [OpenAL Soft](https://github.com/kcat/openal-soft/blob/d3875f333fb6abe2f39d82caca329414871ae53b/COPYING)
    (GNU LGPL, version 2 or later), linked statically into the app, and
    [libsmacker](../../src/external/libsmacker/COPYING) (GNU LGPL 2.1). Their
    full source, and the build scripts to rebuild the app with a changed
    version of them, are in this repository (OpenAL Soft as the `lib/openal`
    submodule).
  - [SDL3](https://github.com/libsdl-org/SDL/blob/f87239e71e42da91ca317a12eefb82cfbf3393eb/LICENSE.txt)
    and [SDL_mixer](https://github.com/libsdl-org/SDL_mixer/blob/72a81869b45e249e8e67102db4e98dd2441f05a1/LICENSE.txt)
    (zlib license), with libogg, libvorbis and Opus (BSD-style licenses)
  - [ANGLE](https://github.com/google/angle/blob/4b7308a36376199c095ccb0ab69b773daa8b9fbe/LICENSE)
    (BSD-style license), which runs the game's OpenGL ES graphics on Metal
  - [fcaseopen](../../src/external/fcaseopen/LICENSE.txt) and
    [libsmusher](../../src/external/libsmusher/LICENSE) (MIT license)
  - Hyllian's xBR-lv2 upscaler (MIT license, its notice in
    [iosItemIcons.c](../../src/Enhanced/iosItemIcons.c)), which makes LIGHT's,
    IR's and BACTA's pictures bigger from the game's own icons
- OpenJKDF2 contains **no original game assets**. You need a legitimately
  purchased copy of Jedi Knight: Dark Forces II to play (and of Mysteries of
  the Sith, for OpenMoTS). The pictures on LIGHT, IR and BACTA are made on
  your phone from the icons in your own game files; none come with the app.
- Star Wars, Jedi Knight, LucasArts and related names are trademarks of
  Lucasfilm Ltd. and/or its affiliates. This project is not affiliated with,
  endorsed by or supported by Lucasfilm, Disney or LucasArts.
