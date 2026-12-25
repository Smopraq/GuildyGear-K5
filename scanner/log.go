package main

import (
	"fmt"
	"os"
	"time"
)

var logPath string // scanner/log.txt, empty in tests

func logf(format string, a ...any) {
	if logPath == "" {
		return
	}
	if info, err := os.Stat(logPath); err == nil && info.Size() > 200_000 {
		os.Rename(logPath, logPath+".old")
	}
	f, err := os.OpenFile(logPath, os.O_APPEND|os.O_CREATE|os.O_WRONLY, 0o644)
	if err != nil {
		return
	}
	defer f.Close()
	fmt.Fprintf(f, "%s %s\n", time.Now().Format("2006-01-02 15:04:05"), fmt.Sprintf(format, a...))
}
