# Source notes

## Source

- `addon/GuildyGear-K5`: the addon. `Armory.lua` is empty on purpose.
- `addon/GuildyGear-K5/Client112`: the same addon for the 1.12 client. `tools/port112.py` makes it from the files above, so change those and run `python3 -I tools/port112.py`.
- `scanner`: the scanner app, in Go.
- `tools`: scripts that make the font, textures, icons and game data.

To build the scanner:

```
cd scanner
GOOS=windows GOARCH=amd64 go build -trimpath -ldflags "-H windowsgui -s -w" -o "../addon/GuildyGear-K5/GuildyGear Scanner.exe" .
```

## Credits

LibDeflate by Haoqian He (zlib licence), LibStub (public domain), Roboto (Open Font License), Lucide icons (see `addon/GuildyGear-K5/Media/Lucide.txt`), talent trees from [wowsims](https://github.com/wowsims/classic) (MIT), base stats and recipe data from [CMaNGOS](https://github.com/cmangos/classic-db) (GPL-2.0). `Client112/Data.lua` is made by `tools/make-data112.py` from CMaNGOS and wowsims.
