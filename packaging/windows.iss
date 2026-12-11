#ifndef AppVersion
  #define AppVersion "0.1.0-alpha.5"
#endif
[Setup]
AppId={{24890BC1-15A7-46AD-9EC2-FD591EF64316}
AppName=Lab Manager
AppVersion={#AppVersion}
AppPublisher=Exenreco Bell
AppPublisherURL=https://github.com/exenreco/Lab-Manager
DefaultDirName={localappdata}\Programs\Lab Manager
DefaultGroupName=Lab Manager
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=..\dist
OutputBaseFilename=Lab-Manager-{#AppVersion}-windows-x64-setup
LicenseFile=TERMS.txt
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
SetupIconFile=..\assets\app-icon.ico
UninstallDisplayIcon={app}\lab-manager.exe
CloseApplications=yes
RestartApplications=no
SignTool=release
SignedUninstaller=yes
[Tasks]
Name: "startup"; Description: "Run Lab Manager when I sign in to Windows"; Flags: unchecked
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked
Name: "openssh"; Description: "Download and install missing Windows OpenSSH Client (internet and administrator approval required)"; Check: NeedsOpenSSH
[Files]
Source: "install-prerequisites.ps1"; Flags: dontcopy
Source: "..\target\release\lab-manager.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\LICENSE"; DestDir: "{app}"; DestName: "LICENSE.txt"; Flags: ignoreversion
Source: "..\NOTICE"; DestDir: "{app}"; Flags: ignoreversion
Source: "TERMS.txt"; DestDir: "{app}"; Flags: ignoreversion
Source: "..\assets\icons\*-LICENSE"; DestDir: "{app}\licenses"; Flags: ignoreversion
Source: "..\dist\THIRD-PARTY-NOTICES.txt"; DestDir: "{app}\licenses"; Flags: ignoreversion
[Icons]
Name: "{group}\Lab Manager"; Filename: "{app}\lab-manager.exe"
Name: "{autodesktop}\Lab Manager"; Filename: "{app}\lab-manager.exe"; Tasks: desktopicon
[Registry]
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueType: string; ValueName: "LabManager"; ValueData: """{app}\lab-manager.exe"""; Flags: uninsdeletevalue; Tasks: startup
[Run]
Filename: "{app}\lab-manager.exe"; Description: "Launch Lab Manager"; Flags: nowait postinstall skipifsilent
[Code]
var
  PrerequisiteRestart: Boolean;

function NeedsOpenSSH: Boolean;
begin
  Result := not FileExists(ExpandConstant('{sys}\OpenSSH\ssh.exe'));
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
var
  ExitCode: Integer;
begin
  Result := '';
  if WizardIsTaskSelected('openssh') and NeedsOpenSSH then
  begin
    ExtractTemporaryFile('install-prerequisites.ps1');
    WizardForm.StatusLabel.Caption := 'Downloading and installing Windows OpenSSH Client...';
    if not ShellExec('runas', ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -ExecutionPolicy Bypass -File "' + ExpandConstant('{tmp}\install-prerequisites.ps1') + '"',
      '', SW_HIDE, ewWaitUntilTerminated, ExitCode) then
      Result := 'OpenSSH installation was cancelled or could not start. Retry, or go back and deselect OpenSSH to continue without SSH support.'
    else if ExitCode = 3010 then
      PrerequisiteRestart := True
    else if ExitCode <> 0 then
      Result := 'OpenSSH installation failed. Check Windows Update and internet access, then retry, or go back and deselect OpenSSH.';
  end;
end;

function NeedRestart: Boolean;
begin
  Result := PrerequisiteRestart;
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if (CurStep = ssPostInstall) and not WizardIsTaskSelected('startup') then
    RegDeleteValue(HKCU, 'Software\Microsoft\Windows\CurrentVersion\Run', 'LabManager');
end;
