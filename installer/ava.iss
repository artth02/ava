; A.V.A Windows installer (Inno Setup 6).
;
;   iscc /DAppVersion=1.2.3 /DSourceDir=<flutter Release folder> installer\ava.iss
;
; Normally driven by tool/release.sh, which also drops the Visual C++ runtime DLLs into
; the Release folder first (see tool/bundle_vc_runtime.ps1).
;
; Optional defines
;   /DDataDir=<folder>   where the uninstaller looks for the user's downloaded models and
;                        settings. Only for test builds (tool/smoke_installer.ps1): the real
;                        build deletes %APPDATA%\com.ava\ava, which holds gigabytes of models.

#ifndef AppVersion
  #error Pass /DAppVersion=x.y.z
#endif
#ifndef SourceDir
  #error Pass /DSourceDir=<flutter Release folder>
#endif
#ifndef DataDir
  ; getApplicationSupportDirectory() on Windows = %APPDATA%\<CompanyName>\<ProductName>, both
  ; from windows\runner\Runner.rc. Change one and this must change with it.
  #define DataDir "{userappdata}\com.ava\ava"
  #define RemoveDataParent
#endif

[Setup]
; Fixed forever: this is what lets a new version replace the old install in place.
AppId={{31AC32B2-5C9E-4DFD-B7E8-D67C6A9C5E49}
AppName=A.V.A
AppVersion={#AppVersion}
AppVerName=A.V.A {#AppVersion}
AppPublisher=A.V.A contributors
AppPublisherURL=https://github.com/artth02/ava
AppSupportURL=https://github.com/artth02/ava/issues
VersionInfoVersion={#AppVersion}.0

; Per user: nothing A.V.A writes needs elevation (settings and models live in %APPDATA%),
; so no UAC prompt on install or on any update.
PrivilegesRequired=lowest
DefaultDirName={autopf}\A.V.A
DisableProgramGroupPage=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\ava.exe
LicenseFile=..\LICENSE
WizardStyle=modern

OutputDir=..\release\windows
OutputBaseFilename=ava-{#AppVersion}-windows-x64-setup
Compression=lzma2/ultra64
SolidCompression=yes

; An update over a running A.V.A closes it instead of failing on locked files.
CloseApplications=yes
RestartApplications=no

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"; GroupDescription: "{cm:AdditionalIcons}"; Flags: unchecked

[Files]
Source: "{#SourceDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\A.V.A"; Filename: "{app}\ava.exe"
Name: "{autodesktop}\A.V.A"; Filename: "{app}\ava.exe"; Tasks: desktopicon

[Run]
Filename: "{app}\ava.exe"; Description: "{cm:LaunchProgram,A.V.A}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; A.V.A stops its own whisper-server when it closes, but one orphaned by a crash would lock
; the models folder and stop it being deleted. Only the copy inside A.V.A's own folder.
Filename: "{sys}\WindowsPowerShell\v1.0\powershell.exe"; \
  Parameters: "-NoProfile -Command ""Get-Process whisper-server -ErrorAction SilentlyContinue | Where-Object {{ $_.Path -like '{#DataDir}\bin\whisper\*' } | Stop-Process -Force; exit 0"""; \
  Flags: runhidden; RunOnceId: "StopWhisperServer"

[Code]
function HasSwitch(const Name: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  for I := 1 to ParamCount do
    if CompareText(ParamStr(I), Name) = 0 then
    begin
      Result := True;
      Exit;
    end;
end;

{ Uninstalling removes what A.V.A downloaded and saved (models, engines, settings).
  Updating never gets here: a new version installs over the old one. Pass /KEEPDATA to a
  silent uninstall to keep the data, e.g. before a scripted reinstall.
  The pilot profile (pilot\: the ships, cargo and blueprints A.V.A learned) is the pilot's own
  and can't be downloaded again: the uninstaller asks, and keeps it unless told to delete it.
  A silent uninstall keeps it. }
procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
var
  Dir, Pilot, Parked: string;
  KeepPilot: Boolean;
begin
  if CurUninstallStep <> usPostUninstall then
    Exit;
  if HasSwitch('/KEEPDATA') then
    Exit;

  Dir := ExpandConstant('{#DataDir}');
  Pilot := AddBackslash(Dir) + 'pilot';
  KeepPilot := DirExists(Pilot) and (UninstallSilent or
    (MsgBox('Also delete your pilot profile? It holds the ships, cargo and blueprints ' +
      'A.V.A learned from you, and cannot be downloaded again.',
      mbConfirmation, MB_YESNO or MB_DEFBUTTON2) <> IDYES));
  { Parked beside the data folder while it goes, then put back. }
  Parked := ExtractFileDir(Dir) + '\ava-pilot-kept';
  if KeepPilot and not RenameFile(Pilot, Parked) then
  begin
    Log('Could not set the pilot profile aside; keeping the whole data folder ' + Dir);
    Exit;
  end;

  if DelTree(Dir, True, True, True) then
    Log('Removed the A.V.A data folder ' + Dir)
  else
    Log('Could not remove the A.V.A data folder ' + Dir);

  if KeepPilot then
  begin
    ForceDirectories(Dir);
    if RenameFile(Parked, Pilot) then
      Log('Kept the pilot profile ' + Pilot)
    else
      Log('The pilot profile is at ' + Parked);
  end;
#ifdef RemoveDataParent
  RemoveDir(ExtractFileDir(Dir));  { the "com.ava" folder, only if nothing else is in it }
#endif
end;
