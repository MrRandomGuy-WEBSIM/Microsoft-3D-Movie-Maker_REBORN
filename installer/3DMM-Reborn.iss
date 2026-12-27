#ifndef AppVersion
  #define AppVersion "0.1.0"
#endif
#ifndef PayloadDir
  #define PayloadDir "..\\dist\\3D-Movie-Maker"
#endif
#ifndef MainExe
  #define MainExe "3dmovie.exe"
#endif

[Setup]
AppId={{A2F4C7D1-6D5B-4C80-9B41-3D4D4D000001}
AppName=3D Movie Maker
AppVersion={#AppVersion}
AppPublisher=3D Movie Maker contributors
DefaultDirName={autopf}\\3D Movie Maker
DefaultGroupName=3D Movie Maker
UninstallDisplayIcon={app}\\{#MainExe}
OutputDir=..\\dist\\installer
OutputBaseFilename=3DMM-Setup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x86 x64
PrivilegesRequired=admin
DisableProgramGroupPage=yes
SetupLogging=yes
CloseApplications=yes
RestartApplications=yes
LicenseFile=..\\LICENSE

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Files]
Source: "{#PayloadDir}\\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\\3D Movie Maker"; Filename: "{app}\\{#MainExe}"
Name: "{autodesktop}\\3D Movie Maker"; Filename: "{app}\\{#MainExe}"

[Run]
Filename: "{app}\\{#MainExe}"; Description: "Launch 3D Movie Maker"; Flags: postinstall nowait skipifsilent

[Code]
const
  UninstallKey = 'Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\{A2F4C7D1-6D5B-4C80-9B41-3D4D4D000001}_is1';

function FindExistingUninstaller(var UninstallerPath: String): Boolean;
begin
  Result :=
    RegQueryStringValue(HKLM, UninstallKey, 'UninstallString', UninstallerPath) or
    RegQueryStringValue(HKCU, UninstallKey, 'UninstallString', UninstallerPath);

  if Result then
    UninstallerPath := RemoveQuotes(UninstallerPath);
end;

function RunExistingUninstaller: Boolean;
var
  UninstallerPath: String;
  ResultCode: Integer;
begin
  Result := False;

  if not FindExistingUninstaller(UninstallerPath) then
  begin
    Result := True;
    Exit;
  end;

  if not Exec(UninstallerPath,
    '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode) then
  begin
    MsgBox('The existing 3D Movie Maker installation could not be started for removal. Setup will stop.',
      mbError, MB_OK);
    Exit;
  end;

  if ResultCode <> 0 then
  begin
    MsgBox('The existing 3D Movie Maker installation could not be removed. Setup will stop.',
      mbError, MB_OK);
    Exit;
  end;

  Result := True;
end;

function InitializeSetup: Boolean;
var
  UninstallerPath: String;
  Choice: Integer;
begin
  Result := True;

  if not FindExistingUninstaller(UninstallerPath) then
    Exit;

  Choice := MsgBox(
    '3D Movie Maker Reborn is already installed.' + #13#10 + #13#10 +
    'Yes: Uninstall the existing files and install a clean copy.' + #13#10 +
    'No: Uninstall 3D Movie Maker Reborn and exit.' + #13#10 +
    'Cancel: Leave everything unchanged.',
    mbConfirmation, MB_YESNOCANCEL);

  case Choice of
    IDYES:
      Result := RunExistingUninstaller;
    IDNO:
      begin
        if RunExistingUninstaller then
        begin
          MsgBox('3D Movie Maker Reborn has been uninstalled.',
            mbInformation, MB_OK);
          Result := False;
        end
        else
          Result := False;
      end;
  else
    Result := False;
  end;
end;
