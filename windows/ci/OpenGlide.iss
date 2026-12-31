; The Windows installer: for one user, no administrator, into the folder the updater can write to.
; iscc /DVersion=0.4.3 /DSource=out\win-x64 /DArch=x64 ci\OpenGlide.iss
#ifndef Version
  #error Give /DVersion
#endif
[Setup]
AppId={{6E0B6C0E-6B0B-4C57-9B0E-0F1D3C6B8A41}
AppName=OpenGlide
AppVersion={#Version}
AppPublisher=The OpenGlide project
AppPublisherURL=https://github.com/Noky-workplace/openglide
DefaultDirName={localappdata}\Programs\OpenGlide
DisableDirPage=yes
ShowLanguageDialog=auto
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
#if Arch == "arm64"
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif
MinVersion=10.0.19041
OutputDir=..\out\release
; Fixed names, so that links to the newest release stay valid.
#if Arch == "arm64"
OutputBaseFilename=OpenGlide-Windows-Setup-arm64
#else
OutputBaseFilename=OpenGlide-Windows-Setup
#endif
SetupIconFile=..\src\OpenGlide.App\OpenGlide.ico
UninstallDisplayIcon={app}\OpenGlide.exe
LicenseFile=..\..\LICENSE
WizardStyle=modern
Compression=lzma2/normal
SolidCompression=yes
CloseApplications=force

; By Enfeng Tsao and Zhenghan Yang, from the Inno Setup 6.4.3 source (Files/Languages/Unofficial). Traditional comes first, so that Hong Kong and Macau get it.
[Languages]
Name: "en"; MessagesFile: "compiler:Default.isl"
Name: "zhhant"; MessagesFile: "languages\ChineseTraditional.isl"
Name: "zhhans"; MessagesFile: "languages\ChineseSimplified.isl"

[CustomMessages]
en.StartApp=Start OpenGlide
zhhant.StartApp=啟動 OpenGlide
zhhans.StartApp=启动 OpenGlide

[Files]
Source: "..\{#Source}\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{userprograms}\OpenGlide"; Filename: "{app}\OpenGlide.exe"

[Run]
Filename: "{app}\OpenGlide.exe"; Description: "{cm:StartApp}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{sys}\taskkill.exe"; Parameters: "/im OpenGlide.exe /f"; Flags: runhidden; RunOnceId: "StopOpenGlide"

[Registry]
; The app adds this itself when "Start at login" is on.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueName: "OpenGlide"; Flags: uninsdeletevalue dontcreatekey
