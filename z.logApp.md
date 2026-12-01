# Localiser adb.exe dans le SDK Android
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"

# Se connecter à BlueStacks (port 5555 par défaut)
& $adb connect 127.0.0.1:5555

# Vérifier que l'appareil est détecté
& $adb devices

# Exemple si le projet est dans C:\Projets\medilink-flutter
$apk = "C:\Projets\medilink-flutter\build\app\outputs\flutter-apk\app-release.apk"

# Ou l'APK debug
# $apk = "C:\Projets\medilink-flutter\build\app\outputs\apk\debug\app-debug.apk"

& $adb install -r $apk

# 3. Lancer l'application

```powershell
& $adb shell am start -n com.lolys.medilink/.MainActivity
```

## 4. Voir les logs en temps réel

### Toutes les logs de l'application :

```powershell
$adb logcat | Select-String "MediLink"
```

### Logs filtrés par tag (ex: Google Sign-In, Auth, Notifications) :

```powershell
$adb logcat -s GoogleSignIn
$adb logcat -s SupabaseAuth
$adb logcat -s MedilinkApi
$adb logcat -s flutter
```

### Logs uniquement pour le package de l'app :

```powershell
$adb logcat --pid=$(& $adb shell pidof com.lolys.medilink)
```

### Effacer les logs avant de commencer un test :

```powershell
$adb logcat -c
```

### Enregistrer les logs dans un fichier :

```powershell
$adb logcat -d > C:\temp\medilink-logs.txt
```
