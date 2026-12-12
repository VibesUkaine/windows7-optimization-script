@echo off
setlocal EnableExtensions
title Windows 7 SP1 - privacy lockdown v5 (final)

rem ===================================================================
rem  Windows 7 SP1 x64 - telemetry / tracking lockdown, version 5
rem  - Preserves native Windows apps, offline games, and Explorer.
rem  - Completely hides Windows Update from Control Panel, disables
rem    wuauserv, and sets BITS to manual safely.
rem  - Disables additional non-essential background services safely.
rem ===================================================================

fsutil dirty query %systemdrive% >nul 2>&1
if errorlevel 1 (
  echo.
  echo  This script must be run as Administrator.
  echo  Right click the file and choose "Run as administrator".
  echo.
  pause
  exit /b 1
)

set "HERE=%~dp0"
set "LOG=%HERE%privacy_log.txt"
set "HOSTS=%SystemRoot%\System32\drivers\etc\hosts"
set "PREVLIST="
echo ---- v5 run started %date% %time% >> "%LOG%"

set "INDOMAIN=0"
wmic computersystem get partofdomain 2>nul | find /i "TRUE" >nul && set "INDOMAIN=1"

echo.
echo ==== Windows 7 privacy lockdown v5 (Final) ====
echo Standard programs and offline games stay intact.
echo Windows Update will be disabled and hidden from Control Panel.
choice /c YN /n /m "Start now? [Y/N] "
if errorlevel 2 exit /b 0

rem ------------------------------------------------------------------
rem 0. safety net
rem ------------------------------------------------------------------
echo.
echo [0/10] Restore point and backups...
wmic.exe /Namespace:\\root\default Path SystemRestore Call CreateRestorePoint "Before privacy lockdown v5", 100, 7 2>&1 | find "ReturnValue = 0" >nul
if errorlevel 1 (
  echo   WARNING: the restore point was NOT created - System Protection may be off.
  choice /c YN /n /m "  Continue without a restore point? [Y/N] "
  if errorlevel 2 exit /b 1
) else (
  echo   restore point created
)
if not exist "%HERE%backup_HKLM_Policies.reg" reg export "HKLM\SOFTWARE\Policies" "%HERE%backup_HKLM_Policies.reg" >nul 2>&1
if not exist "%HERE%backup_Services.reg" reg export "HKLM\SYSTEM\CurrentControlSet\Services" "%HERE%backup_Services.reg" >nul 2>&1
if not exist "%HERE%hosts.backup" copy "%HOSTS%" "%HERE%hosts.backup" >nul 2>&1

rem ------------------------------------------------------------------
rem 1. standard programs and games back to normal
rem ------------------------------------------------------------------
echo.
echo [1/10] Standard programs and games check...

echo   Windows features: offline games on, online games off...
dism /online /Enable-Feature /FeatureName:InboxGames /NoRestart >> "%LOG%" 2>&1
for %%G in (Solitaire SpiderSolitaire Hearts FreeCell Minesweeper PurblePlace Chess Shanghai) do dism /online /Enable-Feature /FeatureName:%%G /NoRestart >> "%LOG%" 2>&1
for %%G in ("Internet Backgammon" "Internet Checkers" "Internet Spades" "Internet Games" "More Games") do dism /online /Disable-Feature /FeatureName:%%G /NoRestart >> "%LOG%" 2>&1

findstr /c:"TurnOffSidebar = 1" "%LOG%" >nul 2>&1
if not errorlevel 1 (
  echo   desktop gadgets were switched off earlier - switching them on again
  dism /online /Enable-Feature /FeatureName:WindowsGadgetPlatform /NoRestart >> "%LOG%" 2>&1
)

call :dd "HKLM\SOFTWARE\Policies\Microsoft\Windows\GameUX" ListRecentlyPlayed
call :dd "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" NoStartMenuMyGames
call :dd "HKLM\SOFTWARE\Windows\CurrentVersion\Policies\Explorer" NoStartMenuMyGames
call :dw "HKCU\Microsoft\Windows\CurrentVersion\Explorer\Advanced" Start_ShowMyGames 1

