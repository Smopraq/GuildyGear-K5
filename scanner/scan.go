package main

import (
	"context"
	_ "embed"
	"encoding/json"
	"errors"
	"fmt"
	"net/url"
	"os"
	"path/filepath"
	"strings"
	"time"
)

//go:embed web/page.js
var pageJS string

// Browser is the hidden browser. Call runs a script that gives a promise, and returns its result as JSON.
type Browser interface {
	Open(ctx context.Context, url string) error
	Call(ctx context.Context, script string) (string, error)
	Close()
}

type Gear [4]any // slot 0-18, item id, enchant, random suffix

type Member struct {
	Rank   int      `json:"rank"`
	Class  string   `json:"cls"`
	Race   string   `json:"race"`
	Level  int      `json:"level"`
	Prof   [][2]any `json:"prof"`
	Gear   []Gear   `json:"gear"`
	ReadAt int64    `json:"readAt"` // when the player's own page was read last
}

type Feed struct { // the items a player obtained, from their activity pages
	Items map[string]int64 `json:"items"` // id: newest time
	Top   int64            `json:"top"`   // newest event known
	Next  int              `json:"next"`  // page still to read, 0 when all are
}

type Body struct {
	Stamp int64  `json:"stamp"` // when it last changed, so that only changes go to guildmates
	Body  string `json:"body"`
	Key   string `json:"key"`
}

// State is everything kept between runs, one file per guild.
type State struct {
	Members  map[string]*Member  `json:"members"`
	Feed     map[string]*Feed    `json:"feed"`
	Outfits  map[string][][3]any `json:"outfits"` // first seen, last seen, gear
	Bodies   map[string]Body     `json:"bodies"`
	Enchants map[string]string   `json:"enchants"`
	Stamp    int64               `json:"stamp"`
	RosterAt int64               `json:"rosterAt"`
	Loot     []string            `json:"loot,omitempty"`  // who picks up BoEs for the guild bank, see web/rules.js
	Bears    []string            `json:"bears,omitempty"` // druids who tank
}

const lowLevel = 50 // players below this level are read once a day, whatever happens

type Scanner struct {
	addon    string // the GuildyGear folder
	site     string // https://armory.twinstar-wow.com
	browser  func() (Browser, error)
	onStatus func(busy bool, status Status)
	now      func() time.Time

	gap, tick, limited time.Duration // between two pages, between two players, and after "too many requests"
	backlog            int           // pages of older history a tick

	config  *Config
	state   *State
	path    string // of the state
	rules   *Rules
	page    Browser
	opened  bool
	lastGet time.Time
	status  Status
	scan    chan struct{} // the Scan menu item
	raidRun string        // the raid the full pass was done for
	written string        // what is in Armory.lua now
}

func newScanner(addon, site string, browser func() (Browser, error)) *Scanner {
	return &Scanner{addon: addon, site: site, browser: browser, onStatus: func(bool, Status) {}, now: time.Now,
		gap: 7500 * time.Millisecond, tick: 3 * time.Minute, limited: time.Minute, backlog: 6, scan: make(chan struct{}, 1)}
}

var (
	errBlocked = errors.New("Blocked")
	errNoGuild = errors.New("Guild unknown")
)

func sleep(ctx context.Context, d time.Duration) error {
	select {
	case <-ctx.Done():
		return ctx.Err()
	case <-time.After(d):
		return nil
	}
}

// Run goes on until ctx ends: one player every few minutes, and everyone in the hour before a raid or when asked.
func (s *Scanner) Run(ctx context.Context) {
	pause := time.Duration(0)
	for {
		full := false
		select {
		case <-ctx.Done():
		case <-s.scan:
			full = true
		case <-time.After(pause):
		}
		if ctx.Err() != nil {
			if s.page != nil {
				s.page.Close()
			}
			return
		}
		err := s.step(ctx, full)
		if ctx.Err() != nil {
			continue
		}
		pause = s.tick
		s.status.Error = ""
		if err != nil {
			logf("%v", err)
			s.status.Error, _, _ = strings.Cut(err.Error(), ":") // a word or two; the log has the rest
			if _, dead := err.(browserError); dead || errors.Is(err, errBlocked) {
				pause = 10 * s.tick // half an hour
			}
		}
		if s.state != nil {
			if err := s.write(); err != nil {
				s.status.Error = "Write error"
			}
		}
		s.onStatus(false, s.status)
	}
}

