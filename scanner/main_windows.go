package main

// The Windows side: an icon in the tray with a menu, and nothing else to see.

import (
	"context"
	_ "embed"
	"errors"
	"os"
	"path/filepath"
	"runtime"
	"sync/atomic"
	"unsafe"

	"golang.org/x/sys/windows"
)

// Other values only in test builds, with -ldflags "-X main.site=...".
var (
	site        = "https://armory.twinstar-wow.com"
	browserArgs = ""
)

//go:embed icons/idle.png
var idlePNG []byte

//go:embed icons/busy.png
var busyPNG []byte

//go:embed icons/error.png
var errorPNG []byte

var (
	user32  = windows.NewLazySystemDLL("user32.dll")
	shell32 = windows.NewLazySystemDLL("shell32.dll")

	registerClassEx      = user32.NewProc("RegisterClassExW")
	createWindowEx       = user32.NewProc("CreateWindowExW")
	defWindowProc        = user32.NewProc("DefWindowProcW")
	destroyWindow        = user32.NewProc("DestroyWindow")
	showWindow           = user32.NewProc("ShowWindow")
	getMessage           = user32.NewProc("GetMessageW")
	translateMessage     = user32.NewProc("TranslateMessage")
	dispatchMessage      = user32.NewProc("DispatchMessageW")
	postMessage          = user32.NewProc("PostMessageW")
	postQuitMessage      = user32.NewProc("PostQuitMessage")
	registerMessage      = user32.NewProc("RegisterWindowMessageW")
	createPopupMenu      = user32.NewProc("CreatePopupMenu")
	appendMenu           = user32.NewProc("AppendMenuW")
	trackPopupMenu       = user32.NewProc("TrackPopupMenu")
	destroyMenu          = user32.NewProc("DestroyMenu")
	setForegroundWindow  = user32.NewProc("SetForegroundWindow")
	getCursorPos         = user32.NewProc("GetCursorPos")
	getSystemMetrics     = user32.NewProc("GetSystemMetrics")
	createIconFromMemory = user32.NewProc("CreateIconFromResourceEx")
	shellNotifyIcon      = shell32.NewProc("Shell_NotifyIconW")
)

const (
	wmDestroy     = 0x0002
	wmClose       = 0x0010
	wmEndSession  = 0x0016
	wmRButtonUp   = 0x0205
	wmTray        = 0x8001 // something happened to the tray icon
	wmStatus      = 0x8002 // the scanner has other news
	wmRun         = 0x8003 // a function to run on this thread
	menuScan      = 1
	menuFolder    = 2
	menuClose     = 3
	nimAdd        = 0
	nimModify     = 1
	nimDelete     = 2
	offScreen     = -20000
	toolWindow    = 0x00000080 // not in the taskbar and not under Alt+Tab
	noActivate    = 0x08000000
	popup         = 0x80000000
	showNoActive  = 4
	menuRightHand = 0x0002
	menuReturn    = 0x0100
)

type wndClassEx struct {
	size, style                        uint32
	wndProc                            uintptr
	clsExtra, wndExtra                 int32
	instance, icon, cursor, background windows.Handle
	menuName, className                *uint16
	iconSm                             windows.Handle
}

type point struct{ x, y int32 }

type message struct {
	hwnd    uintptr
	message uint32
	wParam  uintptr
	lParam  uintptr
	time    uint32
	pt      point
	private uint32
}

type notifyIconData struct {
	size            uint32
	hwnd            uintptr
	id              uint32
	flags           uint32
	callbackMessage uint32
	icon            uintptr
	tip             [128]uint16
	state           uint32
	stateMask       uint32
	info            [256]uint16
	version         uint32
	infoTitle       [64]uint16
	infoFlags       uint32
	guid            windows.GUID
	balloonIcon     uintptr
}

type news struct {
	busy   bool
	status Status
}

type app struct {
	addon       string
	hwnd        uintptr
	icons       [3]uintptr // idle, busy, error
	added       bool
	taskbarMade uintptr
	latest      atomic.Pointer[news]
	calls       chan func()
	scanner     *Scanner
	stop        context.CancelFunc
	done        chan struct{}
}

var the app

func utf16(s string) *uint16 { p, _ := windows.UTF16PtrFromString(s); return p }

func init() { runtime.LockOSThread() } // windows, and the browser in them, belong to the thread that made them

func main() {
	mutex, err := windows.CreateMutex(nil, false, utf16("Local\\GuildyGearScanner"))
	if errors.Is(err, windows.ERROR_ALREADY_EXISTS) {
		return // it's running already
	}
	defer windows.CloseHandle(mutex)
	windows.SetPriorityClass(windows.CurrentProcess(), windows.BELOW_NORMAL_PRIORITY_CLASS) // the game goes first

	exe, err := os.Executable()
	if err != nil {
		return
	}
	the.addon = filepath.Dir(exe)
	os.MkdirAll(filepath.Join(the.addon, "scanner"), 0o755)
	logPath = filepath.Join(the.addon, "scanner", "log.txt")
	logf("started")

	class := wndClassEx{wndProc: windows.NewCallback(windowProc), className: utf16("GuildyGearScanner")}
	class.size = uint32(unsafe.Sizeof(class))
	registerClassEx.Call(uintptr(unsafe.Pointer(&class)))
	the.calls = make(chan func(), 64)
	the.hwnd = makeWindow(0, 0)
	the.taskbarMade, _, _ = registerMessage.Call(uintptr(unsafe.Pointer(utf16("TaskbarCreated"))))
	for i, png := range [][]byte{idlePNG, busyPNG, errorPNG} {
		the.icons[i] = loadIcon(png)
	}
	the.latest.Store(&news{})
	the.showIcon()

	ctx, stop := context.WithCancel(context.Background())
	the.stop, the.done = stop, make(chan struct{})
	the.scanner = newScanner(the.addon, site, openWebView)
	the.scanner.onStatus = func(busy bool, status Status) {
		the.latest.Store(&news{busy, status})
		postMessage.Call(the.hwnd, wmStatus, 0, 0)
	}
	go func() {
		the.scanner.Run(ctx)
		close(the.done)
		postMessage.Call(the.hwnd, wmClose, 0, 0)
	}()
	loop()
	logf("closed")
}

