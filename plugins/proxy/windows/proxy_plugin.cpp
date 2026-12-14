#include "proxy_plugin.h"

// This must be included before many other Windows headers.
#include <windows.h>

#include <WinInet.h>
#include <Ras.h>
#include <RasError.h>
#include <vector>
#include <map>
#include <iostream>

#pragma comment(lib, "wininet")
#pragma comment(lib, "Rasapi32")

// For getPlatformVersion; remove unless needed for your plugin implementation.
#include <VersionHelpers.h>

#include <flutter/method_channel.h>
#include <flutter/plugin_registrar_windows.h>
#include <flutter/standard_method_codec.h>

#include <memory>
#include <sstream>


namespace {
std::map<std::wstring, std::wstring> owned_proxies;

bool updateProxyForConnection(
    const std::wstring& connection,
    const std::wstring& server,
    const std::wstring& bypass,
    bool enable) {
  INTERNET_PER_CONN_OPTION options[2] = {};
  options[0].dwOption = INTERNET_PER_CONN_FLAGS;
  options[1].dwOption = INTERNET_PER_CONN_PROXY_SERVER;
  INTERNET_PER_CONN_OPTION_LIST current = {};
  current.dwSize = sizeof(current);
  current.pszConnection = connection.empty() ? nullptr
      : const_cast<wchar_t*>(connection.c_str());
  current.dwOptionCount = 2;
  current.pOptions = options;
  DWORD size = sizeof(current);
  if (!InternetQueryOption(nullptr, INTERNET_OPTION_PER_CONNECTION_OPTION, &current, &size)) {
    return false;
  }
  const DWORD flags = options[0].Value.dwValue;
  const std::wstring address = options[1].Value.pszValue
      ? options[1].Value.pszValue : L"";
  if (options[1].Value.pszValue) GlobalFree(options[1].Value.pszValue);
  const auto owner = owned_proxies.find(connection);
  const bool ours = owner != owned_proxies.end() && owner->second == address;
  if (flags & (PROXY_TYPE_AUTO_PROXY_URL | PROXY_TYPE_AUTO_DETECT)) return false;
  if ((flags & PROXY_TYPE_PROXY) && !ours) return false;
  if (!enable && !ours) return true;

  INTERNET_PER_CONN_OPTION changes[3] = {};
  changes[0].dwOption = INTERNET_PER_CONN_FLAGS;
  changes[0].Value.dwValue = enable
      ? PROXY_TYPE_DIRECT | PROXY_TYPE_PROXY : PROXY_TYPE_DIRECT;
  changes[1].dwOption = INTERNET_PER_CONN_PROXY_SERVER;
  changes[1].Value.pszValue = const_cast<wchar_t*>(server.c_str());
  changes[2].dwOption = INTERNET_PER_CONN_PROXY_BYPASS;
  changes[2].Value.pszValue = const_cast<wchar_t*>(bypass.c_str());
  current.dwOptionCount = enable ? 3 : 1;
  current.pOptions = changes;
  if (!InternetSetOption(nullptr, INTERNET_OPTION_PER_CONNECTION_OPTION,
                         &current, sizeof(current))) {
    return false;
  }
  if (enable) owned_proxies[connection] = server;
  else owned_proxies.erase(connection);
  return true;
}

bool setProxy(bool enable, int port = 0,
              const flutter::EncodableList& bypass_domains = {}) {
  const std::wstring address = L"127.0.0.1:" + std::to_wstring(port);
  std::wstring bypass;
  for (const auto& item : bypass_domains) {
    const auto& domain = std::get<std::string>(item);
    if (!bypass.empty()) bypass += L";";
    bypass += std::wstring(domain.begin(), domain.end());
  }
  bool success = updateProxyForConnection(L"", address, bypass, enable);
  DWORD count = 0;
  DWORD size = sizeof(RASENTRYNAME);
  std::vector<RASENTRYNAME> entries(1);
  entries[0].dwSize = sizeof(RASENTRYNAME);
  auto result = RasEnumEntries(nullptr, nullptr, entries.data(), &size, &count);
  if (result == ERROR_BUFFER_TOO_SMALL) {
    entries.resize(count);
    entries[0].dwSize = sizeof(RASENTRYNAME);
    result = RasEnumEntries(nullptr, nullptr, entries.data(), &size, &count);
  }
  if (result == ERROR_SUCCESS) {
    for (DWORD i = 0; i < count; ++i) {
      success = updateProxyForConnection(entries[i].szEntryName, address, bypass, enable)
          && success;
    }
  }
  InternetSetOption(nullptr, INTERNET_OPTION_SETTINGS_CHANGED, nullptr, 0);
  InternetSetOption(nullptr, INTERNET_OPTION_REFRESH, nullptr, 0);
  return success;
}
}  // namespace

namespace proxy
{

  // static
  void ProxyPlugin::RegisterWithRegistrar(
      flutter::PluginRegistrarWindows *registrar)
  {
    auto channel =
        std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
            registrar->messenger(), "proxy",
            &flutter::StandardMethodCodec::GetInstance());

    auto plugin = std::make_unique<ProxyPlugin>();

    channel->SetMethodCallHandler(
        [plugin_pointer = plugin.get()](const auto &call, auto result)
        {
          plugin_pointer->HandleMethodCall(call, std::move(result));
        });

    registrar->AddPlugin(std::move(plugin));
  }

  ProxyPlugin::ProxyPlugin() {}

  ProxyPlugin::~ProxyPlugin() {}

  void ProxyPlugin::HandleMethodCall(
      const flutter::MethodCall<flutter::EncodableValue> &method_call,
      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result)
  {
    if (method_call.method_name().compare("StopProxy") == 0)
    {
      result->Success(setProxy(false));
    }
    else if (method_call.method_name().compare("StartProxy") == 0)
    {
      auto *arguments = std::get_if<flutter::EncodableMap>(method_call.arguments());
      auto port = std::get<int>(arguments->at(flutter::EncodableValue("port")));
      auto bypassDomain = std::get<flutter::EncodableList>(arguments->at(flutter::EncodableValue("bypassDomain")));
      result->Success(setProxy(true, port, bypassDomain));
    }
    else
    {
      result->NotImplemented();
    }
  }
} // namespace proxy
