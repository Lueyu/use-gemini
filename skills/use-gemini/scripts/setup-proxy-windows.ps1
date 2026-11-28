<#
.SYNOPSIS
  Permanently enable an HTTP(S) proxy for AI coding agents (DSH, Codex, Node, etc.)
  via HKCU user-level environment variables on Windows. No wrapper script needed.

.DESCRIPTION
  Many agent HTTP layers read HTTP_PROXY/HTTPS_PROXY only at process start and do
  NOT read the Windows system-proxy registry setting. This writes user-level vars
  so every newly launched process (including apps started from the taskbar) sees
  the proxy, then broadcasts WM_SETTINGCHANGE.

  IMPORTANT: NO_PROXY deliberately contains NO bare IPv6 literal "::1". Python
  httpx/rfc3986 parses "::1" as a broken port and crashes local gateways
  (httpx.InvalidURL: Invalid port ':1]'). Loopback is covered by localhost,127.0.0.1.

.PARAMETER ProxyUrl
  Proxy endpoint, e.g. http://127.0.0.1:15236

.PARAMETER DirectDomains
  Extra host suffixes to bypass the proxy (comma-separated). Loopback is always included.

.PARAMETER Clear
  Remove the proxy variables instead of setting them.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File setup-proxy-windows.ps1 -ProxyUrl http://127.0.0.1:15236

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File setup-proxy-windows.ps1 -Clear
#>
[CmdletBinding()]
param(
    [string]$ProxyUrl = "http://127.0.0.1:7890",
    [string]$DirectDomains = "volceapi.com,aliyuncs.com,myqcloud.com,tencentcloudapi.com,deepseek.com",
    [switch]$Clear
)

$ErrorActionPreference = "Stop"

function Broadcast-EnvChange {
    $sig = @'
using System;
using System.Runtime.InteropServices;
public static class NativeMethods {
    [DllImport("user32.dll", SetLastError=true, CharSet=CharSet.Auto)]
    public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
}
'@
    if (-not ("NativeMethods" -as [type])) { Add-Type -TypeDefinition $sig }
    $HWND_BROADCAST = [IntPtr]0xffff
    $WM_SETTINGCHANGE = 0x1a
    $result = [UIntPtr]::Zero
    [void][NativeMethods]::SendMessageTimeout($HWND_BROADCAST, $WM_SETTINGCHANGE, [UIntPtr]::Zero, "Environment", 2, 5000, [ref]$result)
}

if ($Clear) {
    foreach ($n in @("HTTP_PROXY","HTTPS_PROXY","http_proxy","https_proxy")) {
        [Environment]::SetEnvironmentVariable($n, $null, "User")
    }
    Write-Host "Removed user-level HTTP_PROXY/HTTPS_PROXY." -ForegroundColor Green
    Write-Host "NO_PROXY left untouched: " -NoNewline; [Environment]::GetEnvironmentVariable("NO_PROXY","User")
    Broadcast-EnvChange
    Write-Host "Fully restart your agent apps (and explorer/sign-out if an old app caches the env block)." -ForegroundColor Yellow
    exit 0
}

# Validate proxy URL shape (do not require the port to be open here).
if ($ProxyUrl -notmatch '^https?://[^\s/:]+:\d+$') {
    throw "ProxyUrl must look like http://127.0.0.1:7890 (got: $ProxyUrl)"
}

# Loopback only as localhost,127.0.0.1 -- NEVER a bare ::1 (breaks Python httpx).
$loopback = "localhost,127.0.0.1"
$noProxy = if ([string]::IsNullOrWhiteSpace($DirectDomains)) { $loopback } else { "$loopback,$DirectDomains" }
if ($noProxy -match '(^|,)\s*::?1\s*(,|$)') {
    throw "NO_PROXY must not contain a bare IPv6 literal '::1' (it crashes httpx-based local gateways)."
}

Write-Host "Before:" -ForegroundColor Cyan
Write-Host ("  HTTPS_PROXY = " + [Environment]::GetEnvironmentVariable("HTTPS_PROXY","User"))
Write-Host ("  NO_PROXY    = " + [Environment]::GetEnvironmentVariable("NO_PROXY","User"))

# Set both spellings; Windows is case-insensitive but some tools look for lowercase.
foreach ($n in @("HTTP_PROXY","HTTPS_PROXY")) {
    [Environment]::SetEnvironmentVariable($n, $ProxyUrl, "User")
}
[Environment]::SetEnvironmentVariable("NO_PROXY", $noProxy, "User")

Broadcast-EnvChange

Write-Host "After:" -ForegroundColor Green
Write-Host ("  HTTP_PROXY  = " + [Environment]::GetEnvironmentVariable("HTTP_PROXY","User"))
Write-Host ("  HTTPS_PROXY = " + [Environment]::GetEnvironmentVariable("HTTPS_PROXY","User"))
Write-Host ("  NO_PROXY    = " + [Environment]::GetEnvironmentVariable("NO_PROXY","User"))
Write-Host ""
Write-Host "Next: FULLY quit and restart your agent (DSH/Codex/...). Apps launched by an old" -ForegroundColor Yellow
Write-Host "explorer.exe inherit the old environment block until explorer restarts or you sign out." -ForegroundColor Yellow
