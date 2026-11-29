"""Ajusta el proyecto Android generado para usar Health Connect."""
import pathlib
import re

def replace(text, pattern, new, what):
    text, n = re.subn(pattern, lambda m: new(m), text, count=1)
    if n != 1:
        raise SystemExit(f'No se pudo ajustar: {what}')
    return text

main = pathlib.Path('android/app/src/main')
manifest = main / 'AndroidManifest.xml'
s = manifest.read_text(encoding='utf-8')

if 'permission.health.READ_STEPS' not in s:
    perms = ''.join(
        f'<uses-permission android:name="android.permission.health.{p}"/>\n    '
        for p in ['READ_STEPS', 'READ_SLEEP', 'READ_HEART_RATE', 'READ_WEIGHT', 'READ_BODY_FAT'])
    queries = '<queries>\n        <package android:name="com.google.android.apps.healthdata"/>\n    </queries>\n    '
    s = replace(s, r'<application', lambda m: perms + queries + '<application', 'permisos')
    rationale = ('    <intent-filter>\n                <action android:name="androidx.health.ACTION_SHOW_PERMISSIONS_RATIONALE"/>\n'
                 '            </intent-filter>\n        </activity>')
    alias = '''
        <activity-alias
            android:name="ViewPermissionUsageActivity"
            android:exported="true"
            android:targetActivity=".MainActivity"
            android:permission="android.permission.START_VIEW_PERMISSION_USAGE">
            <intent-filter>
                <action android:name="android.intent.action.VIEW_PERMISSION_USAGE"/>
                <category android:name="android.intent.category.HEALTH_PERMISSIONS"/>
            </intent-filter>
        </activity-alias>'''
    s = replace(s, r'</activity>', lambda m: rationale + alias, 'actividad')
s = s.replace('android:label="level_up"', 'android:label="Level Up"')
if 'android.permission.INTERNET' not in s:
    s = replace(s, r'<application',
                lambda m: '<uses-permission android:name="android.permission.INTERNET"/>\n    '
                '<application android:allowBackup="false"', 'internet')
manifest.write_text(s, encoding='utf-8')

activity = main / 'kotlin/com/levelup/level_up/MainActivity.kt'
if not activity.exists():
    raise SystemExit('No se encontró MainActivity.kt')
activity.write_text(
    'package com.levelup.level_up\n\n'
    'import io.flutter.embedding.android.FlutterFragmentActivity\n\n'
    'class MainActivity : FlutterFragmentActivity()\n', encoding='utf-8')

gradle = pathlib.Path('android/app/build.gradle.kts')
g = gradle.read_text(encoding='utf-8')
g = replace(g, r'minSdk\s*=\s*[\w.]+', lambda m: 'minSdk = 26', 'minSdk')
gradle.write_text(g, encoding='utf-8')
print('Proyecto Android listo')
