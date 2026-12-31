"""Chèn phần Android riêng vào dự án do `flutter create` sinh ra."""
import pathlib
import shutil

main = pathlib.Path('android/app/src/main')
shutil.copy('native/InboxProvider.kt', main / 'kotlin/com/example/drive/InboxProvider.kt')

manifest = main / 'AndroidManifest.xml'
text = manifest.read_text()
assert 'android:label="drive"' in text and '</application>' in text
text = text.replace('android:label="drive"', 'android:label="Drive"')
text = text.replace('</application>', '''    <provider
            android:name=".InboxProvider"
            android:authorities="com.example.drive.inbox"
            android:exported="true" />
    </application>''')
manifest.write_text(text)
