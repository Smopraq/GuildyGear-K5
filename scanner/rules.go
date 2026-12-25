package main

import (
	"bytes"
	"compress/gzip"
	_ "embed"
	"encoding/json"
	"fmt"
	"io"

	"github.com/dop251/goja"
)

//go:embed data/rules.js
var rulesJS string

//go:embed data/items.json.gz
var itemsGz []byte

//go:embed data/enchants.json
var enchantsJSON string

// Rules works out the sets of every player from what the armory told: web/rules.js, the same rules GuildyGear 1.7 was made with.
type Rules struct {
	vm      *goja.Runtime
	compute goja.Callable
}

type computed struct {
	Members map[string]struct {
		Body string `json:"body"`
		Key  string `json:"key"`
	} `json:"members"`
	Enchants map[string]string `json:"enchants"`
}

func newRules() (*Rules, error) {
	reader, err := gzip.NewReader(bytes.NewReader(itemsGz))
	if err != nil {
		return nil, err
	}
	items, err := io.ReadAll(reader)
	if err != nil {
		return nil, err
	}
	vm := goja.New()
	if _, err := vm.RunScript("rules.js", rulesJS); err != nil {
		return nil, err
	}
	vm.Set("itemsText", string(items))
	vm.Set("enchantsText", enchantsJSON)
	run, err := vm.RunString("(db => (known => text => JSON.stringify(compute(JSON.parse(text), db, known)))(JSON.parse(enchantsText)))(JSON.parse(itemsText))")
	if err != nil {
		return nil, err
	}
	vm.Set("itemsText", nil)
	compute, _ := goja.AssertFunction(run)
	return &Rules{vm, compute}, nil
}

func (r *Rules) run(input any) (*computed, error) {
	text, err := json.Marshal(input)
	if err != nil {
		return nil, err
	}
	value, err := r.compute(goja.Undefined(), r.vm.ToValue(string(text)))
	if err != nil {
		return nil, fmt.Errorf("set rules: %w", err)
	}
	out := &computed{}
	return out, json.Unmarshal([]byte(value.String()), out)
}
