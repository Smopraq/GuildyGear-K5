package main

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"strconv"
	"strings"
)

// Config is what the addon's options say (GuildyGearDB.scanner in the saved variables).
type Config struct {
	Guild, Realm string
	Skip         map[int]bool   // rank numbers not to read, 0 is the Guild Leader
	Raids        map[int]string // 1 = Monday .. 7 = Sunday: "19:30"
}

var errNoConfig = errors.New("No settings: log in with the addon and /reload first")

// readConfig takes the newest saved variables of all accounts. addon is the folder this app is in: <game>/Interface/AddOns/GuildyGear-K5.
// The game names the file after that folder; GuildyGear.lua is from before the addon was renamed.
func readConfig(addon string) (*Config, error) {
	var files []string
	for _, name := range []string{"GuildyGear-K5.lua", "GuildyGear.lua"} {
		found, _ := filepath.Glob(filepath.Join(addon, "..", "..", "..", "WTF", "Account", "*", "SavedVariables", name))
		files = append(files, found...)
	}
	var best *Config
	var newest int64
	for _, file := range files {
		info, err := os.Stat(file)
		if err != nil || info.ModTime().UnixNano() <= newest {
			continue
		}
		text, err := os.ReadFile(file)
		if err != nil {
			continue
		}
		if c := parseConfig(string(text)); c != nil {
			best, newest = c, info.ModTime().UnixNano()
		}
	}
	if best == nil {
		return nil, errNoConfig
	}
	return best, nil
}

func parseConfig(text string) *Config {
	at := strings.Index(text, "GuildyGearDB = ")
	if at < 0 {
		return nil
	}
	p := &luaParser{text: text[at+len("GuildyGearDB = "):]}
	value, err := p.value()
	if err != nil {
		return nil
	}
	db, _ := value.(map[any]any)
	scanner, _ := db["scanner"].(map[any]any)
	c := &Config{Skip: map[int]bool{}, Raids: map[int]string{}}
	c.Guild, _ = scanner["guild"].(string)
	c.Realm, _ = scanner["realm"].(string)
	if c.Guild == "" || c.Realm == "" {
		return nil
	}
	skip, _ := scanner["skip"].(map[any]any)
	for rank, on := range skip {
		if n, ok := rank.(int); ok && on == true {
			c.Skip[n] = true
		}
	}
	raids, _ := scanner["raids"].(map[any]any)
	for day, at := range raids {
		n, ok := day.(int)
		if s, isText := at.(string); ok && isText {
			c.Raids[n] = s
		}
	}
	return c
}

// luaParser reads the values the game writes: tables, strings, numbers, booleans and nil, with comments such as "-- [1]".
type luaParser struct {
	text string
	at   int
}

func (p *luaParser) skip() {
	for p.at < len(p.text) {
		if c := p.text[p.at]; c == ' ' || c == '\t' || c == '\n' || c == '\r' {
			p.at++
		} else if strings.HasPrefix(p.text[p.at:], "--") {
			end := strings.IndexByte(p.text[p.at:], '\n')
			if end < 0 {
				p.at = len(p.text)
				return
			}
			p.at += end
		} else {
			return
		}
	}
}

func (p *luaParser) peek() byte {
	p.skip()
	if p.at >= len(p.text) {
		return 0
	}
	return p.text[p.at]
}

func (p *luaParser) value() (any, error) {
	switch c := p.peek(); {
	case c == '{':
		p.at++
		return p.table()
	case c == '"':
		return p.str()
	default:
		from := p.at
		for p.at < len(p.text) && !strings.ContainsRune(",]}= \t\r\n", rune(p.text[p.at])) {
			p.at++
		}
		switch word := p.text[from:p.at]; word {
		case "true":
			return true, nil
		case "false":
			return false, nil
		case "nil":
			return nil, nil
		default:
			if n, err := strconv.Atoi(word); err == nil {
				return n, nil
			}
			f, err := strconv.ParseFloat(word, 64)
			if err != nil {
				return nil, fmt.Errorf("unexpected %q", word)
			}
			return f, nil
		}
	}
}

func (p *luaParser) str() (string, error) {
	var b strings.Builder
	for p.at++; p.at < len(p.text); p.at++ {
		switch c := p.text[p.at]; c {
		case '"':
			p.at++
			return b.String(), nil
		case '\\':
			p.at++
			if p.at >= len(p.text) {
				return "", errors.New("unfinished string")
			}
			switch e := p.text[p.at]; {
			case e == 'n':
				b.WriteByte('\n')
			case e == 'r':
				b.WriteByte('\r')
			case e == 't':
				b.WriteByte('\t')
			case e >= '0' && e <= '9':
				n, digits := 0, 0
				for digits < 3 && p.at < len(p.text) && p.text[p.at] >= '0' && p.text[p.at] <= '9' {
					n = n*10 + int(p.text[p.at]-'0')
					p.at++
					digits++
				}
				p.at--
				b.WriteByte(byte(n))
			default:
				b.WriteByte(e)
			}
		default:
			b.WriteByte(c)
		}
	}
	return "", errors.New("unfinished string")
}

func (p *luaParser) table() (map[any]any, error) {
	out, next := map[any]any{}, 1
	for {
		switch p.peek() {
		case '}':
			p.at++
			return out, nil
		case 0:
			return nil, errors.New("unfinished table")
		case ',', ';':
			p.at++
		case '[':
			p.at++
			key, err := p.value()
			if err != nil {
				return nil, err
			}
			if p.peek() != ']' {
				return nil, errors.New("] expected")
			}
			p.at++
			if p.peek() != '=' {
				return nil, errors.New("= expected")
			}
			p.at++
			value, err := p.value()
			if err != nil {
				return nil, err
			}
			out[key] = value
		default:
			value, err := p.value()
			if err != nil {
				return nil, err
			}
			out[next] = value
			next++
		}
	}
}
