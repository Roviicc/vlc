; Installer of this fork, "VLC Redesign".
;
; It is made to live next to an official VLC, unlike NSIS/vlc.win32.nsi.in,
; which replaces it: own folder, own names in the registry, only for the current
; user and without administrator rights.
;
; Build it with make-installer.sh, which defines:
;   SRC      folder with the app, as in the zip (vlc.exe, plugins, portable...)
;   GEN      folder with extensions.nsh, the file types of VLC's own installer
;   OUT      the installer to write
;   VERSION  the version that Windows shows, BUILD the four numbers of the file

Unicode true
ManifestDPIAware true
ManifestSupportedOS Win10

!define NAME "VLC Redesign"
!define ID "VLCRedesign"
!define UNINST_KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\${ID}"
!define APP_KEY "Software\${NAME}"
; shows that a folder was made by this installer
!define UNINST_EXE "Uninstall VLC Redesign.exe"

Name "${NAME}"
OutFile "${OUT}"
InstallDir "$LOCALAPPDATA\Programs\${NAME}"
InstallDirRegKey HKCU "${APP_KEY}" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 64
BrandingText "Unofficial version of VLC media player"

VIProductVersion "${BUILD}"
VIAddVersionKey "ProductName" "${NAME}"
VIAddVersionKey "FileDescription" "${NAME} Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "GPL-2.0-or-later. Not made or endorsed by VideoLAN."

!include MUI2.nsh
!include FileFunc.nsh
!include LogicLib.nsh
!include WinVer.nsh
!include x64.nsh
!include "${GEN}/extensions.nsh"

!define MUI_ICON "${SRC}/vlc.ico"
!define MUI_UNICON "${SRC}/vlc.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEFINISHPAGE_BITMAP "${GEN}/side.bmp"
!define MUI_WELCOMEFINISHPAGE_BITMAP_STRETCH AspectFitHeight
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "${GEN}/side.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP_STRETCH AspectFitHeight

!define MUI_WELCOMEPAGE_TEXT "This installs ${NAME}, an unofficial version of VLC media player.$\r$\n$\r$\nIf you have the official VLC, it stays as it is. Both keep their own settings.$\r$\n$\r$\n$_CLICK"
!insertmacro MUI_PAGE_WELCOME
!define MUI_PAGE_CUSTOMFUNCTION_LEAVE CheckFolder
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\vlc.exe"
!define MUI_FINISHPAGE_SHOWREADME ""
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Create a desktop shortcut"
!define MUI_FINISHPAGE_SHOWREADME_FUNCTION DesktopShortcut
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!define MUI_COMPONENTSPAGE_NODESC
!insertmacro MUI_UNPAGE_COMPONENTS
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "English"

; ---- file types: offered in "Open with", the default player stays the same

!macro ProgId TYPE LABEL
  WriteRegStr HKCU "Software\Classes\${ID}.${TYPE}" "" "${LABEL}"
  WriteRegStr HKCU "Software\Classes\${ID}.${TYPE}\DefaultIcon" "" '"$INSTDIR\vlc.exe",0'
  ; the exe has the same name as the official one, so Windows needs another name
  WriteRegStr HKCU "Software\Classes\${ID}.${TYPE}\Application" "ApplicationName" "${NAME}"
  WriteRegStr HKCU "Software\Classes\${ID}.${TYPE}\Application" "ApplicationIcon" '"$INSTDIR\vlc.exe",0'
  WriteRegStr HKCU "Software\Classes\${ID}.${TYPE}\shell\open" "FriendlyAppName" "${NAME}"
  WriteRegStr HKCU "Software\Classes\${ID}.${TYPE}\shell\open\command" "" '"$INSTDIR\vlc.exe" --started-from-file "%1"'
!macroend

!macro AddType TYPE EXT
  WriteRegStr HKCU "${APP_KEY}\Capabilities\FileAssociations" "${EXT}" "${ID}.${TYPE}"
  WriteRegNone HKCU "Software\Classes\${EXT}\OpenWithProgids" "${ID}.${TYPE}"
!macroend

!macro RemoveType TYPE EXT
  DeleteRegValue HKCU "Software\Classes\${EXT}\OpenWithProgids" "${ID}.${TYPE}"
  DeleteRegKey /ifempty HKCU "Software\Classes\${EXT}\OpenWithProgids"
  DeleteRegKey /ifempty HKCU "Software\Classes\${EXT}"
!macroend

; ---- the files of the app, never the "portable" folder with the settings

!macro RemoveAppFiles
  RMDir /r "$INSTDIR\plugins"
  RMDir /r "$INSTDIR\locale"
  RMDir /r "$INSTDIR\lua"
  RMDir /r "$INSTDIR\hrtfs"
  RMDir /r "$INSTDIR\skins"
  RMDir /r "$INSTDIR\upnp_server"
  Delete "$INSTDIR\vlc.exe"
  Delete "$INSTDIR\vlc-cache-gen.exe"
  Delete "$INSTDIR\vlc-preparser.exe"
  Delete "$INSTDIR\libvlc.dll"
  Delete "$INSTDIR\libvlccore.dll"
  Delete "$INSTDIR\vlc.ico"
  Delete "$INSTDIR\AUTHORS.txt"
  Delete "$INSTDIR\COPYING.txt"
  Delete "$INSTDIR\NEWS.txt"
  Delete "$INSTDIR\README.txt"
  Delete "$INSTDIR\THANKS.txt"
!macroend

