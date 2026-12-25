package main

import (
	"context"
	"errors"
	"fmt"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/wailsapp/go-webview2/pkg/edge"
	"github.com/wailsapp/go-webview2/webviewloader"
)

// webView is the browser that comes with Windows (Edge WebView2), in a window that stays off the screen.
// It is an ordinary browser with its own cookies, in scanner\browser. All of it lives on the thread of the windows.
type webView struct {
	hwnd     uintptr
	chromium *edge.Chromium
	loaded   chan struct{}
	broken   chan struct{}
	breaking sync.Once

	mutex   sync.Mutex
	next    int
	waiting map[int]chan string
}

func openWebView() (Browser, error) {
	if version, err := webviewloader.GetAvailableCoreWebView2BrowserVersionString(""); err != nil || version == "" {
		return nil, errors.New("WebView2 missing: install the Edge WebView2 Runtime from Microsoft")
	}
	w := &webView{loaded: make(chan struct{}, 1), broken: make(chan struct{}), waiting: map[int]chan string{}}
	ready := make(chan error, 1)
	onWindowThread(func() {
		w.hwnd = makeWindow(1200, 900)
		showWindow.Call(w.hwnd, showNoActive)
		c := edge.NewChromium()
		c.DataPath = filepath.Join(the.addon, "scanner", "browser")
		if browserArgs != "" {
			c.AdditionalBrowserArgs = strings.Fields(browserArgs)
		}
		c.SetErrorCallback(func(err error) {
			logf("browser: %v", err)
			the.scanner.status.Error = "Browser error" // the library ends the program after this
			if the.scanner.state != nil {
				the.scanner.write()
			}
			the.removeIcon()
			select {
			case ready <- err:
			default:
			}
		})
		c.MessageCallback = func(text string, _ *edge.ICoreWebView2, _ *edge.ICoreWebView2WebMessageReceivedEventArgs) {
			w.answered(text)
		}
		c.NavigationCompletedCallback = func(*edge.ICoreWebView2, *edge.ICoreWebView2NavigationCompletedEventArgs) {
			select {
			case w.loaded <- struct{}{}:
			default:
			}
		}
		c.ProcessFailedCallback = func(*edge.ICoreWebView2, *edge.ICoreWebView2ProcessFailedEventArgs) {
			w.breaking.Do(func() { close(w.broken) })
		}
		if c.Embed(w.hwnd) {
			c.Resize()
			w.chromium = c
			ready <- nil
		}
	})
	select {
	case err := <-ready:
		if err != nil {
			return nil, fmt.Errorf("Browser error: %w", err)
		}
		return w, nil
	case <-time.After(time.Minute):
		w.Close()
		return nil, errors.New("Browser error: it doesn't start")
	}
}

func (w *webView) Open(ctx context.Context, url string) error {
	select {
	case <-w.loaded: // left over from before
	default:
	}
	onWindowThread(func() { w.chromium.Navigate(url) })
	select {
	case <-w.loaded:
		return nil
	case <-w.broken:
		return errors.New("the browser stopped")
	case <-ctx.Done():
		return ctx.Err()
	case <-time.After(time.Minute):
		return errors.New("no answer")
	}
}

func (w *webView) Call(ctx context.Context, script string) (string, error) {
	answer := make(chan string, 1)
	w.mutex.Lock()
	w.next++
	id := w.next
	w.waiting[id] = answer
	w.mutex.Unlock()
	defer func() {
		w.mutex.Lock()
		delete(w.waiting, id)
		w.mutex.Unlock()
	}()
	js := "(" + script + ").then(r => window.chrome.webview.postMessage('" + strconv.Itoa(id) + ":' + JSON.stringify(r)))"
	onWindowThread(func() { w.chromium.Eval(js) })
	select {
	case text := <-answer:
		return text, nil
	case <-w.broken:
		return "", errors.New("the browser stopped")
	case <-ctx.Done():
		return "", ctx.Err()
	case <-time.After(75 * time.Second):
		return "", errors.New("no answer")
	}
}

func (w *webView) answered(text string) {
	number, rest, _ := strings.Cut(text, ":")
	id, err := strconv.Atoi(number)
	if err != nil {
		return
	}
	w.mutex.Lock()
	defer w.mutex.Unlock()
	if answer := w.waiting[id]; answer != nil {
		answer <- rest
		delete(w.waiting, id)
	}
}

func (w *webView) Close() {
	onWindowThread(func() {
		if w.chromium != nil {
			w.chromium.ShuttingDown()
		}
		destroyWindow.Call(w.hwnd) // the browser goes with its window
	})
}
