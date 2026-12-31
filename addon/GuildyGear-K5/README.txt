GuildyGear-K5 2.6.2 - gear, sets, stats, talents, rare crafts and wishlists of your guild, for the 1.12 and 1.14 clients.

INSTALL
Put the GuildyGear-K5 folder in Interface\AddOns and restart the game. It is the same folder for a 1.12 and a 1.14 client. Type /gg to open it, or target a guildmate first.
Ctrl and the mouse wheel over the window make it larger or smaller.
Hold Alt while you point at any item in the game to see who in the guild has it on their wishlist.

WHERE THE DATA COMES FROM
- Your own gear, professions and talents, shared with guildmates who have the addon.
- Guild members you inspect, by hand or with Examiner or Examiner-K5. The addon never inspects anyone by itself.
- The armory, when an officer runs the scanner app below. The addon passes it on in the game, so others don't need the app.
"Accuracy" is how likely it is that someone still wears this: 100% when just seen, about a tenth less every day after. At most 70% while their talents
are estimated, and 50% for a set nobody saw them wear.
"Estimated" means: put together from what someone owns, not seen worn.
Talents are real for players with the addon. For the others the Talents page has popular raid and PvP builds (crossed swords) to go through.
The Guild Leader can pick ranks under Options, Notes. They get a button that puts everyone's professions in the public guild notes ("BS 300 / LW 300")
and replaces what was there. The old notes are kept in the saved data of who pressed it.

PROFESSIONS
"Professions" under a player's name lists the rare recipes of every profession and who in the guild can make them. Rare means: from a drop, a quest,
reputation or a vendor with few of them, not from a trainer.
Open each of your profession windows once. The addon then knows your recipes and shares them with guildmates who have the addon.
For players without the addon: click "Prof" above the list of players, right-click a profession next to a name and tick what they can make. It says
"Added by hand" until that player has the addon. The Guild Leader picks under Options, Professions, whose ticks are shared with the guild.
The search box finds crafts too.

WISHLIST
Pick yourself in the list of players and open the Wishlist tab. Type the name of an item, a boss or a raid in "Add item" and click what you want,
or click in the box and shift-click any item in your bags or in chat. A right click on an item anywhere in the window adds it too, or takes it off.
Items you get are ticked off. Everyone with the addon can see your list, and who else wants the same item.

"Options" at the top of the window has the few settings there are.

THE SCANNER APP (only for one officer: the Guild Leader or one of the two ranks below)
1. Log in once with the addon, set the ranks to read and your raid times under Options, and type /reload.
2. Download GuildyGear-K5-Scanner from github.com/Smopraq/GuildyGear-K5/releases and unzip it into the same AddOns folder.
   Then double-click "GuildyGear Scanner.exe" in this folder. It only shows an icon in the tray, next to the clock.
3. It reads one player every three minutes, and everyone in the hour before a raid. Type /reload in the game to load what it found.
Right-click the icon for: Scan (read everyone now), Open GuildyGear folder, Close. Green dot: reading. Red: something is wrong; point at the
icon, or look under Options in the game (WebView2 missing: install the Edge WebView2 Runtime from Microsoft). It uses the browser that is part of Windows (Edge WebView2), keeps its own files in the
"scanner" folder, reads slowly on purpose, and sends nothing anywhere.

LibDeflate is by Haoqian He (zlib licence, see the top of its file). LibStub is in the public domain. The letters are Roboto
(Open Font License, Media/Text.txt), the small line icons Lucide (Media/Lucide.txt). The item texts for the 1.12 client
come from wowsims (MIT licence) and the CMaNGOS database.
