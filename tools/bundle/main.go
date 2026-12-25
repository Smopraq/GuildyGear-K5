// cd tools/bundle, then go run . : web/rules.js is written in today's JavaScript; goja runs a slightly older one.
package main

import (
	"log"
	"os"

	"github.com/evanw/esbuild/pkg/api"
)

func main() {
	source, err := os.ReadFile("../../scanner/web/rules.js")
	if err != nil {
		log.Fatal(err)
	}
	r := api.Transform(string(source), api.TransformOptions{Target: api.ES2017, Loader: api.LoaderJS, Format: api.FormatIIFE, Charset: api.CharsetUTF8})
	if len(r.Errors) > 0 {
		log.Fatal(r.Errors)
	}
	if err := os.WriteFile("../../scanner/data/rules.js", r.Code, 0o644); err != nil {
		log.Fatal(err)
	}
}
