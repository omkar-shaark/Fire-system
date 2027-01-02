# Applies SAARK Fire's settings to the generated Android project. Safe to run again.
$frontend = Join-Path $PSScriptRoot '..\frontend'
$main = Join-Path $frontend 'android\app\src\main'
$manifest = Join-Path $main 'AndroidManifest.xml'
if (-not (Test-Path $manifest)) { Write-Output 'No Android project found.'; exit 1 }

$text = [IO.File]::ReadAllText((Resolve-Path $manifest))
if ($text -notmatch 'android.permission.INTERNET') {
  $permission = "    <uses-permission android:name=""android.permission.INTERNET""/>`r`n"
  $text = ([regex]'(?m)^\s*<application').Replace($text, $permission + '    <application', 1)
}
if ($text -notmatch 'android:allowBackup') {
  # The saved session cannot be decrypted on another phone, so it is not backed up.
  $text = ([regex]'<application').Replace($text, "<application`r`n        android:allowBackup=""false""", 1)
}
$text = $text -replace 'android:label="saark_fire"', 'android:label="SAARK Fire"'
[IO.File]::WriteAllText((Resolve-Path $manifest), $text)

Copy-Item (Join-Path $frontend 'android_overlay\res\*') (Join-Path $main 'res') -Recurse -Force
Write-Output 'Android settings applied.'
