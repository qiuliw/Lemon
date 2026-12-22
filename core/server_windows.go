//go:build !cgo && windows

package main

import (
	"fmt"
	"io"
	"os"
	"regexp"
	"strings"

	"golang.org/x/sys/windows"
)

var corePipeSuffix = regexp.MustCompile(`^[a-f0-9]{32}$`)

func dialCore(address string) (io.ReadWriteCloser, error) {
	suffix, ok := strings.CutPrefix(address, `\\.\pipe\MiliCore_`)
	if !ok || !corePipeSuffix.MatchString(suffix) {
		return nil, fmt.Errorf("invalid Mili core pipe address")
	}
	path, err := windows.UTF16PtrFromString(address)
	if err != nil {
		return nil, err
	}
	handle, err := windows.CreateFile(path, windows.GENERIC_READ|windows.GENERIC_WRITE,
		0, nil, windows.OPEN_EXISTING, windows.FILE_FLAG_OVERLAPPED, 0)
	if err != nil {
		return nil, err
	}
	return os.NewFile(uintptr(handle), address), nil
}
