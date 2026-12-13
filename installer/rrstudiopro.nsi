; RR Studio Pro installer (NSIS). Built by scripts/package-windows.sh with:
;   makensis -DVERSION=.. -DSRCDIR=.. -DOUTFILE=.. -DICON=.. -DLICENSEFILE=.. [-DPACKDIR=..] rrstudiopro.nsi
Unicode true
!include "MUI2.nsh"
!define APP "RR Studio Pro"
!define REGKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\RRStudioPro"
Name "${APP}"
OutFile "${OUTFILE}"
InstallDir "$PROGRAMFILES64\RR Studio Pro"
InstallDirRegKey HKLM "${REGKEY}" "InstallLocation"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
BrandingText "RR Infratech Solutions"
VIProductVersion "${VERSION}.0.0"
VIAddVersionKey "ProductName" "${APP}"
VIAddVersionKey "CompanyName" "RR Infratech Solutions"
VIAddVersionKey "FileDescription" "${APP} setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "LegalCopyright" "RR Infratech Solutions. Free software built on Ardour (GPL)"
!define MUI_ICON "${ICON}"
!define MUI_UNICON "${ICON}"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "Install RR Studio Pro"
!define MUI_WELCOMEPAGE_TEXT "RR Studio Pro is a professional recording, mixing and mastering studio by RR Infratech Solutions, with Indian instruments in the RR Sound Library.$\r$\n$\r$\nIt is free software built on Ardour (GPL). The source code is at github.com/sukesha88-dev/rr-studio-pro."
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_LICENSE "${LICENSEFILE}"
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\RR Studio Pro.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Start RR Studio Pro"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

; a 64-bit program: use the 64-bit registry (otherwise Windows redirects to WOW6432Node)
Function .onInit
  SetRegView 64
FunctionEnd
Function un.onInit
  SetRegView 64
FunctionEnd

Section "RR Studio Pro (required)" SecMain
  SectionIn RO
  SetOutPath "$INSTDIR"
  File /r "${SRCDIR}\*.*"
  WriteUninstaller "$INSTDIR\Uninstall RR Studio Pro.exe"
  CreateDirectory "$SMPROGRAMS\RR Studio Pro"
  CreateShortcut "$SMPROGRAMS\RR Studio Pro\RR Studio Pro.lnk" "$INSTDIR\RR Studio Pro.exe"
  CreateShortcut "$SMPROGRAMS\RR Studio Pro\RR Sound Library.lnk" "$INSTDIR\share\soundpack\indian"
  CreateShortcut "$SMPROGRAMS\RR Studio Pro\Uninstall RR Studio Pro.lnk" "$INSTDIR\Uninstall RR Studio Pro.exe"
  WriteRegStr HKLM "${REGKEY}" "DisplayName" "${APP}"
  WriteRegStr HKLM "${REGKEY}" "Publisher" "RR Infratech Solutions"
  WriteRegStr HKLM "${REGKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKLM "${REGKEY}" "DisplayIcon" "$INSTDIR\RR Studio Pro.exe"
  WriteRegStr HKLM "${REGKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${REGKEY}" "UninstallString" '"$INSTDIR\Uninstall RR Studio Pro.exe"'
  WriteRegStr HKLM "${REGKEY}" "URLInfoAbout" "https://github.com/sukesha88-dev/rr-studio-pro"
  WriteRegDWORD HKLM "${REGKEY}" "NoModify" 1
  WriteRegDWORD HKLM "${REGKEY}" "NoRepair" 1
SectionEnd

Section "Desktop shortcut" SecDesk
  CreateShortcut "$DESKTOP\RR Studio Pro.lnk" "$INSTDIR\RR Studio Pro.exe"
SectionEnd

!ifdef PACKDIR
Section "RR Sound Pack plugins (VST3: synths, sampler, pro EQ, reverb)" SecPack
  SetOutPath "$COMMONFILES64\VST3"
  File /nonfatal /r "${PACKDIR}\vst3\*.*"
  SetOutPath "$INSTDIR\lib\lv2"
  File /nonfatal /r "${PACKDIR}\lv2\*.*"
SectionEnd
!endif

Section "Uninstall"
  Delete "$DESKTOP\RR Studio Pro.lnk"
  RMDir /r "$SMPROGRAMS\RR Studio Pro"
  RMDir /r "$INSTDIR"
  DeleteRegKey HKLM "${REGKEY}"
SectionEnd