func (s *Scanner) step(ctx context.Context, full bool) error {
	config, err := readConfig(s.addon)
	if err != nil {
		return err
	}
	if err := s.open(config); err != nil {
		return err
	}
	raid := config.raidWithinHour(s.now())
	due := raid != "" && raid != s.raidRun
	s.onStatus(true, s.status)
	if full || due {
		err = s.everyone(ctx)
		if err == nil && raid != "" {
			s.raidRun = raid
		}
		return err
	}
	if s.now().Unix()-s.state.RosterAt > 6*3600 {
		if err := s.roster(ctx); err != nil {
			return err
		}
	}
	name := s.oldest()
	if name == "" {
		return nil
	}
	if err := s.player(ctx, name); err != nil {
		return err
	}
	if err := s.history(ctx, s.backlog); err != nil {
		return err
	}
	return s.compute()
}

// open loads the state of the guild in the config.
func (s *Scanner) open(c *Config) error {
	slug := func(t string) string {
		return strings.Map(func(r rune) rune {
			if r >= 'a' && r <= 'z' || r >= '0' && r <= '9' || r > 127 {
				return r
			}
			return -1
		}, strings.ToLower(t))
	}
	if s.rules == nil {
		rules, err := newRules()
		if err != nil {
			return err
		}
		s.rules = rules
	}
	path := filepath.Join(s.addon, "scanner", slug(c.Realm)+"-"+slug(c.Guild)+".json")
	s.config = c
	if s.state != nil && path == s.path {
		return nil
	}
	state := &State{}
	if text, err := os.ReadFile(path); err == nil {
		if err := json.Unmarshal(text, state); err != nil {
			os.Rename(path, path+".broken")
			state = &State{}
		}
	}
	if state.Members == nil {
		state.Members = map[string]*Member{}
	}
	if state.Feed == nil {
		state.Feed = map[string]*Feed{}
	}
	if state.Outfits == nil {
		state.Outfits = map[string][][3]any{}
	}
	if state.Bodies == nil {
		state.Bodies = map[string]Body{}
	}
	if state.Enchants == nil {
		state.Enchants = map[string]string{}
	}
	s.state, s.path, s.opened, s.status = state, path, false, Status{}
	for _, m := range state.Members {
		s.status.Last = max(s.status.Last, m.ReadAt)
	}
	return nil
}

func (s *Scanner) realm() string {
	return strings.Map(func(r rune) rune {
		if r >= 'a' && r <= 'z' || r >= '0' && r <= '9' {
			return r
		}
		return -1
	}, strings.ToLower(s.config.Realm))
}

type answer struct {
	HTTP    int             `json:"http"`
	Blocked bool            `json:"blocked"`
	Error   string          `json:"error"`
	Last    int             `json:"last"`
	Rows    map[string]*row `json:"rows"`
	Events  [][3]int64      `json:"events"` // type (2 = obtained an item), time, id
	Gear    []Gear          `json:"gear"`
	Prof    [][2]any        `json:"prof"`
}

type row struct {
	Rank  *int   `json:"rank"`
	Class string `json:"cls"`
	Race  string `json:"race"`
	Level int    `json:"level"`
}

// get reads one page of the armory, never sooner than the gap after the one before.
func (s *Scanner) get(ctx context.Context, kind, path string) (*answer, error) {
	for try := 0; ; try++ {
		if err := sleep(ctx, time.Until(s.lastGet.Add(s.gap))); err != nil {
			return nil, err
		}
		s.lastGet = time.Now()
		if s.page == nil {
			page, err := s.browser()
			if err != nil {
				return nil, browserError{err}
			}
			s.page, s.opened = page, false
		}
		if !s.opened {
			if err := s.page.Open(ctx, s.site+s.guildPath()); err != nil {
				s.page.Close()
				s.page = nil
				return nil, fmt.Errorf("Offline: %w", err)
			}
			s.opened = true
			if err := sleep(ctx, s.gap); err != nil {
				return nil, err
			}
			s.lastGet = time.Now()
		}
		arguments, _ := json.Marshal([]string{kind, path})
		text, err := s.page.Call(ctx, "("+pageJS+")(..."+string(arguments)+")")
		if err != nil {
			s.page.Close() // a new one next time
			s.page = nil
			return nil, fmt.Errorf("Browser error: %w", err)
		}
		a := &answer{}
		if err := json.Unmarshal([]byte(text), a); err != nil {
			return nil, err
		}
		switch {
		case a.Blocked:
			s.opened = false // open the page itself again next time, like a visitor would
			return nil, errBlocked
		case a.HTTP == 429 && try < 5:
			if err := sleep(ctx, s.limited); err != nil {
				return nil, err
			}
		case a.HTTP == 404 && kind == "guild":
			return nil, errNoGuild
		case a.HTTP != 0:
			return nil, httpError{path, a.HTTP}
		case a.Error != "":
			s.opened = false
			return nil, fmt.Errorf("Offline: %s", a.Error)
		default:
			return a, nil
		}
	}
}

type browserError struct{ error }

type httpError struct {
	path string
	code int
}

