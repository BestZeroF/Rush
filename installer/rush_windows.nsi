!include "MUI2.nsh"

Name "Rush"
OutFile "..\builds\installers\Rush_Setup_Windows.exe"
InstallDir "$LOCALAPPDATA\Programs\Rush"
RequestExecutionLevel user

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "Spanish"

Section "Instalar Rush"
  SetOutPath "$INSTDIR"
  File "..\builds\windows\Rush.exe"
  WriteUninstaller "$INSTDIR\Uninstall.exe"

  CreateDirectory "$SMPROGRAMS\Rush"
  CreateShortcut "$SMPROGRAMS\Rush\Rush.lnk" "$INSTDIR\Rush.exe"
  CreateShortcut "$SMPROGRAMS\Rush\Desinstalar Rush.lnk" "$INSTDIR\Uninstall.exe"
  CreateShortcut "$DESKTOP\Rush.lnk" "$INSTDIR\Rush.exe"
SectionEnd

Section "Uninstall"
  Delete "$DESKTOP\Rush.lnk"
  Delete "$SMPROGRAMS\Rush\Rush.lnk"
  Delete "$SMPROGRAMS\Rush\Desinstalar Rush.lnk"
  RMDir "$SMPROGRAMS\Rush"
  Delete "$INSTDIR\Rush.exe"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd