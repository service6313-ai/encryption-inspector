import re

MANIFEST_PATH = "android/app/src/main/AndroidManifest.xml"

with open(MANIFEST_PATH, "r", encoding="utf-8") as f:
    xml = f.read()

PERMS = '''    <uses-permission android:name="android.permission.CAMERA"/>
    <uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
'''

if "android.permission.CAMERA" not in xml:
    xml = xml.replace("<application", PERMS + "\n    <application", 1)

xml = re.sub(r'android:label="[^"]*"', 'android:label="Ship Tank Inspector"', xml, count=1)

with open(MANIFEST_PATH, "w", encoding="utf-8") as f:
    f.write(xml)

print("Updated AndroidManifest.xml with camera/storage permissions and app label.")