call :dd "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" DisableUAR
call :dd "HKLM\SOFTWARE\Policies\Microsoft\WindowsMediaPlayer" PreventCDDVDMetadataRetrieval
call :dd "HKLM\SOFTWARE\Policies\Microsoft\WindowsMediaPlayer" PreventMusicFileMetadataRetrieval
call :dd "HKLM\SOFTWARE\Policies\Microsoft\WindowsMediaPlayer" PreventRadioPresetsRetrieval
call :dd "HKLM\SOFTWARE\Policies\Microsoft\WMDRM" DisableOnline
call :dd "HKLM\SOFTWARE\Policies\Microsoft\Assistance\Client\1.0" NoOnlineAssist
call :dd "HKLM\SOFTWARE\Policies\Microsoft\Assistance\Client\1.0" NoActiveHelp
call :dd "HKLM\SOFTWARE\Policies\Microsoft\Windows\Sidebar" TurnOffSidebar
call :dd "HKLM\SOFTWARE\Policies\Microsoft\Windows\Sidebar" TurnOffUserInstalledGadgets

findstr /c:"fAllowToGetHelp = 0" "%LOG%" >nul 2>&1
if not errorlevel 1 call :dw "HKLM\SYSTEM\CurrentControlSet\Control\Remote Assistance" fAllowToGetHelp 1

echo   returning services that an earlier run switched off...
for /f "tokens=1,2,3,4" %%A in ('findstr /b /c:"service " "%LOG%" 2^>nul') do if "%%C"=="was" call :remember %%B %%D
if defined PREVLIST for %%S in (%PREVLIST%) do call :restoresvc %%S

rem ------------------------------------------------------------------
rem 2. telemetry / "Get Windows 10" updates (only those that are installed)
rem ------------------------------------------------------------------
echo.
echo [2/10] Removing telemetry updates (can take a few minutes)...
for %%K in (3022345 3068708 3075249 3080149 2952664 3021917 2990214 3035583 3123862 3150513 2977759 971033) do call :rmkb %%K

rem ------------------------------------------------------------------
rem 3. telemetry services: stop + disable, then delete add-ons
rem ------------------------------------------------------------------
echo.
echo [3/10] Telemetry services...
for %%S in (DiagTrack dmwappushservice WerSvc wercplsupport PcaSvc) do call :svcoff %%S
ping -n 4 127.0.0.1 >nul
for %%S in (DiagTrack dmwappushservice) do call :svcdel %%S

rem ------------------------------------------------------------------
rem 4. scheduled tasks: disable, then delete
rem ------------------------------------------------------------------
echo.
echo [4/10] Removing telemetry scheduled tasks...
for %%T in (
  "\Microsoft\Windows\Application Experience\AitAgent"
  "\Microsoft\Windows\Application Experience\ProgramDataUpdater"
  "\Microsoft\Windows\Application Experience\Microsoft Compatibility Appraiser"
  "\Microsoft\Windows\Application Experience\StartupAppTask"
  "\Microsoft\Windows\Autochk\Proxy"
  "\Microsoft\Windows\Customer Experience Improvement Program\Consolidator"
  "\Microsoft\Windows\Customer Experience Improvement Program\KernelCeipTask"
  "\Microsoft\Windows\Customer Experience Improvement Program\UsbCeip"
  "\Microsoft\Windows\Customer Experience Improvement Program\BthSQM"
  "\Microsoft\Windows\Customer Experience Improvement Program\OptinNotification"
  "\Microsoft\Windows\DiskDiagnostic\Microsoft-Windows-DiskDiagnosticDataCollector"
  "\Microsoft\Windows\NetTrace\GatherNetworkInfo"
  "\Microsoft\Windows\PI\Sqm-Tasks"
  "\Microsoft\Windows\RAC\RacTask"
  "\Microsoft\Windows\Windows Error Reporting\QueueReporting"
  "\Microsoft\Office\OfficeTelemetryAgentFallBack"
  "\Microsoft\Office\OfficeTelemetryAgentFallBack2016"
  "\Microsoft\Office\OfficeTelemetryAgentLogOn"
  "\Microsoft\Office\OfficeTelemetryAgentLogOn2016"
) do (
  schtasks /query /tn %%T >nul 2>&1
  if not errorlevel 1 (
    schtasks /change /tn %%T /disable >nul 2>&1
    schtasks /delete /tn %%T /f >nul 2>&1
    echo   task removed: %%~T
  )
)
for /f "tokens=1 delims=," %%G in ('schtasks /query /fo csv /nh 2^>nul ^| findstr /i /l "\gwx"') do (
  schtasks /change /tn %%G /disable >nul 2>&1
  schtasks /delete /tn %%G /f >nul 2>&1
  echo   task removed: %%~G
)

