package main

import (
	"encoding/json"
	"net"
	"testing"

	"github.com/metacubex/mihomo/config"
)

func TestDesktopListenerUsesFallbackOnlyWhenAllowed(t *testing.T) {
	occupied, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer occupied.Close()
	port := occupied.Addr().(*net.TCPAddr).Port

	previous := currentConfig
	currentConfig, err = config.ParseRawConfig(config.DefaultRawConfig())
	if err != nil {
		t.Fatal(err)
	}
	currentConfig.General.Tun.Enable = false
	defer func() {
		handleStopListener()
		currentConfig = previous
	}()

	start := func(fallback bool) desktopListenerResult {
		t.Helper()
		request, err := json.Marshal(desktopListenerRequest{Port: port, AllowFallback: fallback})
		if err != nil {
			t.Fatal(err)
		}
		return handleStartDesktopListener(string(request))
	}

	if result := start(false); result.Error == "" || result.Port != 0 || isRunning {
		t.Fatalf("occupied fixed port reported success: %+v", result)
	}
	result := start(true)
	if result.Error != "" || result.Port == 0 || result.Port == port || !isRunning {
		t.Fatalf("occupied automatic port did not fall back: %+v", result)
	}
	connection, err := net.Dial("tcp4", (&net.TCPAddr{
		IP:   net.IPv4(127, 0, 0, 1),
		Port: result.Port,
	}).String())
	if err != nil {
		t.Fatalf("fallback is not listening: %v", err)
	}
	connection.Close()
}
