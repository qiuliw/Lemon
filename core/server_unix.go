//go:build !cgo && !windows

package main

import (
	"io"
	"net"
)

func dialCore(address string) (io.ReadWriteCloser, error) {
	return net.Dial("unix", address)
}