rem ------------------------------------------------------------------
rem 5. registry policies
rem ------------------------------------------------------------------
echo.
echo [5/10] Writing policy values to the registry...

call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\DataCollection" AllowTelemetry 0
call :dw "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection" AllowTelemetry 0

call :dw "HKLM\SOFTWARE\Policies\Microsoft\SQMClient\Windows" CEIPEnable 0

call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" AITEnable 0
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" DisableInventory 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\AppCompat" DisablePCA 1

call :dw "HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting" Disabled 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting" Disabled 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting" DontSendAdditionalData 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\PCHealth\ErrorReporting" DoReport 0

call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\Registration Wizard Control" NoRegistration 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers" DisableWebPnPDownload 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows NT\Printers" DisableHTTPPrinting 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\HandwritingErrorReports" PreventHandwritingErrorReports 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\TabletPC" PreventHandwritingDataSharing 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\DriverSearching" DontSearchWindowsUpdate 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\DriverSearching" DontPromptForWindowsUpdate 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\CurrentVersion\Device Metadata" PreventDeviceMetadataFromNetwork 1

call :dw "HKLM\SOFTWARE\Policies\Microsoft\Assistance\Client\1.0" NoImplicitFeedback 1

call :dw "HKLM\SOFTWARE\Policies\Microsoft\WindowsMediaPlayer" DisableAutoUpdate 1
call :dw "HKCU\Software\Microsoft\MediaPlayer\Preferences" UsageTracking 0

call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\GameUX" DownloadGameInfo 0
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\GameUX" GameUpdateOptions 0

call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors" DisableLocation 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors" DisableLocationScripting 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Internet Explorer\Suggested Sites" Enabled 0

call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet" SpyNetReporting 0
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet" SubmitSamplesConsent 2
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Microsoft Antimalware\SpyNet" SpyNetReporting 0
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Microsoft Antimalware\SpyNet" SubmitSamplesConsent 2
call :dw "HKLM\SOFTWARE\Policies\Microsoft\MRT" DontReportInfectionInformation 1

call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\Gwx" DisableGwx 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" DisableOSUpgrade 1
call :dw "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\OSUpgrade" ReservationsAllowed 0

for %%A in (AutoLogger-Diagtrack-Listener SQMLogger) do (
  reg query "HKLM\SYSTEM\CurrentControlSet\Control\WMI\AutoLogger\%%A" >nul 2>&1
  if not errorlevel 1 call :dw "HKLM\SYSTEM\CurrentControlSet\Control\WMI\AutoLogger\%%A" Start 0
)

reg add "HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\CompatTelRunner.exe" /v Debugger /t REG_SZ /d "%SystemRoot%\System32\taskkill.exe" /f >nul 2>&1

