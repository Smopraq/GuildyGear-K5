# GuildyGear-K5

See what everyone in your guild is wearing, without inspecting them one by one.

Pick a guildmate and you see:

- their gear, item level and stats
- which enchants are missing
- their talents and professions
- their other sets, such as fire resist
- weapons and other items they wore or picked up before

For World of Warcraft Classic Era 1.14.2, made for Kronos.

![A guildmate's gear, stats and missing enchants](docs/gear.png)

## Install

1. Download [GuildyGear-K5-2.2.1.zip](https://github.com/Smopraq/GuildyGear-K5/releases/download/v2.2.1/GuildyGear-K5-2.2.1.zip).
2. Close the game.
3. Unzip into `World of Warcraft\_classic_era_\Interface\AddOns`. You should now have the folder `AddOns\GuildyGear-K5`, with `GuildyGear-K5.toc` right inside it.
4. Start the game. On the character screen, click **AddOns** and check that GuildyGear-K5 is ticked.
5. Log in and type `/gg`.

## Guild master setup

Three ways to load your guild's gear:

- **Ask your guildmates to install the addon.** Everyone who has it shares their gear, talents and professions with the guild automatically.
- **Inspect guildmates.** The addon saves the gear of everyone you inspect and shares it with the guild. This works with the normal inspect window and with [Examiner-K5](https://github.com/Smopraq/Examiner-K5).
- **Run the [TwinStar Armory Scanner](#twinstar-armory-scanner).** This small Windows program comes with the addon. It reads your guildmates' gear from the TwinStar armory website, so they don't need the addon.

## In-game controls

| What you want | How |
|---|---|
| Open or close it | Type `/gg` |
| Go straight to a player | Target them and type `/gg`, or type `/gg name` |
| See only your raid | Click **Raid** |
| See their other items for a slot | Click the item |
| Find who wore or picked up an item | Type its name in **Search** |
| Put everyone's professions in the guild notes | **Options**, **Notes**. Only for the guild master and the ranks they pick. This replaces the notes that are there now |
| Make the window bigger or smaller | Hold Ctrl and scroll |

**Talents**

![A guildmate's talents](docs/talents.png)

**Weapons they wore or picked up**

![The list of a guildmate's weapons](docs/weapons.png)

**Their other items for a slot**

![A guildmate's other helmets](docs/pick-a-slot.png)

**Who wore or picked up an item**

![Everyone who wore or picked up the ring you searched for](docs/search.png)

## Data accuracy

The addon shows what was last seen, not what a player is wearing right now.

- **Gear is saved.** You see the gear from the last scan, inspect or share. The **Accuracy** number shows how fresh it is: 100% when just seen, about 10% less each day after that.
- **Talents can be an estimate.** They are real only for players who have the addon. For everyone else the addon picks a popular build that fits their gear, and accuracy stays at 70% or lower.
- **Gear sets can be an estimate.** Some sets, such as fire resist, may be put together from items the player wore or picked up. They may never have worn that exact set, so accuracy stays at 50%. Sets with a green line were really seen worn.
- **Item lists can be out of date.** They show items the player wore or picked up at some point, mostly from their armory history. They may not have them anymore.

**When it updates**

- **Guildmate with the addon:** when they change gear or talents, you usually see it within 5 minutes, if you are both online and out of combat.
- **Inspecting:** you see their new gear a few seconds after you inspect them.
- **Scanner:** new gear shows up after you type `/reload`.

New data replaces the old, and accuracy goes back up to 100%. Players without the addon stay at 70% at most, because their talents are still an estimate.

**Where you see it**

- **Accuracy** is at the top right of the player's page, under the item level ([see the first picture](docs/gear.png)). Green is 80% or higher, amber is 50 to 79%, red is lower.
- Point at the number to see when the gear was last seen, and "Talents estimated" or "Never seen worn" if that makes it lower.
- A green line like `31/0/20 Synced 24 Dec 22:08` under the player's name means those are their real talents.
- The scanner's last read is in **Options**, **Scanner**, **Status**. The time next to **Options** at the top of the window shows how new your armory data is.

## TwinStar Armory Scanner

Loads your whole guild's gear from the [TwinStar armory](https://armory.twinstar-wow.com), also for players without the addon. It's a small Windows program that comes in the zip.

Only one person needs to run it: the guild master, or someone in the two ranks below. The addon passes the result on to everyone else.

1. In the game, type `/gg` and click **Options**. Under **Scanner**, pick the ranks to load and fill in your raid times.
2. Type `/reload`. This saves your choices.
3. Open the `AddOns\GuildyGear-K5` folder and double-click `GuildyGear Scanner.exe`. No window opens. You get an icon next to the Windows clock.
4. Right-click the icon and choose **Scan** to load everyone now. This takes at least 10 minutes for 70 players.
5. Type `/reload` in the game to see them.

Leave it running and it keeps the gear up to date: one player every 3 minutes, and everyone in the hour before a raid. Type `/reload` to see what's new.

A green dot on the icon means it's reading. A red icon means something is wrong: point at it to see what.

![The options, with the scanner at the bottom](docs/options.png)

## Update

1. Close the game. If you use the scanner, right-click its icon and choose **Close**.
2. Unzip the new version into `AddOns` and replace all files.
3. Start the game, and the scanner if you use it.

Your guild's data and your settings stay.

Coming from the old **GuildyGear** (without K5)? Follow the steps in the [2.2.1 release notes](https://github.com/Smopraq/GuildyGear-K5/releases/tag/v2.2.1).

---

The guild and players in the pictures are made up. Uses LibDeflate (Haoqian He), LibStub, Roboto, Lucide, wowsims and cmangos. Building it yourself: [SOURCE.md](SOURCE.md).
