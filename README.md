# GuildyGear-K5

See what everyone in your guild is wearing, without inspecting them one by one.

![A guildmate's gear: the set they were seen wearing, estimated sets, how sure it is and missing enchants](docs/gear.png)

Pick a guildmate and you see:

- their gear, item level and stats
- which enchants are missing
- their talents and professions
- their other sets, such as fire resist
- weapons and other items they wore or picked up before

For World of Warcraft Classic Era 1.14.2, made for Kronos.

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

**Talents**

![A guildmate's talents, and where popular builds show for players without the addon](docs/talents.png)

**Weapons they wore or picked up**

![The weapons a guildmate wore or picked up, with DPS, damage and speed](docs/weapons.png)

**Their other items for a slot**

![Click an item to try on something else they wore or picked up](docs/pick-a-slot.png)

**Who wore or picked up an item**

![Type part of an item name to see who wore it or picked it up](docs/search.png)

<details>
<summary><b>All controls</b></summary>

| What you want | How |
|---|---|
| Open or close it | Type `/gg` |
| Go straight to a player | Target them and type `/gg`, or type `/gg name` |
| See only your raid | Click **Raid** |
| See their other items for a slot | Click the item |
| See which items are enchanted | They have a green corner |
| Find who wore or picked up an item | Type its name in **Search** |
| Put everyone's professions in the guild notes | **Options**, **Notes**. Only for the guild master and the ranks they pick. This replaces the notes that are there now |
| Make the window bigger or smaller | Hold Ctrl and scroll |

</details>

## Data accuracy

Shows what was last seen, not what a player wears right now. Talents and some sets are estimates.

<details>
<summary><b>What is actual, what is estimated, and when it updates</b></summary>

Some of the data is really seen (actual), and some of it is worked out by the addon (estimated):

| Data | Actual when | Estimated when | Where you see it |
|---|---|---|---|
| Worn gear | Seen on the player by a scan, an inspect or their own addon | A single item wasn't seen, such as when they wore a riding item | An amber mark on the item means estimated |
| Gear sets | The player was seen wearing the set | Put together from items they wore or picked up. They may never have worn that exact set | A green line under the set's name means actual. No line means estimated |
| Talents | The player has the addon | Everyone else: a popular build that fits their gear | A green line such as `31/0/20 Synced 24 Dec 22:08` under the name means actual |
| Spec | Never | Always worked out from the gear | Next to the player's name |
| Stats | Added up from the gear shown. Talents count only if they are actual | The set is estimated, or you turned on **Options**, **Stats**, **Estimates** | Point at a stat: talents say "Estimated" or "Unknown" if they aren't actual |
| Enchants | The item was seen worn | Never. If the item wasn't seen worn, its enchant is "Unknown" | The **Enchants** tab |
| Professions | From the armory or the player's own addon | Never | Under the player's name |
| Item lists | The player wore or picked up the item at some point, mostly from their armory history. They may not have it anymore | Never | Click an item, the **Weapons** tab, or **Search** |

**When it updates**

- **Guildmate with the addon:** when they change gear or talents, you usually see it within 5 minutes, if you are both online and out of combat.
- **Inspecting:** you see their new gear a few seconds after you inspect them.
- **Scanner:** new gear shows up after you type `/reload`.

New data replaces the old or estimated data.

**How accuracy works**

It shows how fresh the gear is: 100% when just seen, about 10% less each day after that. New data brings it back up. While talents are estimated it stays at 70% or lower, and an estimated set stays at 50%.

- The number is at the top right of the player's page, under the item level ([see the first picture](docs/gear.png)). Green is 80% or higher, amber is 50 to 79%, red is lower.
- Point at the number to see when the gear was last seen, and "Talents estimated" or "Never seen worn" if that makes it lower.
- The scanner's last read is in **Options**, **Scanner**, **Status**. The time next to **Options** at the top of the window shows how new your armory data is.

</details>

## TwinStar Armory Scanner

![The options, with what each one does. Under Scanner: the last scan, the ranks to scan and your raid times](docs/options.png)

Loads your whole guild's gear from the [TwinStar armory](https://armory.twinstar-wow.com), also for players without the addon. It's a small Windows program that comes in the zip.

Only one person needs to run it: the guild master, or someone in the two ranks below. The addon passes the result on to everyone else.

1. In the game, type `/gg` and click **Options**. Under **Scanner**, pick the ranks to load and fill in your raid times.
2. Type `/reload`. This saves your choices.
3. Open the `AddOns\GuildyGear-K5` folder and double-click `GuildyGear Scanner.exe`. No window opens. You get an icon next to the Windows clock.
4. Right-click the icon and choose **Scan** to load everyone now. This takes at least 10 minutes for 70 players.
5. Type `/reload` in the game to see them.

Leave it running and it keeps the gear up to date: one player every 3 minutes. Type `/reload` to see what's new.

A green dot on the icon means it's reading. A red icon means something is wrong: point at it to see what.

### Automatic scan before every raid

Tell the addon when you raid, and the scanner loads everyone's latest gear before the raid starts.

**Example:** you raid Tuesday at 20:30. The scan starts at 19:30 and is done before 20:30.

1. In the game, open **Options**. At the bottom, next to **Raids**, set the start time for each raid day.
2. Type `/reload` to save it.
3. Keep the scanner running on raid days.
4. Type `/reload` just before the raid to see the new gear.

Use your PC's time. One hour is enough for about 200 players.

<details>
<summary><b>Update</b></summary>

1. Close the game. If you use the scanner, right-click its icon and choose **Close**.
2. Unzip the new version into `AddOns` and replace all files.
3. Start the game, and the scanner if you use it.

Your guild's data and your settings stay.

Coming from the old **GuildyGear** (without K5)? Follow the steps in the [2.2.1 release notes](https://github.com/Smopraq/GuildyGear-K5/releases/tag/v2.2.1).

</details>

<details>
<summary><b>Credits</b></summary>

The guild and players in the pictures are made up. Uses LibDeflate (Haoqian He), LibStub, Roboto, Lucide, wowsims and cmangos. Building it yourself: [SOURCE.md](SOURCE.md).

</details>