func loop() {
	var m message
	for {
		if r, _, _ := getMessage.Call(uintptr(unsafe.Pointer(&m)), 0, 0, 0); int32(r) <= 0 {
			return
		}
		translateMessage.Call(uintptr(unsafe.Pointer(&m)))
		dispatchMessage.Call(uintptr(unsafe.Pointer(&m)))
	}
}

func makeWindow(width, height int) uintptr {
	at := int32(offScreen)
	h, _, _ := createWindowEx.Call(toolWindow|noActivate, uintptr(unsafe.Pointer(utf16("GuildyGearScanner"))), uintptr(unsafe.Pointer(utf16("GuildyGear Scanner"))),
		popup, uintptr(at), uintptr(at), uintptr(width), uintptr(height), 0, 0, 0, 0)
	return h
}

// onWindowThread runs f there and doesn't wait for it.
func onWindowThread(f func()) {
	select {
	case the.calls <- f:
		postMessage.Call(the.hwnd, wmRun, 0, 0)
	default:
	}
}

func windowProc(hwnd uintptr, msg uint32, wParam, lParam uintptr) uintptr {
	if hwnd == the.hwnd && hwnd != 0 {
		switch {
		case msg == wmTray:
			if uint32(lParam)&0xffff == wmRButtonUp {
				the.menu()
			}
			return 0
		case msg == wmStatus:
			the.showIcon()
			return 0
		case msg == wmRun:
			select {
			case f := <-the.calls:
				f()
			default:
			}
			return 0
		case uintptr(msg) == the.taskbarMade && the.taskbarMade != 0: // Explorer has restarted
			the.added = false
			the.showIcon()
			return 0
		case msg == wmClose || msg == wmEndSession && wParam != 0:
			the.stop()
			the.removeIcon()
			destroyWindow.Call(hwnd)
			return 0
		case msg == wmDestroy:
			postQuitMessage.Call(0)
			return 0
		}
	}
	r, _, _ := defWindowProc.Call(hwnd, uintptr(msg), wParam, lParam)
	return r
}

func loadIcon(png []byte) uintptr {
	width, _, _ := getSystemMetrics.Call(49) // the size of small icons
	height, _, _ := getSystemMetrics.Call(50)
	icon, _, _ := createIconFromMemory.Call(uintptr(unsafe.Pointer(&png[0])), uintptr(len(png)), 1, 0x00030000, width, height, 0)
	return icon
}

func (a *app) iconData() *notifyIconData {
	d := &notifyIconData{hwnd: a.hwnd, id: 1, flags: 1 | 2 | 4, callbackMessage: wmTray} // message, icon and tip
	d.size = uint32(unsafe.Sizeof(*d))
	n, tip := a.latest.Load(), "GuildyGear Scanner"
	d.icon = a.icons[0]
	if n.busy {
		d.icon = a.icons[1]
	}
	if n.status.Note != "" {
		tip += "\n" + n.status.Note
	}
	if n.status.Error != "" {
		tip += "\n" + n.status.Error
		if !n.busy {
			d.icon = a.icons[2]
		}
	}
	text, _ := windows.UTF16FromString(tip)
	copy(d.tip[:len(d.tip)-1], text)
	return d
}

func (a *app) showIcon() {
	d, how := a.iconData(), uintptr(nimModify)
	if !a.added {
		how = nimAdd
	}
	if r, _, _ := shellNotifyIcon.Call(how, uintptr(unsafe.Pointer(d))); r != 0 {
		a.added = true
	}
}

func (a *app) removeIcon() {
	if a.added {
		shellNotifyIcon.Call(nimDelete, uintptr(unsafe.Pointer(a.iconData())))
		a.added = false
	}
}

func (a *app) menu() {
	menu, _, _ := createPopupMenu.Call()
	for _, item := range []struct {
		id   uintptr
		text string
	}{{menuScan, "Scan"}, {menuFolder, "Open GuildyGear folder"}, {menuClose, "Close"}} {
		appendMenu.Call(menu, 0, item.id, uintptr(unsafe.Pointer(utf16(item.text))))
	}
	var p point
	getCursorPos.Call(uintptr(unsafe.Pointer(&p)))
	setForegroundWindow.Call(a.hwnd) // otherwise the menu stays when you click elsewhere
	choice, _, _ := trackPopupMenu.Call(menu, menuReturn|menuRightHand, uintptr(p.x), uintptr(p.y), 0, a.hwnd, 0)
	postMessage.Call(a.hwnd, 0, 0, 0)
	destroyMenu.Call(menu)
	a.choose(choice)
}

func (a *app) choose(choice uintptr) {
	switch choice {
	case menuScan:
		select {
		case a.scanner.scan <- struct{}{}:
		default: // asked already
		}
	case menuFolder:
		windows.ShellExecute(0, utf16("open"), utf16(a.addon), nil, nil, windows.SW_SHOWNORMAL)
	case menuClose:
		postMessage.Call(a.hwnd, wmClose, 0, 0)
	}
}
