package main

import (
	"encoding/json"
	"net"
	"testing"

	"github.com/metacubex/mihomo/config"
	"github.com/metacubex/mihomo/listener"
)

func TestDesktopListenerRequiresAFreeRequestedPort(t *testing.T) {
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

	start := func(requestedPort int) desktopListenerResult {
		t.Helper()
		request, err := json.Marshal(desktopListenerRequest{Port: requestedPort})
		if err != nil {
			t.Fatal(err)
		}
		return handleStartDesktopListener(string(request))
	}

	if result := start(port); !result.PortInUse || result.Error == "" || result.Port != 0 || isRunning || listener.GetPorts().MixedPort != 0 {
		t.Fatalf("occupied port did not leave the proxy stopped: %+v", result)
	}
	probe, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	manualPort := probe.Addr().(*net.TCPAddr).Port
	probe.Close()

	if result := start(manualPort); result.Error != "" || result.PortInUse || result.Port != manualPort || !isRunning {
		t.Fatalf("manually chosen port did not start: %+v", result)
	}
	if result := start(port); !result.PortInUse || result.Error == "" || result.Port != manualPort || !isRunning {
		t.Fatalf("occupied port interrupted the active proxy: %+v", result)
	}
	connection, err := net.Dial("tcp4", (&net.TCPAddr{
		IP:   net.IPv4(127, 0, 0, 1),
		Port: manualPort,
	}).String())
	if err != nil {
		t.Fatalf("manually chosen port is not listening: %v", err)
	}
	connection.Close()
}

func TestUpdateConfigChangesLiveLANListener(t *testing.T) {
	socket, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	port := socket.Addr().(*net.TCPAddr).Port
	socket.Close()

	previous := currentConfig
	currentConfig, err = config.ParseRawConfig(config.DefaultRawConfig())
	if err != nil {
		t.Fatal(err)
	}
	currentConfig.General.Tun.Enable = false
	defer func() {
		handleStopListener()
		currentConfig = previous
		listener.SetAllowLan(false)
	}()

	start, err := json.Marshal(desktopListenerRequest{Port: port})
	if err != nil {
		t.Fatal(err)
	}
	if result := handleStartDesktopListener(string(start)); result.Error != "" {
		t.Fatalf("could not start the local listener: %+v", result)
	}
	for _, allowLAN := range []bool{true, false} {
		if err := updateConfig(&UpdateParams{AllowLan: &allowLAN}); err != nil {
			t.Fatal(err)
		}
		if listener.AllowLan() != allowLAN || listener.GetPorts().MixedPort != port {
			t.Fatalf("live listener did not apply LAN=%t on port %d", allowLAN, port)
		}
	}
}
