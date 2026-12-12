# Compile Print Humanum pour Windows. Prérequis : Flutter 3.35+, Visual Studio 2022 (charge « Développement Desktop C++ »).
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
flutter create --platforms=windows,android --project-name print_humanum --org fr.humanum .
python tool/patch_platforms.py
flutter pub get
dart run flutter_launcher_icons
flutter build windows --release
Write-Host "Terminé : build\windows\x64\runner\Release\print_humanum.exe"