func (e httpError) Error() string {
	return fmt.Sprintf("Armory error: %d for %s", e.code, e.path)
}

func (s *Scanner) guildPath() string {
	return "/" + s.realm() + "/guild/" + url.PathEscape(s.config.Guild)
}

func (s *Scanner) characterPath(name string) string {
	return "/" + s.realm() + "/character/" + url.PathEscape(name)
}

func (s *Scanner) roster(ctx context.Context) error {
	rows := map[string]*row{}
	for page, last := 1, 1; page <= last; page++ {
		path := s.guildPath()
		if page > 1 {
			path += fmt.Sprintf("?page=%d", page)
		}
		a, err := s.get(ctx, "guild", path)
		if err != nil {
			return err
		}
		for name, r := range a.Rows {
			rows[name] = r
		}
		last = max(last, a.Last)
	}
	known := len(s.state.Members)
	if len(rows) == 0 {
		return errors.New("Roster empty")
	}
	if known > 20 && len(rows) < known/2 {
		return fmt.Errorf("Roster incomplete: %d of %d members", len(rows), known)
	}
	for name := range s.state.Members {
		if rows[name] == nil { // left the guild
			delete(s.state.Members, name)
			delete(s.state.Feed, name)
			delete(s.state.Outfits, name)
		}
	}
	for name, r := range rows {
		m := s.state.Members[name]
		if m == nil {
			m = &Member{Rank: 9}
			s.state.Members[name] = m
		}
		if r.Rank != nil {
			m.Rank = *r.Rank
		}
		if r.Class != "" {
			m.Class = r.Class
		}
		if r.Race != "" {
			m.Race = r.Race
		}
		if r.Level > 0 {
			m.Level = r.Level
		}
	}
	s.state.RosterAt = s.now().Unix()
	return s.save()
}

func (s *Scanner) wanted(m *Member) bool { return !s.config.Skip[m.Rank] }

func (s *Scanner) resting(m *Member) bool {
	return m.Level < lowLevel && s.now().Unix()-m.ReadAt < 86400
}

func (s *Scanner) oldest() string {
	best := ""
	for _, name := range sorted(s.state.Members) {
		if m := s.state.Members[name]; s.wanted(m) && !s.resting(m) && (best == "" || m.ReadAt < s.state.Members[best].ReadAt) {
			best = name
		}
	}
	return best
}

// player reads one player's page: gear, professions and their last events.
func (s *Scanner) player(ctx context.Context, name string) error {
	m := s.state.Members[name]
	a, err := s.get(ctx, "player", s.characterPath(name))
	now := s.now().Unix()
	if e, ok := err.(httpError); ok { // not everyone in the guild has a page
		logf("%v", e)
		m.ReadAt = now
		return s.save()
	}
	if err != nil {
		return err
	}
	m.ReadAt = now
	if len(a.Gear) == 0 {
		return s.save()
	}
	m.Gear, m.Prof = a.Gear, a.Prof
	s.status.Last = now
	s.sighting(name, a.Gear, now)
	if f := s.state.Feed[name]; f != nil && f.Next == 0 {
		top, reaches := f.Top, len(a.Events) == 0
		for _, e := range a.Events {
			top, reaches = max(top, e[1]), reaches || e[1] <= f.Top
		}
		if top > f.Top {
			if !reaches { // more has happened than the player's page shows
				if err := s.news(ctx, name, f); err != nil {
					return err
				}
			} else {
				f.add(a.Events)
			}
		}
	}
	return s.save()
}

func (f *Feed) add(events [][3]int64) {
	for _, e := range events {
		if id := fmt.Sprint(e[2]); e[0] == 2 {
			f.Items[id] = max(f.Items[id], e[1])
		}
		f.Top = max(f.Top, e[1])
	}
}

func (s *Scanner) sighting(name string, gear []Gear, now int64) {
	text, _ := json.Marshal(gear)
	for i, o := range s.state.Outfits[name] {
		if old, _ := json.Marshal(o[2]); string(old) == string(text) {
			s.state.Outfits[name][i][1] = now
			return
		}
	}
	s.state.Outfits[name] = append(s.state.Outfits[name], [3]any{now, now, gear})
}

func (s *Scanner) activity(ctx context.Context, name string, page int) (*answer, error) {
	path := s.characterPath(name) + "/activity"
	if page > 1 {
		path += fmt.Sprintf("?page=%d", page)
	}
	return s.get(ctx, "activity", path)
}

// news reads what a player did since last time.
func (s *Scanner) news(ctx context.Context, name string, f *Feed) error {
	known := f.Top
	var all [][3]int64
	for page := 1; page < 45; page++ {
		a, err := s.activity(ctx, name, page)
		if err != nil {
			return err
		}
		all = append(all, a.Events...)
		done := len(a.Events) == 0 || page >= a.Last
		for _, e := range a.Events {
			done = done || e[1] <= known
		}
		if done {
			break
		}
	}
	f.add(all)
	return nil
}

