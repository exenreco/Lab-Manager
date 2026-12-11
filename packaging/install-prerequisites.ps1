$ErrorActionPreference = 'Stop'
try {
    $capability = Get-WindowsCapability -Online -Name 'OpenSSH.Client~~~~0.0.1.0'
    if ($capability.State -ne 'Installed') {
        $result = Add-WindowsCapability -Online -Name 'OpenSSH.Client~~~~0.0.1.0'
        if ($result.RestartNeeded) { exit 3010 }
    }
    if (!(Test-Path "$env:WINDIR\System32\OpenSSH\ssh.exe")) { throw 'ssh.exe is missing.' }
    exit 0
} catch { Write-Error $_ -ErrorAction Continue; exit 1 }
