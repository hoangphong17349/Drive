"""Chèn phần Android riêng vào dự án do `flutter create` sinh ra."""
import pathlib
import shutil

main = pathlib.Path('android/app/src/main')
out = main / 'kotlin/com/example/drive'
for f in pathlib.Path('native').glob('*.kt'):
    (out / f.name).write_text(f.read_text().replace('package PACKAGE', 'package com.example.drive'))

manifest = main / 'AndroidManifest.xml'
text = manifest.read_text()
assert 'android:label="drive"' in text and '<queries>' in text
text = text.replace('android:label="drive"', 'android:label="Drive"')
text = text.replace('<queries>', '<queries>\n        <package android:name="com.example.soan_thao" />', 1)
manifest.write_text(text)

# Icon app: ghi đè icon mặc định của Flutter.
shutil.copytree('native/res', 'android/app/src/main/res', dirs_exist_ok=True)
