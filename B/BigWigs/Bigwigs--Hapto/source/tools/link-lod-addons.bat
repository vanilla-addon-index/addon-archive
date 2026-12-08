@echo off
rem Makes the BigWigs raid module packs visible to the game: double-click this file.
rem
rem Each Raids\<X> folder holding a BigWigs_<X>.toc is a load-on-demand addon.
rem WoW only sees addons that are direct children of Interface\AddOns, so this
rem creates a folder junction Interface\AddOns\BigWigs_<X> -> BigWigs\Raids\<X>
rem for each pack. No admin rights and no PowerShell needed. Safe to run again;
rem restart the game afterwards (a /reload does not pick up new addon folders).

setlocal
pushd "%~dp0.."
set "BIGWIGS=%CD%"
popd
for %%A in ("%BIGWIGS%\..") do set "ADDONS=%%~fA"

if not exist "%BIGWIGS%\Raids\" (
	echo Could not find "%BIGWIGS%\Raids".
	echo Put this file in Interface\AddOns\BigWigs\tools and run it from there.
	goto :end
)

set "FAILED="
for /d %%D in ("%BIGWIGS%\Raids\*") do call :link "%%~fD" "%%~nxD"

echo.
if defined FAILED (
	echo Some packs could not be linked, see the messages above.
) else (
	echo Done. Restart the game ^(a /reload is not enough^).
)

:end
echo.
pause
endlocal
goto :eof

:link
rem %1 = full path of Raids\<X>, %2 = <X>
if not exist "%~1\BigWigs_%~2.toc" goto :eof
set "LINK=%ADDONS%\BigWigs_%~2"
if exist "%LINK%\BigWigs_%~2.toc" (
	echo ok      BigWigs_%~2
	goto :eof
)
if exist "%LINK%" (
	echo WARNING "%LINK%" already exists and is not this pack; left untouched.
	set "FAILED=1"
	goto :eof
)
mklink /J "%LINK%" "%~1" >nul
if errorlevel 1 (
	echo FAILED  BigWigs_%~2
	set "FAILED=1"
) else (
	echo linked  BigWigs_%~2 -^> %~1
)
goto :eof
