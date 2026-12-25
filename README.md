# GuildyGear-K5

Gear, sets, stats and talents of your guild in one window. For the World of Warcraft Classic Era **1.14.2** client, made for playing on **Kronos**.

It starts empty and fills itself with your own guild's data.

## Install

1. Download `GuildyGear-K5-2.2.1.zip` from [Releases](https://github.com/Smopraq/GuildyGear-K5/releases).
2. Unzip it into `Interface\AddOns`, so that you have `Interface\AddOns\GuildyGear-K5`.
3. Restart the game and type `/gg`, or target a guildmate first.

Ctrl and the mouse wheel over the window make it larger or smaller.

## Where the data comes from

- **You and guildmates with the addon:** gear, professions and talents are shared in the guild.
- **Inspects:** guild members you inspect by hand or with Examiner or Examiner-K5. The addon never inspects anyone by itself.
- **The armory:** one officer can run the scanner app. The addon passes the data on in the game, so nobody else needs the app.

**Accuracy** is how likely it is that someone still wears a set: 100% when just seen, about a tenth less every day after.

## The scanner app (optional)

For one officer: the Guild Leader or one of the two ranks below. Windows only.

1. Log in once with the addon, set the ranks to read and your raid times under Options, and type `/reload`.
2. Double-click `GuildyGear Scanner.exe` in the addon folder. It shows an icon next to the clock.
3. It reads one player every three minutes, and everyone in the hour before a raid. Type `/reload` to load what it found.

Green dot: reading. Red: something is wrong, point at the icon to see what. It needs the Edge WebView2 Runtime, which is part of Windows on most PCs.

The scanner stores your guild's data in `Armory.lua` and the `scanner` folder inside the addon folder. Leave both out if you share your copy, and keep your own `Armory.lua` when you update.

## Guild notes

The Guild Leader can pick ranks under Options, Notes. They get a button that puts everyone's main professions in the public guild notes, such as `BS 300 / LW 300`, and replaces what was there.

## Source

- `addon/GuildyGear-K5`: the addon. `Armory.lua` is empty on purpose.
- `scanner`: the scanner app, in Go.
- `tools`: scripts that make the font, textures, icons and game data.

To build the scanner:

```
cd scanner
GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-H windowsgui -s -w" -o "../addon/GuildyGear-K5/GuildyGear Scanner.exe" .
```

## Credits

LibDeflate by Haoqian He (zlib licence), LibStub (public domain), Roboto (Open Font License), Lucide icons (see `addon/GuildyGear-K5/Media/Lucide.txt`), talent trees from [wowsims](https://github.com/wowsims/classic) (MIT), base stats from cmangos.
