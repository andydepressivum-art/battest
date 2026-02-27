@echo off
setlocal EnableExtensions EnableDelayedExpansion

rem ================================================================
rem  Snake in reiner Windows-Batch (eine einzelne .bat-Datei)
rem  - Steuerung mit Pfeiltasten (über eingebettetes PowerShell-Polling)
rem  - Kein hartes "cls" im Game-Loop, stattdessen Cursor-Reset per ANSI
rem  - Schlange wächst bei Food, Kollision beendet das Spiel
rem ================================================================

rem --- Spielfeldgröße (Innenbereich ohne Rahmen) ------------------
set "W=30"
set "H=18"

rem --- Takt des Spiels in Millisekunden ---------------------------
set "TICK_MS=90"

rem --- ESC-Zeichen für ANSI-Sequenzen besorgen --------------------
for /f %%E in ('echo prompt $E^| cmd') do set "ESC=%%E"

rem --- Konsolenfenster passend einstellen (etwas Puffer für Score) --
set /a CON_W=W+2
set /a CON_H=H+5
mode con cols=!CON_W! lines=!CON_H! >nul 2>&1

rem --- Cursor ausblenden, damit es ruhiger wirkt -------------------
<nul set /p "=!ESC![?25l"

rem --- Startzustand der Schlange -----------------------------------
set "LEN=4"
set /a sx1=W/2, sy1=H/2
set /a sx2=sx1-1, sy2=sy1
set /a sx3=sx2-1, sy3=sy1
set /a sx4=sx3-1, sy4=sy1

rem Richtung: 1=rechts, 2=links, 3=hoch, 4=runter
set "DIR=1"
set "SCORE=0"
set "GAMEOVER="

call :SpawnFood

rem --- Einmal Bildschirm löschen und Home setzen -------------------
<nul set /p "=!ESC![2J!ESC![H"

:GAME_LOOP
call :ReadKey !TICK_MS!

rem Richtung nur ändern, wenn nicht direkt 180° gedreht wird
if /i "!KEY!"=="U" if not "!DIR!"=="4" set "DIR=3"
if /i "!KEY!"=="D" if not "!DIR!"=="3" set "DIR=4"
if /i "!KEY!"=="L" if not "!DIR!"=="1" set "DIR=2"
if /i "!KEY!"=="R" if not "!DIR!"=="2" set "DIR=1"

set /a nx=sx1, ny=sy1
if "!DIR!"=="1" set /a nx+=1
if "!DIR!"=="2" set /a nx-=1
if "!DIR!"=="3" set /a ny-=1
if "!DIR!"=="4" set /a ny+=1

rem --- Wandkollision prüfen ----------------------------------------
if !nx! lss 1 set "GAMEOVER=1"
if !nx! gtr !W! set "GAMEOVER=1"
if !ny! lss 1 set "GAMEOVER=1"
if !ny! gtr !H! set "GAMEOVER=1"

rem --- Selbstkollision prüfen --------------------------------------
if not defined GAMEOVER (
  for /l %%S in (1,1,!LEN!) do (
    if !sx%%S!==!nx! if !sy%%S!==!ny! set "GAMEOVER=1"
  )
)

if defined GAMEOVER goto :END_GAME

rem Altes Schwanzende merken (für Wachstum)
set "oldTailX=!sx%LEN%!"
set "oldTailY=!sy%LEN%!"

rem --- Körper nach hinten schieben ---------------------------------
for /l %%I in (!LEN!,-1,2) do (
  set /a J=%%I-1
  for %%K in (!J!) do (
    set "sx%%I=!sx%%K!"
    set "sy%%I=!sy%%K!"
  )
)

set "sx1=!nx!"
set "sy1=!ny!"

rem --- Food gefressen? ---------------------------------------------
if !nx!==!foodX! if !ny!==!foodY! (
  set /a LEN+=1
  set /a SCORE+=10
  set "sx!LEN!=!oldTailX!"
  set "sy!LEN!=!oldTailY!"
  call :SpawnFood
)

call :Render

goto :GAME_LOOP

:Render
rem Cursor nur nach oben setzen (kein cls), dadurch weniger Flackern
<nul set /p "=!ESC![H"

set "top=+"
for /l %%I in (1,1,!W!) do set "top=!top!-"
set "top=!top!+"
echo(!top!

for /l %%Y in (1,1,!H!) do (
  set "line=|"
  for /l %%X in (1,1,!W!) do (
    set "ch= "
    if %%X==!foodX! if %%Y==!foodY! set "ch=*"
    for /l %%S in (1,1,!LEN!) do (
      if !sx%%S!==%%X if !sy%%S!==%%Y (
        if %%S==1 (
          set "ch=@"
        ) else (
          set "ch=o"
        )
      )
    )
    set "line=!line!!ch!"
  )
  set "line=!line!|"
  echo(!line!
)

echo(!top!
echo Score: !SCORE!   Laenge: !LEN!
echo Pfeiltasten = bewegen, ESC im Fenster schliesst das Spiel.
exit /b

:SpawnFood
:TRY_FOOD
set /a foodX=(%RANDOM% %% W) + 1
set /a foodY=(%RANDOM% %% H) + 1
for /l %%S in (1,1,!LEN!) do (
  if !sx%%S!==!foodX! if !sy%%S!==!foodY! goto :TRY_FOOD
)
exit /b

:ReadKey
rem ================================================================
rem  Batch kann Tasten nicht sauber asynchron pollen.
rem  Workaround: kurzes eingebettetes PowerShell-Snippet.
rem  - wartet maximal %1 Millisekunden
rem  - liest nur, wenn KeyAvailable=true (also non-blocking)
rem  - mappt Pfeiltasten auf U/D/L/R
rem ================================================================
set "KEY="
for /f %%K in ('powershell -NoProfile -ExecutionPolicy Bypass -Command "^$ms=%1; ^$sw=[Diagnostics.Stopwatch]::StartNew(); ^$out=''; while(^$sw.ElapsedMilliseconds -lt ^$ms){ if([Console]::KeyAvailable){ ^$k=[Console]::ReadKey($true).Key; switch(^$k){ 'UpArrow'{^$out='U'} 'DownArrow'{^$out='D'} 'LeftArrow'{^$out='L'} 'RightArrow'{^$out='R'} default{} }; break }; Start-Sleep -Milliseconds 1 }; Write-Output ^$out"') do set "KEY=%%K"
exit /b

:END_GAME
call :Render
echo.
echo *** GAME OVER ***
echo Endstand: !SCORE!

rem Cursor wieder einblenden
<nul set /p "=!ESC![?25h"

endlocal
exit /b
