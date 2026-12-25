# Workshop for Rise of Gun

Workshop adds an **F8 menu** to Rise of Gun on Steam for Linux with Proton. Adjust your shop and character, spawn items, unlock blueprints, speed up production, fly through the map, and find missing collectibles and cassettes.

**Supported game version** · Rise of Gun 6.5.2 · Steam build `22114294` · Unreal Engine 4.27

[Download the latest release](https://github.com/RizkyChandra/ModRiseOfGun/releases/latest) · [Installation](#installation) · [Item catalog](ITEM.md) · [Backups and recovery](#backups-and-recovery)

![Workshop wallet controls in Rise of Gun](screenshots/wallet.jpg)

## Installation

You need Python 3.11 or newer and Proton Experimental. Run the game once through Steam so Proton creates a profile, then close the game. Keep a separate copy of any saves you want to preserve.

**Upgrading from an earlier package with different module names?** Close the game and run `python3 mod.py remove` from the old folder first. Keep its `backups/` directory. Extract the new package into a separate folder.

1. Download the Workshop ZIP from [Releases](https://github.com/RizkyChandra/ModRiseOfGun/releases/latest) and extract it. To verify the download, put `SHA256SUMS` next to the ZIP and run `sha256sum -c SHA256SUMS` before extraction.
2. Open a terminal in the folder containing `mod.py` and run the following commands.

   ```bash
   python3 mod.py install
   python3 mod.py status
   ```

3. Launch Rise of Gun, load a save, and wait until you can move. Close any inventory, dialogue, or pause screens, then press **F8**.

You can also install directly from Git.

```bash
git clone https://github.com/RizkyChandra/ModRiseOfGun.git
cd ModRiseOfGun
python3 mod.py install
python3 mod.py status
```

The installer looks for Steam under `~/.local/share/Steam/steamapps`. For a custom location, supply `--game` with the folder containing `RiseOfGun.exe` and `--saved` with the game's `Saved` folder in its Proton prefix. Use the same paths for status, install, and removal.

## Menu controls

Opening Workshop pauses the game and shows the cursor. Click a tab, then click a value or type a number without thousands separators. For example, type `25000` and press **Enter** to set money to 25,000. The bottom line shows the valid range and step. The **−** and **+** buttons apply changes immediately.

| Control | Action |
| --- | --- |
| F8 or the × button | Close the menu and resume play |
| Page Up / Page Down | Previous or next tab |
| Tab | Next tab |
| ↑ / ↓ | Select a row |
| ← / → | Change a value, cycle choices, or set a switch |
| Enter | Edit, apply, toggle, or run the selected action |
| Backspace | Delete the last character |
| Esc | Cancel an edit or close the menu if no edit is active |
| F5 after closing Workshop | Save progress |

**Applied changes can be saved automatically.** Removing the mod leaves saved progress intact. Locks and special movement modes start off when you load a slot. The game can recalculate some limits when perks change.

## Character and shop

| Tab | Controls |
| --- | --- |
| [Wallet](screenshots/wallet.jpg) | Set money from 0 to 99,999,999, scrap from 0 to 999,999, and candy from 0 to 99,999. Add 10,000 money or prevent balances from decreasing. |
| [Vitals](screenshots/vitals.jpg) | Change energy and fullness from 1 to their current limits. Set each limit from 100 to 500, refill both, or keep either full. Editing a value releases its lock. |
| [Level & perks](screenshots/level.jpg) | Gain a level through the XP system, edit current XP, set up to 999 perk spins or 99 rerolls, or stop one XP short of the next level. Workshop caps level increases at 100. Use spins in the game's perk menu. |
| [Tools](screenshots/tools.jpg) | Set drill, grinder, wrench, and brush counts from 1 to 99 and durability from 1 to 100%. Keep owned tools at full durability. |
| [Movement](screenshots/movement.jpg) | Walk speed 150–550, sprint speed 600–1,500, jump strength 300–850, interaction and item drop ranges 150–500. Reset defaults also ends Noclip. |
| [Shop & time](screenshots/shop.jpg) | Reputation 0–100%, day and night length 5–120 minutes, freeze clock, and game speed 50–200%. Clearing the cleanliness penalty leaves physical trash in place. Reset defaults restores clock progression, durations, and game speed. |

**Top up & lock** raises balances to at least 999,999 money, 9,999 scrap, and 999 candy. Higher balances stay intact. The lock checks for decreases about every 0.1 seconds, so balances may dip briefly. Transactions within one interval count as a net change. The game still checks affordability.

Movement and clock overrides apply to the current session. Workshop does not lower levels, skip days, or edit quest flags. Disable the relevant locks if a quest requires hunger or time to pass.

## Spawn Item

Open **F8 → Spawn Item** or press **Page Up** three times from Wallet. The [171-item catalog](ITEM.md) contains 163 weapon parts, six ammo types, a Water Bottle, and a Food Box.

![Item search and filters](screenshots/spawn.jpg)

1. Search by partial name, code, or numeric game ID. Try `Red Dot`, `P01`, or `61`. Results update as you type. Click the field and start typing to replace the previous search. **Esc** cancels the edit.
2. Filter by **Category** and **Rarity**. Use the result arrows to cycle through matches. Multiple items may share a numeric ID. Use a code to select one directly.
3. Set **Destination** and **Quantity**, then click **Spawn**. **Reset** clears the query and filters.
4. Close Workshop with **F8** and press **F5** if you want to save.

| Destination | Supported items | Quantity per click |
| --- | --- | --- |
| Box | Parts, even with locked blueprints | 1–99 |
| In front | Any item in the catalog | 1–6 |

**Water Bottle and Food Box** are available through **Supplies** at the bottom. Use the result arrows to choose **Water Bottle** (`S01`) or **Food Box** (`S02`). You can also search for `water`, `drinking water`, `food`, or `box food`. Supply names and codes clear conflicting filters.

Ammo and supplies always spawn **In front** and have no rarity. Workshop remembers your destination preference for parts. Face clear, level ground and look down after closing the menu. Press **E** to pick up an item. If placement is blocked, turn toward open ground or request fewer items.

## Parts and blueprints

**[Parts → Add All Parts](screenshots/parts.jpg)** adds one of every part to the Box, including parts you already own. Use the category buttons for smaller batches. The left counter shows your current stock. The button shows how many items it will add. Repeating the action adds another set. Blueprint progress, money, scrap, and XP stay unchanged.

**[Blueprints → Unlock All Blueprints](screenshots/blueprints.jpg)** unlocks all 163 recipes. From Wallet, press **Page Up**, then **Enter**. Use **Unlock group** for a single category. Counts show unlocked recipes out of the total. Repeating the action at 163 / 163 creates no duplicates.

Wait for active research to finish. Complete any quests that require finding or buying blueprints before unlocking everything. Workshop uses the crafting table's own unlock function and leaves quest counters alone. Crafting still requires materials and equipment.

## Glow

Choose **[Glow → Glow All](screenshots/glow.jpg)** or press **Page Up** four times from Wallet and press **Enter**. Close the menu to see white outlines on unclaimed items.

- **Collectibles** and **Cassettes** have separate switches and counters for items available in the loaded area. Collected items and shelf displays are excluded.
- **Distance markers** show the category and distance in meters, even through walls. Gold marks collectibles and light blue marks tapes. Turn to see items in other directions. Labels disappear within two meters so you can read the interaction prompt.
- Turn off markers to keep just the outlines. Highlights start off when you load a save. You still need to pick up each item.

![Collectible and cassette markers with distances in meters](screenshots/markers.jpg)

## Noclip

Stand in a safe spot. Open **[Movement → Noclip](screenshots/movement.jpg)**, switch it on, and close Workshop. Noclip lets you fly through walls.

| Control | Action |
| --- | --- |
| W A S D | Move horizontally relative to your view |
| Space | Ascend |
| C | Descend. Ctrl still crouches. |
| Flight speed | Adjust between 100 and 1,500. The default is 450, independent of walk and sprint speeds. |
| Noclip off | Land on a walkable surface below you. If there is no safe landing spot, return to the starting point. |
| Noclip starting point → Return | Immediately return to the position recorded when you last enabled Noclip and switch it off. |

**Turn off Noclip before saving.** Make sure you can walk in a playable area. The game can autosave your position. The starting point is available only while Noclip is active. Avoid flying far below or beyond the map.

## Instant Everything

Open **[Instant → Instant Everything](screenshots/instant.jpg)** to enable all eight actions, or toggle them individually. Enable a switch before starting work. Existing timers may finish at their original speed.

| Action | Effect |
| --- | --- |
| Parts, ammo, research, and recycling | Supported delays drop to 0.001 seconds. Some work animations run at 100× speed. Collect research results at the machine. |
| Building, upgrades, and trash removal | Hold time drops from 0.5 to 0.025 seconds on supported objects, including workbenches, shelves, boxes, and construction sites. |
| Wrench repairs and brush cleaning | Each action applies 100 units of work with faster animations. Aim at the part as usual. |
| Map expeditions | Active trips become ready to claim when you resume play. Collect rewards manually. Disable this switch before closing the menu to let an active trip continue normally. |

Prices and material requirements still apply. Animations, checks, and item transfers can take several frames. World time, NPC movement, dialogue delays, and quest flags are unaffected. Turning a switch off restores timings for future work. Completed expeditions and earned rewards stay complete.

## Managing an installation

Close the game before changing the installation. Run these commands from the extracted folder.

| Task | Command |
| --- | --- |
| Check installed files | `python3 mod.py status` |
| Install the default menu, water, production, and graphics modules | `python3 mod.py install` |
| Install or update just the menu | `python3 mod.py install menu` |
| Remove selected modules | `python3 mod.py remove water graphics` |
| Reinstall selected modules | `python3 mod.py install water graphics` |
| Remove the menu and its loader | `python3 mod.py remove menu` |
| Remove all Workshop modules | `python3 mod.py remove` |

The default installation also enables three independent modules.

| Module | Effect |
| --- | --- |
| `water` | A filled dispenser consumes zero water per drink. Fill it first. Drinking increases fullness. Remove this module temporarily if a quest requires refilling. |
| `production` | Base part crafting takes 0.3 seconds instead of 3. Ammo crafting and the research machine delay drop from 3 to 0.5 seconds. Materials, recipes, animations, and building requirements still apply. |
| `graphics` | Disables motion blur, depth of field, chromatic aberration, lens flare, and volumetric fog. Sets shadow resolution to 1,024, screen-space reflections to 1, and bloom to 3. Preserves screen resolution, VSync, and the frame limit. |

Installing the menu removes the classic `economy` and `energy` modules to avoid conflicts. To use automatic balance floors and full vitals instead, run `python3 mod.py remove menu`, then `python3 mod.py install economy energy`. The balance floors match **Top up & lock**.

The installer adds `ROG_instant_100_P.pak` when both `menu` and `production` are present. Removing either module removes this companion package. Run `python3 mod.py install menu production` to restore all Instant switches.

Workshop stores packages in `RiseOfGun/Content/Paks/~mods/`. The installer checks both Steam packages and the mod package hashes. Avoid other mods that replace the same Blueprints. Remove Workshop before playing an untested game update.

The graphics preset adds missing keys in `[SystemSettings]` in `Config/WindowsNoEditor/Engine.ini`. Keep `ROG_Graphics.json` beside it for removal. Values you subsequently change are preserved.

### If F8 does not open the menu

Workshop uses [UE4SS 4.0.0](https://github.com/UE4SS-RE/RE-UE4SS/releases/tag/v4.0.0) in `RiseOfGun/Binaries/Win64/`. The scripts are in `menu/` and the loader archive and its license are in `vendor/`. The installer sets the `dwmapi` override to `native,builtin` only for `RiseOfGun-Win64-Shipping.exe` in its Proton prefix. The uninstaller removes the override only if Workshop created it. Global Wine settings and Steam launch options stay unchanged.

Check `RiseOfGun/Binaries/Win64/ue4ss/UE4SS.log` for `[Workshop] Menu ready`. If the loader stopped before that message appeared, exit the game completely, restart it through Steam, and check the log again. If the prefix was recreated, close the game and run `python3 mod.py install menu`. If the loader still fails, save your existing Steam launch options, then try `WINEDLLOVERRIDES="dwmapi=n,b" %command%` for this game.

## Backups and recovery

Before changing the installation, the installer archives `SaveGames` and related configuration files under `backups/`. Each ZIP name includes the date and time. Copy any backups you need to another location before deleting the project folder.

1. Close the game and run `python3 mod.py remove`. If modules are removed, the installer first backs up the current progress.
2. Open `~/.local/share/Steam/steamapps/compatdata/2319640/pfx/drive_c/users/steamuser/AppData/Local/RiseOfGun/Saved/SaveGames/`.
3. Move the slot you want to restore somewhere safe outside Steam. From the desired backup ZIP, extract the matching folder under `SaveGames/` to its original location. Check that the resulting path ends in `SaveGames/YourSlot/Player.sav`.
4. Start the game. If Steam Cloud reports a conflict, compare timestamps and contents before choosing which copy to keep.

Restoring a slot rolls all its progress back to the backup date. You can leave other slots untouched.

## Testing and development

Run the installer tests in temporary directories and the Lua tests against simulated game objects.

```bash
python3 -m unittest -v
lua test_stats.lua
```

After changing any Lua files in `menu/`, close the game and run `python3 mod.py install menu`. Prebuilt packages are in `dist/`. To rebuild from a local Steam installation, use `repak_cli 0.2.3` with Oodle support.

```bash
python3 build.py --repak /path/to/repak --output rebuilt
diff -qr dist rebuilt
```

The builder works on a temporary copy of the patch index, unpacks selected assets, rebuilds the packages, and checks their contents. The original Steam packages stay intact.

### In-game checks

The menu was exercised with a mouse and keyboard in an isolated game installation using a copy of a Proton Experimental prefix. Tests covered the following cases across development builds.

- **Player stats** — Verified money, XP, spins, tool counts, and energy limits in test saves, including a level increase from 9 to 10.
- **Blueprints** — Unlocked all 163 recipes from 25 initially available. Repeating the action, saving, and reloading preserved exactly 163 unique unlocked entries.
- **Parts** — Adding a complete set increased stock from 62 to 225, exactly one new part of each type. Blueprint progress stayed unchanged. Reloading, adding another set, then ten suppressors brought the total to 398.
- **Item spawning** — All 171 codes selected unique items. Three Red Dot sights increased stock from 62 to 65. Three ammo boxes and six T-1001 receivers remained after saving and reloading. Placement against walls and on top of existing items was blocked at the test locations. The [Supplies shortcut](screenshots/supplies.jpg) lists both the Water Bottle and Food Box.
- **Noclip** — Tested passing through a wall, flying through a roof, descending, landing, and returning to the starting point. Walking, collision, flight speed, and braking returned to their previous values.
- **Instant actions** — Tested the master switch, restoring prior timings, 0.025-second holds, part and ammo cycles, research collection, and expedition rewards at 100% world speed.
- **Glow** — Highlighted seven collectibles and four tapes, excluding display copies. Turning off cassette highlighting left seven outlines. Collecting one of each reduced the counters to six and three.

Testing did not cover every quest, perk, placement surface, worker order, or long-term effect of resetting the trash penalty. Actual task duration depends on frame rate. The dispenser package and graphics settings were checked at installation, without measuring in-game water use or frame rate changes.
