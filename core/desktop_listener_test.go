package main

import (
	"encoding/json"
	"net"
	"testing"

	"github.com/metacubex/mihomo/config"
)

func TestDesktopListenerSuggestsFallbackWithoutStarting(t *testing.T) {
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

	start := func(requestedPort int, suggestFallback bool) desktopListenerResult {
		t.Helper()
		request, err := json.Marshal(desktopListenerRequest{Port: requestedPort, SuggestFallback: suggestFallback})
		if err != nil {
			t.Fatal(err)
		}
		return handleStartDesktopListener(string(request))
	}

	if result := start(port, false); result.Error == "" || result.Port != 0 || result.SuggestedPort != 0 || isRunning {
		t.Fatalf("occupied fixed port reported success: %+v", result)
	}
	suggestion := start(port, true)
	if suggestion.Error == "" || suggestion.Port != 0 || suggestion.SuggestedPort <= port || isRunning {
		t.Fatalf("occupied port did not produce an inactive suggestion: %+v", suggestion)
	}
	probe, err := net.ListenTCP("tcp4", &net.TCPAddr{IP: net.IPv4(127, 0, 0, 1), Port: suggestion.SuggestedPort})
	if err != nil {
		t.Fatalf("suggested port was reserved before confirmation: %v", err)
	}
	probe.Close()

	result := start(suggestion.SuggestedPort, false)
	if result.Error != "" || result.Port != suggestion.SuggestedPort || !isRunning {
		t.Fatalf("confirmed fallback did not start: %+v", result)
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
