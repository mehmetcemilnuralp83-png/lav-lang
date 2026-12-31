#define AppVersion "0.2.0"

[Setup]
AppId={{023D578A-1E23-4C79-8EC4-30788D37FF71}
AppName=Lav
AppVersion={#AppVersion}
AppPublisher=Lav
DefaultDirName={localappdata}\Programs\Lav
DefaultGroupName=Lav
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
MinVersion=10.0
OutputDir=dagitim
OutputBaseFilename=Lav-{#AppVersion}-Windows-x64-Kurulum
UninstallDisplayIcon={app}\lav.exe
WizardStyle=modern
Compression=lzma2
SolidCompression=yes

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"

[Files]
Source: "dagitim\lav.exe"; DestDir: "{app}"; Flags: ignoreversion
Source: "site.lav"; DestDir: "{app}"; Flags: ignoreversion
Source: "ornek.lav"; DestDir: "{app}"; Flags: ignoreversion
Source: "KURULUM.txt"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\Lav Web Örneği"; Filename: "{app}\lav.exe"; Parameters: "--web ""{app}\site.lav"""; WorkingDir: "{app}"
Name: "{group}\Lav Kullanım Kılavuzu"; Filename: "{app}\KURULUM.txt"