rem ------------------------------------------------------------------
rem 6. purge data that telemetry already collected, switch the logs off
rem ------------------------------------------------------------------
echo.
echo [6/10] Purging collected telemetry data and logs...
call :purge "%ProgramData%\Microsoft\Diagnosis"
call :purge "%ProgramData%\Microsoft\Windows\Sqm"
call :purge "%ProgramData%\Microsoft\Windows\WER\ReportQueue"
call :purge "%ProgramData%\Microsoft\Windows\WER\ReportArchive"
call :purge "%ProgramData%\Microsoft\Windows\WER\Temp"
call :purge "%LocalAppData%\Microsoft\Windows\WER"
del /f /q "%SystemRoot%\AppCompat\Programs\RecentFileCache.bcf" >nul 2>&1
for %%L in (
  "Microsoft-Windows-Application-Experience/Program-Telemetry"
  "Microsoft-Windows-Application-Experience/Program-Inventory"
  "Microsoft-Windows-Application-Experience/Program-Compatibility-Assistant"
  "Microsoft-Windows-Application-Experience/Program-Compatibility-Troubleshooter"
) do (
  wevtutil sl %%L /e:false >nul 2>&1
  wevtutil cl %%L >nul 2>&1
)

rem ------------------------------------------------------------------
rem 7. IPv6 tunnels, firewall rules, hosts file
rem ------------------------------------------------------------------
echo.
echo [7/10] Teredo / 6to4 / ISATAP off, firewall block rules, hosts file...
netsh interface teredo set state disabled >> "%LOG%" 2>&1
netsh interface 6to4 set state disabled >> "%LOG%" 2>&1
netsh interface isatap set state disabled >> "%LOG%" 2>&1

for %%S in (DiagTrack dmwappushservice WerSvc) do call :fwsvc %%S
for %%P in (CompatTelRunner.exe wsqmcons.exe wermgr.exe WerFault.exe) do call :fwprg "%SystemRoot%\System32\%%P"

findstr /c:"privacy-lockdown begin" "%HOSTS%" >nul 2>&1
if not errorlevel 1 (
  echo   hosts block already present, skipping
  goto :after_hosts
)
attrib -r "%HOSTS%" >nul 2>&1
echo.>> "%HOSTS%"
echo # privacy-lockdown begin>> "%HOSTS%"
for %%D in (
  vortex.data.microsoft.com
  vortex-win.data.microsoft.com
  vortex-sandbox.data.microsoft.com
  settings-sandbox.data.microsoft.com
  telecommand.telemetry.microsoft.com
  telecommand.telemetry.microsoft.com.nsatc.net
  oca.telemetry.microsoft.com
  oca.telemetry.microsoft.com.nsatc.net
  oca.microsoft.com
  sqm.telemetry.microsoft.com
  sqm.telemetry.microsoft.com.nsatc.net
  sqm.microsoft.com
  watson.telemetry.microsoft.com
  watson.telemetry.microsoft.com.nsatc.net
  watson.ppe.telemetry.microsoft.com
  watson.microsoft.com
  watson.live.com
  survey.watson.microsoft.com
  telemetry.microsoft.com
  telemetry.appex.bing.net
  telemetry.urs.microsoft.com
  df.telemetry.microsoft.com
  wes.df.telemetry.microsoft.com
  reports.wes.df.telemetry.microsoft.com
  services.wes.df.telemetry.microsoft.com
  sqm.df.telemetry.microsoft.com
  choice.microsoft.com
  choice.microsoft.com.nsatc.net
  statsfe1.ws.microsoft.com
  statsfe2.ws.microsoft.com
  compatexchange.cloudapp.net
  diagnostics.support.microsoft.com
  corp.sts.microsoft.com
  feedback.windows.com
  feedback.microsoft-hohm.com
  feedback.search.microsoft.com
  i1.services.social.microsoft.com
  i1.services.social.microsoft.com.nsatc.net
) do echo 0.0.0.0 %%D>> "%HOSTS%"
echo # privacy-lockdown end>> "%HOSTS%"
ipconfig /flushdns >nul 2>&1
:after_hosts