; Windows doesn't allow to write into a program that runs. The name of the
; process is no help, the official VLC has the same.
!macro WaitUntilClosed UN
Function ${UN}WaitUntilClosed
  ${Do}
    ${IfNot} ${FileExists} "$INSTDIR\vlc.exe"
      Return
    ${EndIf}
    ClearErrors
    FileOpen $0 "$INSTDIR\vlc.exe" a
    ${IfNot} ${Errors}
      FileClose $0
      Return
    ${EndIf}
    MessageBox MB_RETRYCANCEL|MB_ICONEXCLAMATION "${NAME} is still open.$\r$\n$\r$\nClose it, then choose Retry." /SD IDCANCEL IDRETRY again
    SetErrorLevel 2
    Quit
    again:
  ${Loop}
FunctionEnd
!macroend
!insertmacro WaitUntilClosed ""
!insertmacro WaitUntilClosed "un."

Function .onInit
  ${IfNot} ${RunningX64}
  ${OrIfNot} ${AtLeastWin10}
    MessageBox MB_OK|MB_ICONSTOP "${NAME} needs a 64-bit version of Windows 10 or newer." /SD IDOK
    SetErrorLevel 2
    Quit
  ${EndIf}
FunctionEnd

; Updating removes the old plugins, so this never goes into the folder of
; another VLC.
Function CheckFolder
  ${If} ${FileExists} "$INSTDIR\vlc.exe"
  ${AndIfNot} ${FileExists} "$INSTDIR\${UNINST_EXE}"
    MessageBox MB_OK|MB_ICONEXCLAMATION "There is another VLC in this folder:$\r$\n$INSTDIR$\r$\n$\r$\nChoose a different folder." /SD IDOK
    Abort
  ${EndIf}
FunctionEnd

Function DesktopShortcut
  CreateShortCut "$DESKTOP\${NAME}.lnk" "$INSTDIR\vlc.exe"
FunctionEnd

Section "${NAME}"
  ; the page that checks it isn't shown in a silent installation
  ${If} ${Silent}
  ${AndIf} ${FileExists} "$INSTDIR\vlc.exe"
  ${AndIfNot} ${FileExists} "$INSTDIR\${UNINST_EXE}"
    SetErrorLevel 2
    Quit
  ${EndIf}
  Call WaitUntilClosed
  ${If} ${FileExists} "$INSTDIR\${UNINST_EXE}"
    DetailPrint "Removing the previous version. Your settings stay."
    !insertmacro RemoveAppFiles
  ${EndIf}

  SetOutPath "$INSTDIR"
  WriteUninstaller "$INSTDIR\${UNINST_EXE}"
  File /r /x plugins.dat "${SRC}/*"
  DetailPrint "Preparing the plugins"
  nsExec::Exec '"$INSTDIR\vlc-cache-gen.exe" "$INSTDIR\plugins"'
  Pop $0

  CreateShortCut "$SMPROGRAMS\${NAME}.lnk" "$INSTDIR\vlc.exe"

  !insertmacro ProgId Audio "Audio File (${NAME})"
  !insertmacro ProgId Video "Video File (${NAME})"
  !insertmacro ProgId Other "Playlist (${NAME})"
  !insertmacro MacroAudioExtensions AddType
  !insertmacro MacroVideoExtensions AddType
  !insertmacro MacroOtherExtensions AddType
  WriteRegStr HKCU "${APP_KEY}" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${APP_KEY}\Capabilities" "ApplicationName" "${NAME}"
  WriteRegStr HKCU "${APP_KEY}\Capabilities" "ApplicationDescription" "Unofficial version of VLC media player"
  WriteRegStr HKCU "${APP_KEY}\Capabilities" "ApplicationIcon" '"$INSTDIR\vlc.exe",0'
  WriteRegStr HKCU "Software\RegisteredApplications" "${NAME}" "${APP_KEY}\Capabilities"

  WriteRegStr HKCU "${UNINST_KEY}" "DisplayName" "${NAME}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINST_KEY}" "DisplayIcon" "$INSTDIR\vlc.exe,0"
  WriteRegStr HKCU "${UNINST_KEY}" "Publisher" "Unofficial version, not by VideoLAN"
  WriteRegStr HKCU "${UNINST_KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINST_KEY}" "UninstallString" '"$INSTDIR\${UNINST_EXE}"'
  WriteRegStr HKCU "${UNINST_KEY}" "QuietUninstallString" '"$INSTDIR\${UNINST_EXE}" /S'
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINST_KEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKCU "${UNINST_KEY}" "EstimatedSize" "$0"
  ${RefreshShellIcons}
SectionEnd

Section "un.${NAME}"
  SectionIn RO
  Call un.WaitUntilClosed
  !insertmacro RemoveAppFiles
  Delete "$SMPROGRAMS\${NAME}.lnk"
  Delete "$DESKTOP\${NAME}.lnk"
  !insertmacro MacroAudioExtensions RemoveType
  !insertmacro MacroVideoExtensions RemoveType
  !insertmacro MacroOtherExtensions RemoveType
  DeleteRegKey HKCU "Software\Classes\${ID}.Audio"
  DeleteRegKey HKCU "Software\Classes\${ID}.Video"
  DeleteRegKey HKCU "Software\Classes\${ID}.Other"
  DeleteRegValue HKCU "Software\RegisteredApplications" "${NAME}"
  DeleteRegKey HKCU "${APP_KEY}"
  DeleteRegKey HKCU "${UNINST_KEY}"
  Delete "$INSTDIR\${UNINST_EXE}"
  ${RefreshShellIcons}
SectionEnd

; not selected: settings and the media library stay for a later installation
Section /o "un.Also delete my settings and media library"
  RMDir /r "$INSTDIR\portable"
SectionEnd

Section "-un.Folder"
  ; only when nothing is left in it
  SetOutPath "$TEMP"
  RMDir "$INSTDIR"
SectionEnd
