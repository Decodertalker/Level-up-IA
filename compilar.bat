@echo off
cd /d "%~dp0"
where flutter >nul 2>nul || (echo No se encontro Flutter en este equipo. & pause & exit /b 1)
call flutter create --platforms=android --org com.levelup --project-name level_up . || goto error
if exist test rmdir /s /q test
powershell -NoProfile -Command "$f='android\app\src\main\AndroidManifest.xml'; (Get-Content $f) -replace 'android:label=\"level_up\"','android:label=\"Level Up\"' | Set-Content $f"
call flutter pub get || goto error
call flutter build apk --release || goto error
echo. & echo APK listo en build\app\outputs\flutter-apk\app-release.apk
pause
exit /b 0
:error
echo Hubo un error. Copia el mensaje de arriba. & pause & exit /b 1