rem ------------------------------------------------------------------
rem 8. services that no standard program needs (safely disabled)
rem ------------------------------------------------------------------
echo.
echo [8/10] Switching off unnecessary background services...
if "%INDOMAIN%"=="1" goto :svc_domain
for %%S in (
  idsvc napagent hkmsvc AppMgmt RpcLocator NetTcpPortSharing UI0Detect KtmRm MSDTC
  sacsvr AppIDSvc BDESVC SNMPTRAP WinRM RemoteRegistry RemoteAccess ALG iphlpsvc
  HomeGroupListener HomeGroupProvider SensrSvc TabletInputService WbioSrvc
  Mcx2Svc ehRecvr ehSched PeerDistSvc p2psvc p2pimsvc PNRPsvc
  CertPropSvc SCardSvr SCPolicySvc TrkWks CscService WMPNetworkSvc
) do call :svccfg %%S
goto :svc_done
:svc_domain
echo   This PC is joined to a domain - service cleanup skipped.
:svc_done

rem ------------------------------------------------------------------
rem 9. Hard-disable Windows Update and hide it from Control Panel
rem ------------------------------------------------------------------
echo.
echo [9/10] Disabling and hiding Windows Update completely...

call :svcoff wuauserv
call :svcman BITS

call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" NoAutoUpdate 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU" AUOptions 1
call :dw "HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate" DisableWindowsUpdateAccess 1
call :dw "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\WindowsUpdate" DisableWindowsUpdateAccess 1

call :dw "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer" DisallowCpl 1
call :ds "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\DisallowCpl" "1" "{36eef7db-88ad-4e81-ad49-0e313f0c35f8}"
call :ds "HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer\DisallowCpl" "2" "Microsoft.WindowsUpdate"

call :dw "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer" DisallowCpl 1
call :ds "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer\DisallowCpl" "1" "{36eef7db-88ad-4e81-ad49-0e313f0c35f8}"
call :ds "HKCU\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer\DisallowCpl" "2" "Microsoft.WindowsUpdate"

for %%U in (
  "\Microsoft\Windows\WindowsUpdate\AUStart"
  "\Microsoft\Windows\WindowsUpdate\AUScheduledInstall"
  "\Microsoft\Windows\WindowsUpdate\AUSessionConnect"
  "\Microsoft\Windows\WindowsUpdate\Scheduled Start"
) do (
  schtasks /query /tn %%U >nul 2>&1
  if not errorlevel 1 (
    schtasks /change /tn %%U /disable >nul 2>&1
    echo   WU task disabled: %%~U
  )
)

echo.
choice /c YN /n /m "  Turn OFF the connectivity probe to msftncsi.com? Tray icon may then show no access. [Y/N] "
if errorlevel 2 (
  call :dd "HKLM\SYSTEM\CurrentControlSet\services\NlaSvc\Parameters\Internet" EnableActiveProbing
) else (
  call :dw "HKLM\SYSTEM\CurrentControlSet\services\NlaSvc\Parameters\Internet" EnableActiveProbing 0
)

choice /c YN /n /m "  Use pool.ntp.org instead of time.windows.com for clock sync? [Y/N] "
if not errorlevel 2 call :setntp

rem ------------------------------------------------------------------
rem 10. finish
rem ------------------------------------------------------------------
echo.
echo [10/10] Done. Details: %LOG%
choice /c YN /n /m "Reboot now? [Y/N] "
if not errorlevel 2 shutdown /r /t 15 /c "Privacy lockdown v5: rebooting"
if errorlevel 2 pause
endlocal
exit /b 0

rem ===================================================================
rem  helper routines
rem ===================================================================

:rmkb
wmic qfe where "HotFixID='KB%~1'" get HotFixID 2>nul | find "KB%~1" >nul
if errorlevel 1 goto :eof
echo   removing KB%~1 ...
echo removing KB%~1 >> "%LOG%"
start /wait "" wusa.exe /uninstall /kb:%~1 /quiet /norestart
goto :eof

