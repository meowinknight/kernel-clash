![Views](https://gitviews.com/repo/meowinknight/kernel-clash.svg)
# Kernel Clash

A 2.5D fighting game starring free-software mascots: 3D characters, side-on fights, made for a gamepad.
Built with **Godot 4.8** and models from [SuperTuxKart](https://supertuxkart.net).

![Four moments from the game: Yumi swings a phone, Konqi's popup windows, Gnu turning into ASCII art, and the GPL falling on Konqi](docs/hero.jpg)

> **Status: prototype.** The name is a working title. The gray look and the plain menus are on purpose: moves,
> fighters and maps come first. Almost all sound effects are switched off for now; the music is on.

- 14 fighters in 11 classes, each with a special and an ultimate that fit who they are
- 7 maps with their own layout and their own way to hurt you
- Parries, guard breaks, launchers, air attacks, cancels and a stun evade
- Against the CPU (3 levels), an arcade ladder, two players on one machine or online, and training
- No physics engine and no animation files: fights are plain 60 Hz logic, and every pose is set from code

## Contents

1. [Getting started](#getting-started)
2. [Controls](#controls)
3. [How a fight works](#how-a-fight-works)
4. [The fighters](#the-fighters)
5. [Frame data](#frame-data)
6. [The maps](#the-maps)
7. [Game modes](#game-modes)
8. [Online play](#online-play)
9. [How the code works](#how-the-code-works)
10. [Changing the game](#changing-the-game)
11. [Known gaps](#known-gaps)
12. [Credits and licenses](#credits-and-licenses)

## Getting started

**Just want to play?** Download the Linux or Windows build from the
[releases page](https://github.com/meowinknight/kernel-clash/releases/latest), unpack it and run `kernel-clash.x86_64`
or `kernel-clash.exe`. It needs a 64-bit PC with a graphics card that supports Vulkan. Godot is not needed.
On Linux it runs natively on Wayland, and on X11 where there is no Wayland. `--display-driver x11` before any other option forces X11.

- **Android:** `kernel-clash-android.apk`, for Android 7 and newer. The phone asks once whether apps from outside the store are
  allowed. The buttons are on the screen, and in menus you tap the rows and the fighters; a gamepad works too.
- **FreeBSD and OpenBSD:** `kernel-clash-bsd.tar.gz` has the game without its engine. Get that first, with `pkg install godot` or
  `pkg_add godot` (4.7 or newer), then run `kernel-clash.sh`.

Linux, Windows and BSD can play each other online. A phone against a PC is not tested yet. On Android and BSD the game only says when there is a new version, and opens its page.

To run it from the source instead, you need **Godot 4.8** (the standard build, not .NET). Every asset the game uses is in this repository.

```sh
git clone https://github.com/meowinknight/kernel-clash.git
cd kernel-clash
ln -s /path/to/Godot_v4.8-stable_linux.x86_64 godot
./godot --headless --import                           # after cloning, and after pulling new scripts
./godot                                               # play
```

`./godot -e` opens the project in the editor. The link is ignored by git.

### Making standalone builds

```sh
mkdir -p build/kernel-clash build/kernel-clash-windows
touch build/.gdignore
./godot --headless --export-release Linux build/kernel-clash/kernel-clash.x86_64
./godot --headless --export-release Windows build/kernel-clash-windows/kernel-clash.exe
```

Each is the whole game in one file. When sharing one, add `README.md`, `CREDITS.md`, `LICENSE` and `licenses/`.

This needs Godot's export templates once: in the editor, *Editor > Manage Export Templates > Download*. Linux,
Windows, Android and BSD are set up; other systems need their own preset in `export_presets.cfg`.

### Updates

From 0.4.0 on the game updates itself. When it starts, and every minute while it runs, it asks GitHub for the newest release. If
there is a newer one, a yellow text above the fighters in the title menu says so. The version row of the menu always shows how
it stands: press that row to download it and once more to restart into it; closing the
game instead installs it too. Without internet nothing happens, and the row can be pressed to look again. Nothing about you or
the game is sent. For a release, `config/version` in `project.godot` has to be the same as its tag (`v0.4.0` for `0.4.0`), and
the two packed files keep their names.

## Controls

The first gamepad is player 1, the second is player 2. The keyboard always works too. Buttons are named as on an
Xbox pad.

| Action | Gamepad | Player 1 keys | Player 2 keys |
|---|---|---|---|
| Move | Left stick / D-pad | A, D | Left, Right |
| Jump, again in the air for a double jump | A | W | Up |
| Light attack | X | J | Numpad 1 |
| Heavy attack, or the class skill | Y | K | Numpad 2 |
| Special; the ultimate when the meter is full | B | L | Numpad 3 |
| Special, saving a full meter | LT | I | Numpad 5 |
| Dash; evade while stunned | LB | Space | Numpad Enter |
| Block; parry if well timed | RB or RT | Shift | Numpad 0 |
| Launcher / sweep | Up / down + Y | W / S + K | Up / Down + Numpad 2 |
| Drop through a thin floor | Down + A | S + W | Down + Up |
| Steer Kiki's ultimate | Right stick | Movement keys | Movement keys |
| Pause | Start | Esc | |
| Chat, when online | Back | T | |
| Menu: confirm / back | A / B | J or Enter / K or Backspace | Numpad 1 / 2 |

F11 toggles fullscreen.

These are the defaults. **Options**, in the main menu and while paused, changes the keys of both players and the gamepad buttons, and has
separate volumes for music and sound effects. A key that is already used is swapped, so nothing is ever on two actions,
except up and jump. Movement on a gamepad, Esc, F11 and T stay as they are. The choices are kept in `options.cfg` in the game's
user folder (`~/.local/share/godot/app_userdata/Kernel Clash` on Linux).

New here? **Tutorial** in the main menu teaches all of this step by step.

## How a fight works

Two rounds win the match. A round ends when someone has no health left, or after 99 seconds, when whoever has more
health wins. Everyone starts a round with 100 health.

### Reading the screen

| Bar | Meaning |
|---|---|
| Large, coloured | Health. It turns red at 25 |
| Blue | Guard. Blocking uses it up |
| White | Special. Full means ready |
| Yellow | Ultimate meter. Bright yellow means ready. It carries over between rounds |
| Under the fighter | Evade. Green means ready; it blinks when it would get you out of a stun right now |

### Attacks and combos

- A hit that lands can be **cancelled** into something stronger: light, then heavy, then special. A light can also
  be followed by another light.
- A **launcher** that lands can be cancelled into a jump, to keep going in the air.
- **Sweeps** wear a block down faster than other attacks (20 guard).
- **Air heavies** knock the foe downwards.
- Every further hit of a combo does 15% less than the one before, but always at least 1.
- Presses are remembered for 7 frames, and also during the short freeze when a hit lands.

### Defending

| | How | What happens |
|---|---|---|
| **Block** | Hold block, facing the attack | A sixth of the damage, at least 1. It never kills. Each hit costs as much guard as it would have done damage |
| **Guard break** | Run out of the 60 guard | Stunned for 70 frames. Guard comes back at about 7 per second |
| **Parry** | Press block up to 8 frames (0.13 s) before a hit | No damage, from any side, even against attacks that cannot be blocked |
| **Dash** | Dash, on the ground | A quick step. Nothing hits you for the first 9 of its 14 frames |
| **Evade** | Dash while stunned, with a full bar | Breaks out of the stun: away from the foe, or left or right with the stick. Untouchable for 26 frames |

**More on parries.** A close attacker takes 6 damage and is stunned for 45 frames; a parried projectile just
disappears, except the characters of Tux's `cat /dev/random`, which fly back. Pressing block again within 20 frames opens no new window, so mashing doesn't work. After a success
there is no such wait. Keep holding block after parrying the first hit of a volley to parry the rest too, as
long as they follow within 50 frames of each other.

**More on the evade.** It works on hits, guard breaks and parry stuns, on the ground and in the air. The bar takes
10 seconds to fill and starts each round full. The press has to come after the hit.

### Ultimates

Both fighters fill their meter with every hit: 1.1 per point of damage dealt (at least 2 a hit) and 0.9 per point
taken. Parries add 10, or 3 for a projectile. Damage from ultimates fills nothing. At 100, the special button does
the ultimate.

Every ultimate starts with a wind-up. Getting hit while performing it **loses the meter and doubles the
knockback**, so make room first.

### Falling off

Falling off the map costs 20 health. You drop back in, and can't be hit for 1.5 seconds.

### The last hit

The hit that ends a round knocks back much more than any other. Then the loser dumps core, in every round: right
on the floor or platform they land on, or, if the hit would carry them off the map anyway, far out in the void, and what comes
back up is the core dump. What the last one of a match leaves on the screen stays there, under the menu.

## The fighters

![Six moves: pogo, eraser, convergence, fire breath, a huge fist and tar](docs/skills.jpg)

**Heavy** fighters have a big, plain heavy attack; Gnu's and Konqi's have something extra. Everyone else has a **skill** on that button instead.

| Fighter | From | Class | Skill (heavy button) | Special | Ultimate |
|---|---|---|---|---|---|
| **Tux** | Linux | Rushdown | Pogo | Belly slide | Fork bomb or cat /dev/random |
| **Gnu** | GNU | Heavy | Interjection | Coreutils and friends | Copyleft or Emacs |
| **Konqi** | KDE | Heavy | Tail spin | Fire breath | Popups or KWallet |
| **Kiki** | Krita | Zoner | Brush stroke | Wet paint | Cut or Onion skin |
| **Suzanne** | Blender | Builder | Primitive | Default cube | Primitives or Rigid body |
| **Wilber** | GIMP | Trickster | Clone stamp | Undo | Spill or Color to alpha |
| **Xue** | Xfce | Assassin | Slip through | Lightweight | Shadow or TTY3 |
| **Puffy** | OpenBSD | Heavy | ssh | Puff up | pledge() or Hackathon |
| **eMule** | eMule | Heavy | High ID | Open file | Peer to peer or Shared folder |
| **Pidgin** | Pidgin | Ranged | Flap | Smileys | Unread messages or Group chat |
| **Larry** | Gentoo | Paper | Paper plane | emerge | USE flags |
| **Yumi** | UBports (Ubuntu Touch) | Convergent | Edge swipe | Convergence | OTA update |
| **Ferris** | Rust | Borrower | *none:* .unwrap() | Borrow | Rewrite it in Rust |
| **Geeko** | openSUSE | Sticker | zypper in | Sticker | Tumbleweed |

### Tux: Rushdown

- **Signals.** Light three times: `SIGTERM`, `SIGSTOP`, which holds the foe a bit longer, and `SIGKILL`, which launches. As
  on Linux nothing can catch a SIGKILL: it can be blocked, but not parried.
- **Pogo.** A small Tux appears under his feet. He bounces up on it as high as he jumps, steered with the stick, and comes
  straight down, while it runs along below. After a
  hit he bounces off, just as high, and can go again: by landing on their head, by pressing heavy, or by
  just holding it, which goes on until it is let go. The third time before landing is a belly flop. In the air he goes down at once.
- **Belly slide.** Slides across the stage, low enough to pass under projectiles, and pops the foe up. Holding the button
  lowers his nice value, down to -20 after a second: up to 48% faster, and 17 instead of 11 damage. Jump gets out of the
  slide with most of its speed.
- Two ultimates, chosen on the select screen with up and down:
  - **Fork bomb.** `:(){ :|:& };:` For up to 10 seconds a small Tux does what he does, a moment later, for 2 damage a hit.
    Every hit Tux lands himself doubles them: 2, 4, 8. Then, or when the time is over, the OOM killer aims at them for most of a
    second. One after the other they jump at the foe and blow up on contact, 5 damage each, less in a combo. Each can be
    dodged, blocked or parried.
  - **cat /dev/random.** Five characters that never stop changing circle Tux wherever he goes. Each press of special
    shoots one: it goes straight up, locks on for 0.4 seconds, then dives at the foe, fast and homing, for 7 damage. Getting hit
    loses those still circling. A parry doesn't destroy one: it changes sides and flies straight back, 8% faster (up to
    1.4 times the speed) and 3 damage stronger, without a limit. That can be parried too, and so
    on. Each needs its own press of block; holding it only blocks. From the third parry on it burns, just for show.
- **Kernel panic.** He is init, process 1. Knocked out, he falls over, and the kernel with him.

### Gnu: Heavy

- **A pipe.** Light three times: `grep` finds the foe and pulls them in, `| sed 's/you/me/'` trades places with them, and
  `| awk` throws them away. With his back to the edge, the foe is the one who ends up there.
- **Interjection.** His headbutt goes on through one hit: it hurts him, but does not stop him. A second hit does, and so
  does a parry. If it interrupts an attack or an ultimate it does 20 damage instead of 14.
- **Coreutils and friends.** Lobs 8 small GNU programs, such as `gcc`, `bash` and `emacs`. If Gnu gets hit, the rest
  are lost. Those that miss stay on the floor for 10 seconds. Special again is `tar -c *`: they all fly back to him, through
  the foe if they are in between, for 3 damage each. Each can be parried, and blocked by whoever faces them.
- Two ultimates, chosen on the select screen with up and down:
  - **Copyleft.** Meditates, glowing, and a huge GPL logo appears over the foe. Steer it with either stick or the movement
    keys. Light lets it fall, for 30 damage; after 2 seconds it falls by itself. If Gnu is hit, it falls right where it is.
    Whoever it hits is a derivative work: for 8 seconds Gnu's special is theirs, whatever it is.
  - **Emacs.** Hammers on his laptop until a macro shows up: one random button. Press it within a second and the foe's config is
    edited. For 5 seconds they walk backwards, up is down, and every attack button, jump and dash does what another one
    should. Only block still works. The wrong button, or none, wastes the meter. The foe can parry the edit.
- **Plain text.** Knocked out, he is turned into ASCII art, line by line, and then the characters fall down in a heap.

### Konqi: Heavy

- **Effects of KWin.** Light three times: `Wobbly windows` makes the foe wobble and holds them a bit longer, `Magic lamp`
  sucks them down like a minimized window, and `Fall apart` sends them flying in pieces of windows.
- **Tail spin.** Hits on both sides. Shots that reach him while he spins go back to whoever fired them: Gnu's
  programs, Kiki's paint, Pidgin's messages, Tux's characters and Larry's packages.
- **Fire breath.** Aim it up or down with the stick, and hold the button to go on. After a second it turns to blue plasma, with
  7 instead of 3 damage a hit and more reach. After two he overheats and stands there coughing for most of a second. His
  belly shows how hot it is, and flickers just before.
- Two ultimates, chosen on the select screen with up and down:
  - **Popups.** Three windows open over the foe, who can do nothing until all are closed: one press of light each.
    After 5 seconds they start closing by themselves.
  - **KWallet.** Locks the heavy and special of the foe, and their ultimate, for 6 seconds. Pressing one of them asks for the
    password: one random button, three times. That unlocks everything, and the move comes out by itself. A wrong button
    starts again. Meanwhile they can still walk; block or a hit closes the window. Light, jump and block are never locked.
- **Crash.** He is not knocked away. When he loses a round he falls apart into zeros and ones, and DrKonqi opens. In
  Larry's paper world he ends like everybody else there.

### Kiki: Zoner

- **A painting.** Light three times: `Sketch`, `Line art`, which draws an outline around the foe and holds them a bit longer,
  and `Fill`, which covers them in one color and sends them away.
- **Brush stroke.** Aimed in any direction. The stroke stays in the air for almost 2 seconds, hurts once, and wipes
  out any projectile that touches it. Two at most. Flat ones stay for almost 3 seconds, and she can stand on them; the foe falls
  through. After 1.6 seconds they are dry and only good for standing. In the air a flat one appears right below her feet, once before she stands on real ground again.
- **500 px.** Close to the foe, heavy swings a huge brush: 10 damage and a strong push. Up is a launcher and down a sweep there,
  like for the others. With the stick away from the foe she paints a stroke.
- **Wet paint.** Thrown paint that leaves a puddle for 5 seconds. Red burns, 3 damage a second, but never kills. Blue slows. In yellow
  nobody can jump. They come in this order, and her brush shows the next one. Two puddles can lie there at once; where they
  overlap they mix, and both work.
- Two ultimates, chosen on the select screen with up and down:
  - **Cut.** Steer a line that never stops moving. When it ends, everyone on it is cut for 24. It can't be blocked.
    Press an attack button to end it early.
  - **Onion skin.** For 6 seconds a see-through ghost of her does everything again, half a second later: walking, hits, strokes
    and paint, for half the damage. It ends early when she is hit.

### Suzanne: Builder

- **Modeling.** Light three times: `Extrude`, a block out of her fist, `Loop cut`, which holds the foe a bit longer, and
  `Boolean`, which cuts a cube out of them and sends them up and away.
- **Primitive.** Places a floating shape, two at most. Any hit sends it flying, up with a launcher and down from the air. The foe
  can hit it too, and can hit it back. They come in this order: a ball that bounces (9 damage), a cube that is slow and hits hard (14),
  and a cone that is fast and goes straight (8).
- **S 3 Enter.** Close to the foe, or with a shape right in front of her, heavy is a huge fist: 12 damage. Up is a launcher and down a
  sweep there. With the stick away from the foe she places a shape.
- **Default cube.** A cube rises under the foe after half a second. An outline shows where. It stays for 5 seconds as a block that
  anyone can stand on. It stops the shots of the foe, and being thrown against it hurts. Special again deletes it: it bursts and hits
  whoever is close for 9.
- Two ultimates, chosen on the select screen with up and down:
  - **Primitives.** Three random shapes bounce around the map and hurt the foe on contact.
  - **Rigid body.** For 7 seconds the foe is a physics object. Every hit lifts them, and they bounce off the floor up to three times
    before they stand again, 2 damage each. Waiting shapes throw them on.
- **Crash.** Once she is knocked out, her textures are missing.

### Wilber: Trickster

- **Filters.** Light three times: `Gaussian Blur`, `Smudge`, which pulls the foe closer, and `Invert`, which sends them away as a
  negative.
- **Eraser.** Close to the foe, heavy is a huge eraser: 13 damage. Up is a launcher and down a sweep there.
- **Clone stamp.** Heavy from afar, or with the stick away from the foe. Leaves a clone, for up to 8 seconds. Press again to swap
  places with it; the clone strikes whoever is next to where Wilber just was.
- **Undo.** Goes back 2.5 seconds: old position, and up to 25 lost health. Special again within 3 seconds is a redo: back to where he
  came from, with a hit for 8.
- Two ultimates, chosen on the select screen with up and down:
  - **Spill.** A huge bucket flies over the foe, tips and pours for a second. Whoever stands below takes 8 damage and more for staying,
    and has paint running down their view for 4 seconds. It spreads on the floor and slows. The CPU plays worse with it too.
  - **Color to alpha.** For 6 seconds Wilber is invisible. Only his shadow stays, and every hit he lands or takes shows him as a
    checkerboard for a moment. His clone stays visible. Someone playing alone on their screen still sees themselves, half see-through.
    The CPU goes for his clone, or for where it last saw him.
- **Crash.** Knocked out, he stands still, a selection is drawn around him, and that part of the picture is gone.

### Xue: Assassin

- **Window buttons.** Light three times: `Minimize`, `Shade` and `Close`.
- **Hits from behind** do 35% more. The price: Xue takes 15% more damage and is knocked back further.
- **Focus stolen.** Whoever Xue gets behind of, with a dash or a blink, does not turn around on their own for over half a second. They
  have to walk towards Xue to do it. Whoever is already blocking still blocks a quick blink, but not one from waiting.
- **xkill.** Close to the foe, heavy swings a huge mouse pointer: 10 damage. It works without a direction, or with one that has been
  held for a moment.
- **Slip through.** Flick and heavy: a dash in any direction, through the foe, for a little damage. Once before landing; a hit gives
  it back.
- **Lightweight.** Blinks behind the foe and strikes. Held, Xue waits there unseen for up to a second. The foe can still turn around by walking that way.
- Two ultimates, chosen on the select screen with up and down:
  - **Shadow.** Vanishes and strikes 4 times: left, right or from above. A shadow shows the side first. Block and
    hold that direction to stop a strike; a parry ends it all.
  - **TTY3.** Mash light 3 times to jump into the terminal behind the stage while it boots. Walk around in there, out
    of reach, and heal up to 12. At the login prompt Xue leaps out right there, hitting whoever stands in the way.

- **Crash.** Once Xue is knocked out, Xfce asks whether to terminate a window that is not responding.

### Puffy: Heavy

- Knocked back 20% less than others.
- **W^X.** Light three times: both fins, then the teeth.
- **doas.** Close to the foe, heavy is a belly slam for 13.
- **ssh.** From further away, or with the stick away from the foe, heavy is a tunnel: Puffy cannot be hit below the floor, and
  comes up under the foe. The bump stops for a moment before that.
- **Puff up.** Held, Puffy grows into a ball of spikes. Let go, it bounces around, steered with the stick; a bigger one goes on
  longer and hits harder. Whoever hits the ball up close hurts themselves. Afterwards Puffy is out of breath.
- Two ultimates, chosen on the select screen with up and down:
  - **pledge().** For 5 seconds the foe may only walk, block and use light attacks. Anything else is a violation and
    hurts for 9. It ends after 3 of them. In the air everything is allowed.
  - **Hackathon.** Seven rows of small Puffys swim across the map, two from each side in turn, while Puffy fights on. Jump over
    the low rows and stay down for the high ones. Each row hits once, for 7, and can be blocked and parried.
- **Crash.** Once Puffy is knocked out, all the air goes out, and OpenBSD's kernel debugger is left.

### eMule: Heavy

- **Parts.** Every hit gets him one of the 9 parts of a file, shown over his head. A combo that starts on him loses one.
- **QR: 2947.** Light three times: the head, a hoof, then both.
- **Donkey kick.** Close to the foe, heavy is a kick with both hind legs for 15, and the foe flies.
- **High ID.** From further away heavy is a gallop at the foe. One hit does not stop it, and it ends at the edge of a floor.
- **Open file.** The special opens what is there, and the parts are gone:

  | Parts | File | What it does | Damage |
  |---|---|---|---|
  | 0 | `untitled.part` | Flies straight | 3 |
  | 1 | `readme.txt` | Flies straight | 5 |
  | 2 | `cat.gif` | Hops along the floor | 8 |
  | 3 | `song.mp3` | Goes up and down, and a little after the foe | 9 |
  | 4 | `photos.zip` | Unzips into 3 pictures where it lands | 5 each |
  | 5 | `setup.exe` | Lies there for 10 seconds. It is a virus | 15 |
  | 6 | `movie.avi` | A reel that rolls | 14 |
  | 7 | `fonts.rar` | Unpacks 5 letters | 6 each |
  | 8 | `all_seasons.mkv` | A bigger reel | 19 |
  | 9 | `gentoo.iso` | A huge disc falls on the foe | 27 |

- Two ultimates, chosen on the select screen with up and down:
  - **Peer to peer.** Six peers run in from both sides of the floor the foe is on, each with a part. Those who get through build a
    file over the foe, and it falls: 7 damage and 3 more for every part. Block the peers, jump over them or hit them.
  - **Shared folder.** Throws a folder. If it hits, the foe loses half of what eMule loses for 8 seconds. It never kills, and it
    can be parried.
- **99.8%.** Knocked out, he falls apart into the parts of a file, and the last one never arrives.

### Pidgin: Ranged

- **hi, you there?, HELLO???** Light attacks are shots, on the ground and in the air, and the third one is bigger and hits harder.
  Right in front of the foe they are a chain with the wings. Pidgin falls slowly, but takes 25% more damage.
- **Attention!** Close to the foe, heavy is a nudge with everything Pidgin has: 12 damage, and the foe shakes like a window.
- **Flap.** From further away, or with the stick away or up, heavy flies in any direction, 3 times before landing.
- **Smileys.** The stick chooses:
  - None: three `:)` chase the foe, who can hit them away.
  - Up: a `:'(` floats over the foe and cries. Whoever stands below is slow and loses a little health.
  - Down: a `>:(` waits on the floor. The longer, the angrier: 8 to 18 damage.
- Two ultimates, chosen on the select screen with up and down:
  - **Unread messages.** Eight chat windows open around the foe, then fly in one by one. A hit closes them before that.
  - **Group chat.** For 8 seconds a flower throws petals, a butterfly dives, somebody runs to and fro and a # falls from above,
    while Pidgin fights on. Each of them leaves after one hit.
- **Signed off.** Knocked out, Pidgin turns gray, and in the buddy list everybody goes offline.

### Larry: Paper

The only flat one: the official drawing of Larry the Cow, cut out and moved like a puppet. He turns edge-on to block, crumples
when hit, comes down slowly and gets knocked further than most.

- **Light attack.** A headbutt.
- **Paper plane.** Folds himself up, takes off and turns towards the foe. Hold the right stick to steer him yourself; on the
  keyboard, up and down together with left and right. Once before landing.
- **emerge.** Hold the button to compile, let go to throw. The longer it builds, the bigger the package and the damage: nano (4),
  git (6), python (9), gcc (13), firefox (17) and, after 2.2 seconds, qtwebengine (22). It comes down where the foe is.
  A hit fails the build. A parry sends the package back, a bit faster and for 3 more damage each time, as `-r1`, `-r2` and so on:
  package tennis.
- **USE flags.** One random flag for 5 seconds. 1 time in 6 it is a minus, which does the opposite.

| Flag | + | - |
|---|---|---|
| `lto` | 60% faster | 40% slower |
| `hardened` | Takes 60% less damage | Takes 50% more |
| `avx2` | Does 60% more damage | Does 40% less |
| `threads` | Compiles 5 times as fast, with a shorter cooldown | Half as fast, with a longer one |

### Yumi: Convergent

Flat like Larry, but not paper: the official drawing as clean shapes, and a face that is a display and shows what Yumi does.

- **tap, swipe, long press.** A chain of three light attacks. The last one takes longer, and launches.
- **Phone.** Close to the foe, without a direction, heavy is a phone as big as Yumi: 13 damage.
- **Edge swipe.** Otherwise heavy slides over the ground, drags the foe along and throws them at the end. Stops at edges.
- **Convergence.** Changes between phone and desktop. A desktop is 35% bigger, hits for 30% more, takes 15% less and is hard to
  push, but it walks slower, its attacks take a bit longer, and it is easier to hit. Growing pushes away whoever is close,
  shrinking dodges.
- **OTA update.** Downloads while the fight goes on, for about 6 seconds. Every hit Yumi takes sets it back, and can stop it;
  every hit Yumi lands speeds it up. At 100% Yumi reboots: 12 damage to whoever is close, 15 health, and 8 seconds of 25% more
  damage and 20% more speed.
- **Bricked.** Knocked out, Yumi tries to boot, and then there is only a brick.

### Geeko: Sticker

- **Light:** three licks: `zypper ref`, `zypper up`, `zypper dup`. The last one throws the foe up.
- **Heavy, zypper in:** the tongue grabs the foe from almost 5 metres away and pulls them in, with time for a follow-up. Up close it is a swing of the tail, `zypper rm`.
- **Special, Sticker:** he leaps and sticks to the foe for up to 3.5 seconds and slows them down. Light licks (which never knocks out), heavy kicks off, jump lets go. 8 button presses peel him off, and that leaves him open. Can be blocked.
- **Ultimate, Tumbleweed:** a tumbleweed rolls over the map three times and is bigger each time. It can be jumped over, blocked and parried, and he fights on meanwhile.
- The print is scraped off as his health goes down. Knocked out, he peels off and curls up.

### Ferris: Borrower

A crab, so he walks sideways.

- **let, let mut, match.** A chain of three light attacks: one claw, the other one, and both.
- **.unwrap()** The hardest heavy attack there is, with a claw bigger than himself: 17 damage. But if there is nobody in it, it was
  `None`, and he panics for three quarters of a second. A blocked one is fine.
- **Borrow.** Hits for 3 and takes the foe's last light, heavy or special out of their hands: they can't use it for 8 seconds. Press
  special again to use it yourself, once, and it goes back. So: keep it from them, or use it?
- **Rewrite it in Rust.** The foe becomes a small crab for 5 seconds: slower, easier to hurt, and with `#![forbid(unsafe_code)]`. It
  can walk, jump, dash, block, and pinch for 2 damage. Can be parried.
- **thread 'main' panicked.** Knocked out, he runs around with both claws up and ends on his back.

![Four ultimates: Hackathon, Group chat, Fork bomb and Spill](docs/ultimates.jpg)

## Frame data

The game runs at 60 frames per second. **Startup** is the wait before a move can hit, **active** how long it can, and
**recovery** the wait after that.

| Fighter | Speed | Jump | Light | Skill or heavy | Special | Special cooldown |
|---|---|---|---|---|---|---|
| Tux | 5.6 | 11.5 | 5, 4 and 8 dmg, 5 startup | 10 dmg, the third 13, 20 startup, 5 in the air | 11 to 17 dmg, 11 startup and the hold | 1.25 s |
| Gnu | 5.2 | 11.4 | 5, 4 and 8 dmg, 6 startup | 14 dmg, 20 against an attack, 13 startup | 8 × 2 dmg, 12 startup; tar 3 each, 8 startup | 2.5 s |
| Konqi | 5.0 | 11.2 | 5, 4 and 8 dmg, 6 startup | 13 dmg, 13 startup | 3 dmg per hit, plasma 7, 16 startup | 2.5 s |
| Kiki | 6.0 | 12.0 | 4, 2 and 6 dmg, 5 startup | 8 dmg, 10 startup | 5 dmg, 13 startup | 3.2 s |
| Suzanne | 5.4 | 12.2 | 4, 3 and 7 dmg, 5 startup | 6 dmg, 9 startup; the shape 8 to 14 | 12 dmg, 14 startup | 2.2 s |
| Wilber | 5.4 | 11.5 | 5, 3 and 7 dmg, 5 startup | 11 dmg, 8 startup | heals, 12 startup | 6 s |
| Xue | 6.8 | 12.4 | 4, 2 and 4 dmg, 5 startup | 5 dmg, 5 startup | 8 dmg, 13 startup | 2.2 s |
| Puffy | 4.9 | 11.8 | 5, 3 and 6 dmg, 5 startup | 13 dmg, 13 startup | 8 to 11 dmg, 10 startup | 2.5 s |
| eMule | 5.5 | 11.4 | 5 dmg, 5 startup | 15 dmg, 14 startup | 3 to 27 dmg, 12 startup | 0.8 s |
| Pidgin | 5.6 | 10.4 | 3 dmg, 7 startup, a shot | no damage, 3 startup | 3 × 4 dmg, 13 startup | 3.8 s |
| Larry | 5.5 | 11.0 | 5 dmg, 6 startup | 9 dmg, 9 startup | 4 to 22 dmg, 10 startup and the build | 1.8 s |
| Yumi | 6.0 | 11.6 | 3, 4 and 8 dmg, 4 startup | 9 dmg, 9 startup; the phone 13, 13 startup | 6 dmg when growing, 9 startup | 1.7 s |
| Ferris | 5.8 | 11.6 | 4, 4 and 8 dmg, 5 startup | 17 dmg, 14 startup, panics if it misses | 3 dmg, 10 startup, then what he borrowed | 2.5 s |
| Geeko | 5.8 | 11.8 | 4, 3 and 8 dmg, 4 startup | tongue 5 dmg, tail 13 dmg, 13 startup | 3 dmg, 9 startup, then 2 per lick, 8 for the kick | 3.3 s |

A plain light is active for 3 frames and recovers in 10; a plain heavy for 4 and in 20.

These moves are shared. Their damage comes from the fighter's `heavy` entry in `scripts/roster.gd`, which skill users
have as well:

| Move | Startup | Active | Recovery | Damage | Who |
|---|---|---|---|---|---|
| Launcher (up + heavy) | 9 | 5 | 24 | heavy − 4 | Heavies, Tux, Suzanne, Wilber, Larry |
| Sweep (down + heavy) | 8 | 4 | 20 | heavy − 5 | Heavies, Tux, Suzanne, Wilber, Larry |
| Air light | 4 | 12 | 8 | as light | Everyone but Pidgin, who shoots |
| Air heavy | 9 | 10 | 14 | heavy − 3 | Heavies; Tux, Xue, Pidgin and Larry once their skill is used up |

Xue and Pidgin have no launcher or sweep, because their skill uses the stick to aim. Kiki only has them close to the foe.

## The maps

![Six maps: Kernel panic, Git merge, Dependency hell, Screensaver, Pipeline and Portage](docs/maps.jpg)

| Map | Layout | What happens |
|---|---|---|
| **Gray** | One flat island | Nothing. Just the fight |
| **Portage** | One flat island, with an endless build log behind it | Packages are announced and build for a while. Then they drop in as a block to stand on (12 damage to whoever is under it) or, 1 time in 4, blow up (14) |
| **Kernel panic** | An island with three thin floors above | Every 15 to 25 seconds the kernel dies. After 2 seconds of warnings, everyone touching any floor takes 14. Be in the air |
| **Git merge** | Two halves, `main` and a feature branch, with `HEAD` above | The branches drift apart, then slam together. Whoever is on the seam is a merge conflict: 14 damage |
| **Dependency hell** | Six packages that hold each other up | Damage dealt to someone standing on a package wears it down, and now and then one is yanked. When it breaks, everything that depends on it falls too. It is installed again after 8 seconds |
| **Screensaver** | A pit between two steps | A bouncing logo does 10 damage on touch. If it goes exactly into a corner, both ultimates are ready |
| **GRUB** | An island with three boot entries above, each one another map | Every hit moves the highlight. After 8 seconds the highlighted map boots under everyone's feet and runs for 24 seconds, gimmick and music included. Then it reboots into the menu. The background is a real GRUB screen, with its texts and font |
| **Pipeline** | Three conveyor belts, `cat`, `grep` and `sort`, each lower than the last | Carries everyone towards `/dev/null`. Now and then the pipe runs backwards. The belts blink first |

**Thin floors** can be jumped onto from below, and dropped through with down + jump.

## Game modes

- **Fight the CPU.** Easy, Normal or Hard. The levels differ in how quickly the CPU decides and how often it blocks,
  parries, evades and follows up. It plays by the same rules and uses each fighter's class.
- **Arcade.** Everyone else in a row, on random maps. The CPU starts one level below the one you picked and gets
  harder every 3 wins. Losing lets you try the same fight again.
- **Two players.** Two gamepads, a gamepad and the keyboard, or both on the keyboard.
- **Tutorial.** Twelve short lessons as Gnu, from walking to parry tennis. Steps can be skipped in the pause menu.
- **Play online.** Host a lobby, or pick one from the list. The host chooses the [settings](#lobbies) and can
  warm up until someone joins. Everyone plays with the player 1 controls. See [Online play](#online-play).
- **Training.** No time limit, both fighters heal, short cooldowns and a meter that fills by itself. Pause to choose
  what the dummy does.

**The View button** of a gamepad (the small one on the left, or -) fills all your bars but the health in training and gives you sudo.
If Wilber has cleared all he can, it brings the map back too. Pressed twice in a row it knocks you out on the spot.

**The training dummy** has three settings, which can be combined:

| Setting | Choices |
|---|---|
| Dummy | Stands, walks, jumps, repeats its light attack, heavy attack (or skill), special or ultimate, or fights back like the CPU |
| Guard | Off, always blocks, blocks after the first hit, always parries, or random: nothing, a block or a parry for each attack |
| After a hit | Nothing, evades (its bar is always full), or hits back with a light as soon as it can, also after a block |

- *Blocks after first hit* shows whether a combo is real: whatever it blocks was escapable.
- *Always blocks* can still be guard broken. *Always parries* also returns the characters of `cat /dev/random`.
- It can't guard in the air or during its own attacks.

**The training dummy's colour** tells you about your combo:

| Colour | Meaning |
|---|---|
| Red | A true combo: it could do nothing since the first hit |
| Green | Escapable: it had at least one frame to act somewhere in between |

The colour goes away 0.75 seconds after the last stun. The evade is not counted, because a full bar gets out of anything.

**Sudo pickup** is off by default. When it is on, a `sudo` box drops in every 10 to 16 seconds. Whoever touches it is
root for 5 seconds: double damage.

Root also comes with its own ultimate, once per box and without needing the meter: press special while root.

| Fighter | As root |
|---|---|
| **Tux** | **rm -rf.** Pulses red for 5 seconds. If he lands a hit before he takes one, a random move of the foe is removed until the round ends: light, heavy or skill, special, ultimate, dash or block. Light and heavy never both go, however often he does it. A blocked hit does nothing, and a parry ends it |
| **Wilber** | **Clear selection.** Selects a random third of the map: left, middle or right. After 1.7 seconds it is cleared until the round ends. The next sudo clears another third. The last one always stays; with that, he has his usual ultimate. On Dependency hell and GRUB the middle always stays |
| **Gnu** | **shred.** Runs at the foe and grabs them, blocking or not. Three passes empty their evade, guard and meter. Can be parried |
| **Konqi** | **DrKonqi.** His next hit within 5 seconds crashes the foe. They are frozen for 2 seconds, until someone clicks *Restart Application*, or until they are hit. After that their special, evade and dash have to recover |
| **Kiki** | **Multibrush.** For 5 seconds every brush stroke and paint throw is copied 6 times in a circle around her |
| **Suzanne** | **G, R, S.** Grabs, rotates and scales the foe. Steer them anywhere for up to 1.3 seconds, any attack button lets go. They can still save themselves. Can be parried |
| **Puffy** | **pf: block all.** A firewall between the two splits the map for 6 seconds. Only Puffy and his attacks get through, both ways |
| **Xue** | **Roll up.** The foe is squashed flat for 4 seconds, and only able to walk and jump. Can be parried |
| **eMule** | **Queue rank.** For 5 seconds every button the foe presses, block too, waits a second before it does anything. Walking is not delayed. Can be parried |
| **Pidgin** | **Buddy pounce.** For 5 seconds, whenever the foe starts an attack or ultimate, Pidgin pounces on them before it lands. Don't attack, and nothing happens |
| **Larry** | **emerge -e @world.** After 1.5 seconds another random map takes over, all of it paper, until the round ends. The foe turns into a flat cardboard figure: falls slower and gets knocked further. Both are animated at 12 frames per second there, only for show, and all text is in a comic font. A K.O. there ends in one of 6 ways: torn, shredded, crumpled, burnt, folded into a plane or erased. None comes twice before all were there |
| **Yumi** | **fastboot flash.** Shoots a USB cable along the ground. Whoever it reaches is stuck in a bootloop: 3 times they are down for half a second, with a moment in between. Cannot be blocked, but jumped over and parried |
| **Ferris** | **unsafe.** For 6 seconds every hit is undefined behavior, one of five at random: triple damage, an empty meter, evade and guard for the foe, a second hit a moment later, the foe somewhere else on the map, or 5 damage to himself. And unwrapping nothing does not panic |
| **Geeko** | **snapper rollback.** Takes a snapshot of himself. After 6 seconds he is back at that place. If he would be knocked out before that, he goes back with 1 health instead. It does not heal |

## Online play

### Lobbies

*Host a lobby* first shows its settings. They are remembered, except for the code. The list shows the map and everything
that is not as usual.

| Setting | Choices (usual in bold) |
|---|---|
| Map | Any map, or a random one for every match |
| Rounds to win | 1, **2**, 3, 5 |
| Time | 30, 60, **99** seconds, no limit |
| Damage | 0.5x, **normal**, 1.5x, 2x |
| Sudo pickup | **Off**, on |
| Code | **None**, or up to 12 characters. Only people who know it can join. The list only shows that there is one |

**While you wait** you can train or fight the CPU. The lobby stays open behind it, and as soon as someone joins, you both
go to the fighter selection. A fight against the CPU already has the lobby's settings; training only its map.

### How it works

There is no game server. Lobbies are announced through two free public MQTT brokers, and the match itself runs directly
between the two players.

- **Only inputs are sent.** Both computers play the same match from the same seed. They compare notes twice a second, and
  the match stops if they ever differ.
- **Other versions.** The lobby screen says how many lobbies are on a newer or older version, and offers the update.
- **Input delay.** Your own buttons act a few frames later (2 to 12, depending on the connection), so that both sides see
  the same thing. A far-away opponent means more delay.
- **Addresses.** As in any direct connection, you and your opponent can see each other's IP address. The lobby list never
  contains it: it is only exchanged, encrypted, when someone joins.
- **Names.** Choose *Name* on the online screen, up to 16 characters. It is public while you host. Until then you get a
  random one.
- **Chat** works from choosing fighters until after the match. T opens it on a keyboard. Back on a gamepad opens a
  keyboard on the screen, and the real one works there too. Your fighter stands still while you type, unless you play
  with a gamepad and type on the keyboard. Messages go straight to the other player, encrypted, and are not stored.
- **Rather not?** *Others' names, chat: Off* replaces names with random ones and turns the chat off. There is no word filter.
- **Same version.** Only games with the same fighter data and network version see each other's lobbies. Raise `VERSION` in
  `scripts/net.gd` after changing rules anywhere other than `scripts/roster.gd`.

**It doesn't connect?** Some routers and mobile networks block direct connections. It can help if the host forwards UDP
port 47820 to their computer.

The brokers are meant for testing and promise nothing. Others can be set in `BROKERS` in `scripts/net.gd`.

## How the code works

The rules are kept apart from input and drawing. `Duel.tick(a, b)` moves the fight on by exactly one frame, given
one dictionary of commands per fighter:

```gdscript
duel.tick({"x": 1.0, "heavy": true}, {"block": true})
```

Players and the CPU all go through that one call. That makes it possible to play hundreds of rounds
without a window in seconds, and it means the CPU can't do anything a player couldn't.

```
Controls ──> command dictionaries ──> Duel.tick()
(pad, keys, CPU)                        ├─ Fighter.step()     movement, attacks, stuns
                                        ├─ things             projectiles, puddles, clones, logos
                                        ├─ Arena.tick()       the map's gimmick
                                        └─ resolve_hits()     hitboxes against hurtboxes
                                      Duel.present()          models, bars, labels
```

| File | What is in it |
|---|---|
| `scripts/roster.gd` | Every fighter's numbers and texts. **Start here to tune things** |
| `scripts/fighter.gd` | One fighter: movement, attack states, block, parry, evade, collisions |
| `scripts/duel.gd` | One match: rounds, hits, specials, things on the map, the combo judge |
| `scripts/skills.gd` | Class skills, Pidgin's shots, and what the CPU does with its class |
| `scripts/ultimates.gd` | One small class per ultimate |
| `scripts/dummy.gd` | What the training dummy does |
| `scripts/controls.gd` | Gamepad, keyboard and CPU, all turned into commands |
| `scripts/online.gd` | Online play: lobby screens, starting matches, rematches |
| `scripts/chat.gd`, `typing.gd` | The chat lines, and typing with a keyboard or gamepad |
| `scripts/net.gd`, `mqtt.gd` | The lobby list, and the direct connection between two players |
| `scripts/lockstep.gd` | Keeps both games the same by exchanging inputs |
| `scripts/exact.gd` | Sine and the like, with the same result on every system |
| `scripts/arena.gd` | The base map: floors, and every question about the ground |
| `scripts/maps.gd` | The list of maps |
| `scripts/emerge.gd`, `panic.gd`, `merge.gd`, `depends.gd`, `saver.gd`, `pipeline.gd`, `grub.gd` | The maps |
| `scripts/dr_konqi.gd` | KDE's crash window, for Konqi's root ultimate and his own end |
| `scripts/kdialog.gd` | His other windows: the popups and KWallet |
| `scripts/xfwm.gd` | Xfce's warning about Xue, and the panel |
| `scripts/touch.gd` | The buttons on a phone's screen, which pretend to be a gamepad |
| `scripts/files.gd` | What eMule downloads and opens, and his windows |
| `scripts/buddies.gd` | Pidgin's smileys, the group chat and the buddy list |
| `scripts/ascii.gd` | How Gnu ends: a picture of him as characters |
| `scripts/ddb.gd` | OpenBSD's kernel debugger, and what Puffy's pledge allows |
| `scripts/binary.gd` | The zeros and ones he falls apart into |
| `scripts/core_dump.gd` | What is left of whoever is knocked out |
| `scripts/rig.gd` | Poses, and how they are put on a skeleton |
| `scripts/paper.gd` | Larry: a drawing on anchors instead of a model, with his own poses |
| `scripts/yumi.gd` | Yumi: flat shapes instead of a model, the display, and the rules of Convergence and the update |
| `scripts/geeko.gd`, `art/sticker.gdshader` | Geeko: the logo as a sticker that bends, and how it is scraped off |
| `scripts/made.gd` | Loads homemade fighters |
| `scripts/prompt.gd` | The small terminal boxes over the fighters |
| `scripts/ferris.gd` | Ferris: his poses, borrowing, crabs, unsafe, and how he panics |
| `scripts/paper_end.gd`, `rubble.gd` | The endings of the paper world, and the blocks a package falls apart into |
| `scripts/updater.gd` | Looks for a newer release and installs it |
| `scripts/fx.gd` | Effects: flames, smoke, paint, bubbles, bars |
| `scripts/stage.gd`, `tty.gd`, `boot.gd` | The scene around a map, the log behind it, TTY3 |
| `scripts/overlay.gd`, `hud.gd`, `ui.gd` | Popups and paint, the bars, plain menu parts |
| `scripts/app.gd` | Menus, the camera, starting matches |
| `scripts/settings.gd`, `tutorial.gd` | The options that are kept, and the lessons |
| `scripts/sfx.gd` | Plays whatever sounds exist in `audio/`, and the songs in `music/` |
| `characters/` | Models, and `characters.json`, which names the bones used for each |

Some details worth knowing:

- **Randomness.** Anything that affects a fight must use the `rng` of the duel, the map or the fighter, and nothing that is
  only for show may use those. Otherwise two online games drift apart. For the same reason, use `Exact` instead of
  `sin`, `cos`, `pow`, `rotated` or `angle` there.
- **Poses.** A pose is a set of directions, such as "right upper arm forward". `rig.gd` turns bones that way and
  blends from one pose to the next. That's how ten unrelated skeletons share all their moves.
- **Moves** are dictionaries: `startup`, `active`, `recovery`, `damage`, `stun`, `push` and a hit `box`. Extra keys
  add behaviour; the comments at the top of `roster.gd` explain most of them.
- **Floors belong to the map.** Everything asks the arena for ground, so floors can move, break and come back.

## Changing the game

### Tuning a fighter

Edit the entry in `scripts/roster.gd`. Times are in frames, distances in metres.

### Adding a map

1. Make a script that extends `Arena`. The smallest useful one:

   ```gdscript
   class_name Stairs
   extends Arena

   func build() -> void:
       add_floor("land", -5.0, 0.0, 0.0)
       add_floor("land", 0.0, 5.0, 1.0)
       add_floor("thin", -1.5, 1.5, 3.0, 0.3, 3.0)

   func tick(duel) -> void:
       pass   # the gimmick, 60 times a second
   ```

2. Add its name to `NAMES` and a line to `make()` in `scripts/maps.gd`.
3. Override `danger()` and `jump_now()` if the CPU should know what to avoid.

Floor kinds: `land` has solid sides, `block` stands on something else, `thin` can be passed from below.

### Adding a fighter

1. Put the model in `characters/` as `ID.glb`, with a skeleton and without animations.
2. Describe it in `characters/characters.json`: which bones are the body, head, arms and legs.
3. Add an entry to `DATA` and the ID to `ORDER` in `scripts/roster.gd`.
4. Add the ultimate to `scripts/ultimates.gd`. A new skill goes into `scripts/skills.gd`.
5. Tell the CPU when to use the special, in `wants_special()` in `scripts/controls.gd`.
6. Copy the license notice to `licenses/` and add a line to `CREDITS.md`.

A flat fighter like Larry needs pictures instead of a model, and `"paper": true` with anchors and layers in
`characters.json`; see `scripts/paper.gd`.

The select screen puts the cards in rows by itself: up to 24 fit in two (`CARD_ROWS` in `scripts/app.gd`).

### Homemade fighters

A fighter can also be a folder with a `fighter.json`, and a `model.glb` if it does not use the model of one of the others.
The game reads them when it starts, see `scripts/made.gd`: from `fighters/` in its user folder (on Linux
`~/.local/share/godot/app_userdata/Kernel Clash/fighters/`), and from `characters/made/` for those that come with the game
(there the model is called `model.bin`). They are put together from moves, skills, specials and ultimates of the others.
Those in the user folder can't be picked online, because the other player does not have them.
`-- --try ID` starts the game in training with that fighter.

### Adding sounds

Put a `.wav` with the right name in `audio/` and it plays. The names are the ones passed to `sound.emit()` and
`cue.emit()`.

### Changing the music

Songs are `.ogg` files in `music/`. `SONGS` in `scripts/maps.gd` says which map plays which, and `SONGS` in `scripts/sfx.gd`
how loud each is. Only use songs whose license allows it, and add them to `CREDITS.md`.

## Known gaps

- Balance is a first guess, based mostly on the CPU playing itself.
- The Windows build was only tried with Proton, and it is not signed.
- The Android version was only tried in an emulator, and the BSD one with the same version of Godot on Linux.
- Only the Portage explosion has a sound effect.
- Online play has no rollback, so distance is felt as input delay, and no relay for networks that block direct
  connections.

## Credits and licenses

The characters are existing free-software mascots, using openly licensed models from SuperTuxKart. This project is
not affiliated with SuperTuxKart or with the projects the mascots belong to.

- The songs are CC0, except the Free Software Song by Jono Bacon, which is CC BY-SA 2.0.
- [`CREDITS.md`](CREDITS.md) lists every song, and every model's authors and license. The models are mostly CC BY-SA 3.0,
  with one GPL and one public domain.
- [`licenses/`](licenses) holds the full original notices.
- **The code** is free software: Copyright (C) 2026 meowinknight, under the [GNU General Public License, version 3](LICENSE).
  You may use, study, change and share it. If you share it, changed or not, pass on the source code under the same license.
  It comes without any warranty.
- **The characters, art and music** keep their own licenses, listed in `CREDITS.md`. The GPL for the code does not change them.
