"""Ajusta el AndroidManifest generado para Wear OS."""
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
s = s.replace('android:label="level_up"', 'android:label="Level Up"')
open(path, 'w', encoding='utf-8').write(s)
