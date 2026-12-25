//go:build !windows

package main

import (
	"context"
	"time"

	"github.com/chromedp/chromedp"
)

// For the tests, which run on Linux: Chrome instead of WebView2.
type chrome struct {
	ctx    context.Context
	cancel context.CancelFunc
}

func openChrome() (Browser, error) {
	options := append(chromedp.DefaultExecAllocatorOptions[:], chromedp.NoSandbox)
	allocator, stop := chromedp.NewExecAllocator(context.Background(), options...)
	ctx, cancel := chromedp.NewContext(allocator)
	_, err := chromedp.Run(ctx, chromedp.Navigate("about:blank"))
	return &chrome{ctx, func() { cancel(); stop() }}, err
}

func (c *chrome) Open(_ context.Context, url string) error {
	_, err := chromedp.Run(c.ctx, chromedp.Navigate(url))
	return err
}

func (c *chrome) Call(_ context.Context, script string) (string, error) {
	ctx, cancel := context.WithTimeout(c.ctx, 70*time.Second)
	defer cancel()
	return chromedp.Run(ctx, chromedp.Evaluate[string]("("+script+").then(r => JSON.stringify(r))", chromedp.EvalAwaitPromise))
}

func (c *chrome) Close() { c.cancel() }

func main() {}
