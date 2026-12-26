# Source notes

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