// history reads older activity pages, for the sets a player could wear. Those who are complete are done for good.
func (s *Scanner) history(ctx context.Context, pages int) error {
	for _, name := range sorted(s.state.Members) {
		m := s.state.Members[name]
		if !s.wanted(m) || m.ReadAt == 0 {
			continue
		}
		f := s.state.Feed[name]
		if f == nil {
			f = &Feed{Items: map[string]int64{}, Next: 1}
			s.state.Feed[name] = f
		}
		for f.Next > 0 {
			if pages == 0 {
				return s.save()
			}
			pages--
			a, err := s.activity(ctx, name, f.Next)
			if e, ok := err.(httpError); ok {
				logf("%v", e)
				f.Next = 0
				break
			}
			if err != nil {
				return err
			}
			f.add(a.Events)
			if len(a.Events) > 0 && f.Next < a.Last {
				f.Next++
			} else {
				f.Next = 0
			}
		}
	}
	return s.save()
}

// everyone is the full pass. Players read in the last minutes are left out.
func (s *Scanner) everyone(ctx context.Context) error {
	if err := s.roster(ctx); err != nil {
		return err
	}
	from := s.now().Unix() - 600
	count := 0
	for _, name := range sorted(s.state.Members) {
		if m := s.state.Members[name]; s.wanted(m) && !s.resting(m) && m.ReadAt < from {
			if err := s.player(ctx, name); err != nil {
				s.compute()
				return err
			}
			if count++; count%10 == 0 { // so that a /reload halfway gives what there is
				if err := s.compute(); err != nil {
					return err
				}
				s.write()
			}
		}
	}
	return s.compute()
}

// compute makes the texts of all players again. Only what really changed gets a new stamp and goes to guildmates.
func (s *Scanner) compute() error {
	type input struct {
		Name string `json:"name"`
		*Member
	}
	in := struct {
		Members []input             `json:"members"`
		Feed    map[string]*Feed    `json:"feed"`
		Outfits map[string][][3]any `json:"outfits"`
		Loot    []string            `json:"loot"`
		Bears   []string            `json:"bears"`
	}{[]input{}, s.state.Feed, s.state.Outfits, s.state.Loot, s.state.Bears}
	wanted := 0
	for _, name := range sorted(s.state.Members) {
		m := s.state.Members[name]
		if s.wanted(m) {
			wanted++
			if len(m.Gear) > 0 {
				in.Members = append(in.Members, input{name, m})
			}
		}
	}
	out, err := s.rules.run(in)
	if err != nil {
		return err
	}
	now := s.now().Unix()
	stamp, changed := max(now, s.state.Stamp+1), false
	for name, b := range out.Members {
		old, known := s.state.Bodies[name]
		if known && old.Body == b.Body || known && old.Key == b.Key && now-old.Stamp < 86400 {
			continue // the same, or only the times are newer; those go along once a day
		}
		s.state.Bodies[name] = Body{stamp, b.Body, b.Key}
		changed = true
	}
	for name := range s.state.Bodies {
		if _, still := out.Members[name]; !still {
			delete(s.state.Bodies, name)
			changed = true
		}
	}
	for id, text := range out.Enchants {
		s.state.Enchants[id] = text
	}
	if changed {
		s.state.Stamp = stamp
	}
	s.status.Note = fmt.Sprintf("%d/%d players", len(in.Members), wanted)
	return s.save()
}

func (s *Scanner) save() error {
	text, err := json.Marshal(s.state)
	if err != nil {
		return err
	}
	return writeFile(s.path, text)
}

func (s *Scanner) write() error {
	text := armoryLua(s.config, s.state, s.status)
	if text == s.written {
		return nil
	}
	if err := writeFile(filepath.Join(s.addon, "Armory.lua"), []byte(text)); err != nil {
		return err
	}
	s.written = text
	return nil
}

// raidWithinHour names the raid that starts within an hour, such as "2026-12-27 19:00", or gives "".
func (c *Config) raidWithinHour(now time.Time) string {
	for _, day := range []time.Time{now, now.AddDate(0, 0, 1)} { // tomorrow's: a raid just after midnight
		number := (int(day.Weekday())+6)%7 + 1
		var hour, minute int
		if n, _ := fmt.Sscanf(c.Raids[number], "%d:%d", &hour, &minute); n != 2 {
			continue
		}
		start := time.Date(day.Year(), day.Month(), day.Day(), hour, minute, 0, 0, now.Location())
		if left := start.Sub(now); left > 0 && left <= time.Hour {
			return start.Format("2006-01-02 15:04")
		}
	}
	return ""
}
