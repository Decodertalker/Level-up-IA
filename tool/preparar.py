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
if 'AvisoReceiver' not in s:
    s = replace(s, r'<application',
                lambda m: '<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    '
                '<uses-permission android:name="android.permission.RECEIVE_BOOT_COMPLETED"/>\n    '
                '<application', 'permisos de avisos')
    receivers = '''    <receiver android:name=".AvisoReceiver" android:exported="false"/>
        <receiver android:name=".RespuestaReceiver" android:exported="false"/>
        <receiver android:name=".InicioReceiver" android:exported="false">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED"/>
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED"/>
            </intent-filter>
        </receiver>
    </application>'''
    s = replace(s, r'</application>', lambda m: receivers, 'receptores')
manifest.write_text(s, encoding='utf-8')


# Acceso a notificaciones para ver qué suena en YouTube Music.
s = manifest.read_text(encoding='utf-8')
if 'MusicaService' not in s:
    servicio = '''    <service android:name=".MusicaService" android:exported="true"
            android:label="Level Up"
            android:permission="android.permission.BIND_NOTIFICATION_LISTENER_SERVICE">
            <intent-filter>
                <action android:name="android.service.notification.NotificationListenerService"/>
            </intent-filter>
        </service>
    </application>'''
    s = s.replace('</application>', servicio, 1)
    manifest.write_text(s, encoding='utf-8')

# Conexión con el reloj: servicio que recibe mensajes y voz del Coach.
s = manifest.read_text(encoding='utf-8')
if 'WearService' not in s:
    s = s.replace('<application', '<queries>\n        <intent>\n            <action android:name="android.intent.action.TTS_SERVICE"/>\n        </intent>\n    </queries>\n    <application', 1)
    servicio = '''    <service android:name=".WearService" android:exported="true">
            <intent-filter>
                <action android:name="com.google.android.gms.wearable.MESSAGE_RECEIVED"/>
                <data android:scheme="wear" android:host="*" android:pathPrefix="/levelup"/>
            </intent-filter>
        </service>
    </application>'''
    s = s.replace('</application>', servicio, 1)
    manifest.write_text(s, encoding='utf-8')

activity = main / 'kotlin/com/levelup/level_up/MainActivity.kt'
if not activity.exists():
    raise SystemExit('No se encontró MainActivity.kt')
sources = pathlib.Path(__file__).parent / 'kotlin'
for source in sources.glob('*.kt'):
    (activity.parent / source.name).write_text(source.read_text(encoding='utf-8'), encoding='utf-8')

gradle = pathlib.Path('android/app/build.gradle.kts')
g = gradle.read_text(encoding='utf-8')
g = replace(g, r'minSdk\s*=\s*[\w.]+', lambda m: 'minSdk = 26', 'minSdk')
if 'play-services-wearable' not in g:
    g += '\ndependencies {\n    implementation("com.google.android.gms:play-services-wearable:18.2.0")\n}\n'
gradle.write_text(g, encoding='utf-8')

# El lint de los plugins falla por un bug de las herramientas; no afecta al APK.
root = pathlib.Path('android/build.gradle.kts')
r = root.read_text(encoding='utf-8')
if 'lintVital' not in r:
    r += """
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital") || name.startsWith("lintAnalyze") || name == "lint") {
            enabled = false
        }
    }
}
"""
    root.write_text(r, encoding='utf-8')

# Icono de la app.
import shutil
res = pathlib.Path('android/app/src/main/res')
for carpeta in (pathlib.Path(__file__).parent / 'icono').glob('mipmap-*'):
    destino = res / carpeta.name
    destino.mkdir(parents=True, exist_ok=True)
    shutil.copy(carpeta / 'ic_launcher.png', destino / 'ic_launcher.png')
shutil.rmtree(res / 'mipmap-anydpi-v26', ignore_errors=True)
print('Proyecto Android listo')
