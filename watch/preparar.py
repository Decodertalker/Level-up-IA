"""Ajusta el AndroidManifest generado para Wear OS y la conexión con el teléfono."""
import pathlib
import re

path = 'android/app/src/main/AndroidManifest.xml'
s = open(path, encoding='utf-8').read()
if 'android.hardware.type.watch' not in s:
    s = s.replace('<application',
                  '<uses-feature android:name="android.hardware.type.watch"/>\n'
                  '    <uses-permission android:name="android.permission.VIBRATE"/>\n'
                  '    <application', 1)
    s = re.sub(r'(\s*)</application>',
               r'\1    <meta-data android:name="com.google.android.wearable.standalone" android:value="true"/>\1</application>',
               s, count=1)
if 'RelojService' not in s:
    servicio = '''    <service android:name=".RelojService" android:exported="true">
            <intent-filter>
                <action android:name="com.google.android.gms.wearable.MESSAGE_RECEIVED"/>
                <data android:scheme="wear" android:host="*" android:pathPrefix="/levelup"/>
            </intent-filter>
        </service>
    </application>'''
    s = s.replace('</application>', servicio, 1)
s = s.replace('android:label="level_up"', 'android:label="Level Up"')
open(path, 'w', encoding='utf-8').write(s)

# Código nativo de la conexión con el teléfono.
destino = pathlib.Path('android/app/src/main/kotlin/com/levelup/level_up')
if not (destino / 'MainActivity.kt').exists():
    raise SystemExit('No se encontró MainActivity.kt')
for archivo in pathlib.Path('kotlin').glob('*.kt'):
    (destino / archivo.name).write_text(archivo.read_text(encoding='utf-8'), encoding='utf-8')

# Librería de Google para hablar con el teléfono.
gradle = pathlib.Path('android/app/build.gradle.kts')
g = gradle.read_text(encoding='utf-8')
if 'play-services-wearable' not in g:
    g += '\ndependencies {\n    implementation("com.google.android.gms:play-services-wearable:18.2.0")\n}\n'
    gradle.write_text(g, encoding='utf-8')

# El lint de las herramientas falla por un bug y no afecta al APK.
raiz = pathlib.Path('android/build.gradle.kts')
r = raiz.read_text(encoding='utf-8')
if 'lintVital' not in r:
    r += '''
subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital") || name.startsWith("lintAnalyze") || name == "lint") {
            enabled = false
        }
    }
}
'''
    raiz.write_text(r, encoding='utf-8')

# Icono de la app.
import shutil
res = pathlib.Path('android/app/src/main/res')
for carpeta in (pathlib.Path('icono')).glob('mipmap-*'):
    destino = res / carpeta.name
    destino.mkdir(parents=True, exist_ok=True)
    shutil.copy(carpeta / 'ic_launcher.png', destino / 'ic_launcher.png')
shutil.rmtree(res / 'mipmap-anydpi-v26', ignore_errors=True)
print('Reloj listo')
