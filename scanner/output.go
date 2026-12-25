package main

import (
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

// Status is what the addon's options show about this app.
type Status struct {
	Last  int64  // when the last player was read
	Note  string // "31 of 70 players read."
	Error string // empty when all is well
}

func luaString(s string) string {
	return `"` + strings.NewReplacer(`\`, `\\`, `"`, `\"`, "\n", `\n`, "\r", ``).Replace(s) + `"`
}

// armoryLua is the whole Armory.lua, which the game loads at login and after a /reload.
func armoryLua(c *Config, s *State, status Status) string {
	var b strings.Builder
	b.WriteString("-- Written by GuildyGear Scanner.exe.\n")
	fmt.Fprintf(&b, "GuildyGearArmory={stamp=%d,guild=%s,realm=%s,\nstatus={last=%d,note=%s,error=%s},\nenchants={",
		s.Stamp, luaString(c.Guild), luaString(c.Realm), status.Last, luaString(status.Note), luaString(status.Error))
	for _, id := range sorted(s.Enchants) {
		fmt.Fprintf(&b, "[%s]=%s,", id, luaString(s.Enchants[id]))
	}
	b.WriteString("},\nmembers={\n")
	for _, name := range sorted(s.Bodies) {
		fmt.Fprintf(&b, "[%s]={%d,%s},\n", luaString(name), s.Bodies[name].Stamp, luaString(s.Bodies[name].Body))
	}
	b.WriteString("}}\n")
	return b.String()
}

func sorted[T any](m map[string]T) []string {
	keys := make([]string, 0, len(m))
	for k := range m {
		keys = append(keys, k)
	}
	sort.Strings(keys)
	return keys
}

// writeFile replaces a file in one go, so that neither the game nor this app ever reads half of it.
func writeFile(path string, data []byte) error {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	if err := os.WriteFile(path+".new", data, 0o644); err != nil {
		return err
	}
	return os.Rename(path+".new", path)
}
