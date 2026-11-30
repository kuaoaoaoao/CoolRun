; CoolRun for Windows —— NSIS 安装包脚本
;
; 设计取舍：
;   · RequestExecutionLevel user —— 装到 %LOCALAPPDATA%\Programs，不弹 UAC。
;     托盘小工具为了装个自己还要管理员权限，用户会直接关掉安装程序。
;   · 卸载时清掉开机自启的注册表值，否则卸完重启会报「找不到文件」。
;   · 用户数据（%APPDATA%\CoolRun）默认保留，单独问一次再删。
;
; 用法（在 Windows 上，或装了 makensis 的机器上）：
;   makensis /DVERSION=0.1.0 CoolRun.nsi

Unicode true

!include "MUI2.nsh"
!include "FileFunc.nsh"
!include "LogicLib.nsh"

!ifndef VERSION
  !define VERSION "0.1.0"
!endif

!define APP_NAME "CoolRun"
!define APP_PUBLISHER "CoolRun"
!define APP_EXE "CoolRun.exe"
!define APP_REGKEY "Software\CoolRun"
!define RUN_REGKEY "Software\Microsoft\Windows\CurrentVersion\Run"

!define SOURCE_DIR "../dist/win-x64"

Name "${APP_NAME}"
BrandingText "${APP_NAME} ${VERSION}"
OutFile "../dist/${APP_NAME}-Setup-${VERSION}.exe"
InstallDir "$LOCALAPPDATA\Programs\${APP_NAME}"
InstallDirRegKey HKCU "${APP_REGKEY}" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma

VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=2052 "ProductName" "${APP_NAME}"
VIAddVersionKey /LANG=2052 "FileDescription" "CoolRun 菜单栏工具（Windows 版）"
VIAddVersionKey /LANG=2052 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=2052 "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=2052 "LegalCopyright" "${APP_PUBLISHER}"

!define MUI_ABORTWARNING
!define MUI_ICON "../Assets/icon.ico"
!define MUI_UNICON "../Assets/icon.ico"
!define MUI_FINISHPAGE_RUN "$INSTDIR\${APP_EXE}"
!define MUI_FINISHPAGE_RUN_TEXT "立即启动 CoolRun"
!define MUI_FINISHPAGE_LINK "查看使用说明"
!define MUI_FINISHPAGE_LINK_LOCATION "https://github.com/"

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES

!insertmacro MUI_LANGUAGE "SimpChinese"
!insertmacro MUI_LANGUAGE "English"

; ---------- 安装 ----------

Section "CoolRun" SEC_MAIN
  SectionIn RO
  SetOutPath "$INSTDIR"
  SetOverwrite try

  ; 单文件 exe + Avalonia 的四个原生库，缺一个都起不来
  File "${SOURCE_DIR}/${APP_EXE}"
  File "${SOURCE_DIR}/av_libglesv2.dll"
  File "${SOURCE_DIR}/libHarfBuzzSharp.dll"
  File "${SOURCE_DIR}/libSkiaSharp.dll"

  WriteUninstaller "$INSTDIR\Uninstall.exe"

  WriteRegStr HKCU "${APP_REGKEY}" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${APP_REGKEY}" "Version" "${VERSION}"

  ; 卸载信息：控制面板「应用和功能」里能看到
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_NAME}" "DisplayName" "${APP_NAME}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_NAME}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_NAME}" "DisplayIcon" "$INSTDIR\${APP_EXE}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_NAME}" "Publisher" "${APP_PUBLISHER}"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_NAME}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_NAME}" "NoModify" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_NAME}" "NoRepair" 1

  ; 装在盘上的体积（控制面板「应用和功能」里的「大小」列）。
  ; 原本用 ${GetSize} 在安装时现算，但那个宏在非 Windows 的编译机上会让
  ; makensis 段错误，而我们要在 Linux 容器里交叉打包 —— 所以改成编译期传入。
  !ifdef DIST_SIZE_KB
    WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_NAME}" "EstimatedSize" ${DIST_SIZE_KB}
  !endif

  CreateDirectory "$SMPROGRAMS\${APP_NAME}"
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}"
  CreateShortCut "$SMPROGRAMS\${APP_NAME}\卸载 ${APP_NAME}.lnk" "$INSTDIR\Uninstall.exe"
SectionEnd

Section "桌面快捷方式" SEC_DESKTOP
  CreateShortCut "$DESKTOP\${APP_NAME}.lnk" "$INSTDIR\${APP_EXE}"
SectionEnd

; ---------- 卸载 ----------

Section "Uninstall"
  ; 先清开机自启，再删文件——顺序反了会留下指向不存在路径的启动项
  DeleteRegValue HKCU "${RUN_REGKEY}" "${APP_NAME}"

  Delete "$SMPROGRAMS\${APP_NAME}\${APP_NAME}.lnk"
  Delete "$SMPROGRAMS\${APP_NAME}\卸载 ${APP_NAME}.lnk"
  RMDir "$SMPROGRAMS\${APP_NAME}"
  Delete "$DESKTOP\${APP_NAME}.lnk"

  Delete "$INSTDIR\${APP_EXE}"
  Delete "$INSTDIR\av_libglesv2.dll"
  Delete "$INSTDIR\libHarfBuzzSharp.dll"
  Delete "$INSTDIR\libSkiaSharp.dll"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"

  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APP_NAME}"
  DeleteRegKey HKCU "${APP_REGKEY}"

  ; 用户数据单独问，默认不删
  MessageBox MB_YESNO|MB_ICONQUESTION "是否同时删除本机保存的设置、笔记和剪贴板历史？$\n$\n选择「否」会保留数据，重新安装后继续用。" \
    /SD IDNO IDNO skip_data
    RMDir /r "$APPDATA\${APP_NAME}"
  skip_data:
SectionEnd

Function .onInit
  ; 已经装过就静默覆盖，别让用户先手动卸一遍
  ReadRegStr $0 HKCU "${APP_REGKEY}" "InstallDir"
  ${If} $0 != ""
    StrCpy $INSTDIR $0
  ${EndIf}
FunctionEnd
