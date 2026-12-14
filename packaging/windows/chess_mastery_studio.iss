; Chess Mastery Studio — Inno Setup installer definition (driven by CI build-windows)
#ifndef AppVersion
  #define AppVersion "0.2.0"
#endif
#ifndef SrcDir
  #define SrcDir "..\..\app\build\windows\x64\runner\Release"
#endif
#ifndef OutDir
  #define OutDir "..\..\app\dist\windows"
#endif
#ifndef OutFile
  #define OutFile "chess-mastery-studio-setup"
#endif

[Setup]
AppId={{8D7B2B5C-2A1D-4C94-94C8-5A3B7E4F1201}
AppName=Chess Mastery Studio
AppVersion={#AppVersion}
AppPublisher=Chess Mastery Studio
DefaultDirName={autopf}\ChessMasteryStudio
DefaultGroupName=Chess Mastery Studio
OutputDir={#OutDir}
OutputBaseFilename={#OutFile}
Compression=lzma2
SolidCompression=yes
PrivilegesRequired=lowest

[Files]
Source: "{#SrcDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Chess Mastery Studio"; Filename: "{app}\chess_mastery_studio.exe"
