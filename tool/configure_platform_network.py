#!/usr/bin/env python3
"""Add release network permissions to Flutter's generated platform projects.

Run after `flutter create` for the platform being built. Safe to run twice.
"""
import pathlib
import plistlib
import sys
import xml.etree.ElementTree as ET

platform = sys.argv[1]
if platform == 'android':
    path = pathlib.Path('android/app/src/main/AndroidManifest.xml')
    android = 'http://schemas.android.com/apk/res/android'
    ET.register_namespace('android', android)
    tree = ET.parse(path)
    root = tree.getroot()
    name = f'{{{android}}}name'
    if not any(p.get(name) == 'android.permission.INTERNET' for p in root.findall('uses-permission')):
        root.insert(0, ET.Element('uses-permission', {name: 'android.permission.INTERNET'}))
    tree.write(path, encoding='unicode', xml_declaration=True)
elif platform == 'macos':
    for config in ('DebugProfile', 'Release'):
        path = pathlib.Path(f'macos/Runner/{config}.entitlements')
        with path.open('rb') as file:
            data = plistlib.load(file)
        data['com.apple.security.network.client'] = True
        with path.open('wb') as file:
            plistlib.dump(data, file)
else:
    raise SystemExit(f'Unsupported platform: {platform}')