:svcoff
sc query %~1 >nul 2>&1
if errorlevel 1 goto :eof
sc stop %~1 >nul 2>&1
sc config %~1 start= disabled >nul 2>&1
echo   service %~1 : stopped and disabled
echo service %~1 stopped and disabled >> "%LOG%"
goto :eof

:svcman
sc query %~1 >nul 2>&1
if errorlevel 1 goto :eof
sc config %~1 start= demand >nul 2>&1
echo   service %~1 : set to manual
echo service %~1 set to manual >> "%LOG%"
goto :eof

:svcdel
sc query %~1 >nul 2>&1
if errorlevel 1 goto :eof
sc delete %~1 >nul 2>&1
echo   service %~1 : deleted
echo service %~1 deleted >> "%LOG%"
goto :eof

:svccfg
sc query %~1 >nul 2>&1
if errorlevel 1 goto :eof
for /f "tokens=3,4" %%A in ('sc qc %~1 ^| find "START_TYPE"') do echo service %~1 was %%A %%B >> "%LOG%"
sc config %~1 start= disabled >nul 2>&1
if errorlevel 1 (echo   service %~1 : FAILED) else (echo   service %~1 : disabled)
goto :eof

:remember
if "%~2"=="4" goto :eof
if defined PREV_%~1 goto :eof
set "PREV_%~1=%~2"
set "PREVLIST=%PREVLIST% %~1"
goto :eof

:restoresvc
sc query %~1 >nul 2>&1
if errorlevel 1 goto :eof
call set "PT=%%PREV_%~1%%"
if "%PT%"=="2" sc config %~1 start= auto >nul 2>&1
if "%PT%"=="3" sc config %~1 start= demand >nul 2>&1
if "%PT%"=="2" echo   service %~1 : back to automatic
if "%PT%"=="3" echo   service %~1 : back to manual
goto :eof

:dw
reg add "%~1" /v "%~2" /t REG_DWORD /d %~3 /f >nul 2>&1
if errorlevel 1 (echo FAILED  %~1 : %~2 >> "%LOG%") else (echo ok      %~1 : %~2 = %~3 >> "%LOG%")
goto :eof

:ds
reg add "%~1" /v "%~2" /t REG_SZ /d "%~3" /f >nul 2>&1
if errorlevel 1 (echo FAILED  %~1 : %~2 >> "%LOG%") else (echo ok      %~1 : %~2 = %~3 >> "%LOG%")
goto :eof

:dd
reg delete "%~1" /v "%~2" /f >nul 2>&1
if not errorlevel 1 echo deleted %~1 : %~2 >> "%LOG%"
goto :eof

:fwsvc
netsh advfirewall firewall delete rule name="Privacy block service %~1" >nul 2>&1
netsh advfirewall firewall add rule name="Privacy block service %~1" dir=out action=block service="%~1" enable=yes >> "%LOG%" 2>&1
goto :eof

:fwprg
netsh advfirewall firewall delete rule name="Privacy block %~nx1" >nul 2>&1
netsh advfirewall firewall add rule name="Privacy block %~nx1" dir=out action=block program="%~1" enable=yes >> "%LOG%" 2>&1
goto :eof

:purge
if not exist "%~1" goto :eof
del /f /s /q "%~1\*" >nul 2>&1
for /d %%X in ("%~1\*") do rd /s /q "%%~X" >nul 2>&1
echo   purged: %~1
goto :eof

:setntp
reg add "HKLM\SYSTEM\CurrentControlSet\services\W32Time\Parameters" /v Type /t REG_SZ /d NTP /f >nul 2>&1
reg add "HKLM\SYSTEM\CurrentControlSet\services\W32Time\Parameters" /v NtpServer /t REG_SZ /d "0.pool.ntp.org,0x9 1.pool.ntp.org,0x9 2.pool.ntp.org,0x9" /f >nul 2>&1
net stop w32time >nul 2>&1
net start w32time >nul 2>&1
w32tm /resync /force >nul 2>&1
echo time sync switched to pool.ntp.org >> "%LOG%"
goto :eof