#!/usr/bin/env python3
"""Applies the Ramadans identity to freshly generated Android and iOS folders.

The build workflow runs `flutter create --platforms=android,ios .` first, which
materialises the platform folders from the Flutter template. This script then
makes them this app's own: bundle id, display name, network permission, the
site's dark launch colour, and the iOS media transport exception.

Run from the project root after `flutter create`, before `flutter build`.
"""
import io
import os
import shutil

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP_ID = 'site.ramadans.app'
TEMPLATE_IDS = ('site.ramadans.ramadans_app', 'site.ramadans.ramadansApp')


def read(path):
    with io.open(path, encoding='utf-8') as handle:
        return handle.read()


def write(path, text):
    with io.open(path, 'w', encoding='utf-8') as handle:
        handle.write(text)


def _rebrand(text):
    for template in TEMPLATE_IDS:
        text = text.replace(template, APP_ID)
    return text


def drop_template_test():
    # flutter create adds a counter-app widget test that would not compile here.
    path = os.path.join(ROOT, 'test', 'widget_test.dart')
    if os.path.exists(path):
        os.remove(path)
    iml = os.path.join(ROOT, 'ramadans_app.iml')
    if os.path.exists(iml):
        os.remove(iml)


def android():
    gradle = os.path.join(ROOT, 'android', 'app', 'build.gradle.kts')
    write(gradle, _rebrand(read(gradle)))

    source = os.path.join(
        ROOT, 'android', 'app', 'src', 'main', 'kotlin', 'site', 'ramadans', 'ramadans_app', 'MainActivity.kt')
    target_dir = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'kotlin', 'site', 'ramadans', 'app')
    if os.path.exists(source):
        os.makedirs(target_dir, exist_ok=True)
        write(os.path.join(target_dir, 'MainActivity.kt'), _rebrand(read(source)))
        shutil.rmtree(os.path.dirname(source), ignore_errors=True)

    manifest = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'AndroidManifest.xml')
    text = read(manifest)
    if 'android.permission.INTERNET' not in text:
        text = text.replace(
            '<manifest xmlns:android="http://schemas.android.com/apk/res/android">',
            '<manifest xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <!-- The app is a thin client over the ramadans.site JSON API. -->\n'
            '    <uses-permission android:name="android.permission.INTERNET"/>\n'
            '    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>')
    text = text.replace('android:label="ramadans_app"', 'android:label="Ramadans"')
    write(manifest, text)

    values = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res', 'values', 'colors.xml')
    write(values, '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
                  '    <color name="launch_background">#0B0B0D</color>\n</resources>\n')
    for name in ('launch_background.xml',):
        for folder in ('drawable', 'drawable-v21'):
            path = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res', folder, name)
            if not os.path.exists(path):
                continue
            text = read(path)
            text = text.replace('<item android:drawable="@android:color/white" />',
                                '<item android:drawable="@color/launch_background" />')
            text = text.replace('<item android:drawable="?android:colorBackground" />',
                                '<item android:drawable="@color/launch_background" />')
            write(path, text)


def ios():
    plist = os.path.join(ROOT, 'ios', 'Runner', 'Info.plist')
    text = read(plist)
    text = text.replace('<string>Ramadans App</string>', '<string>Ramadans</string>')
    if 'NSAppTransportSecurity' not in text:
        block = ('\t<key>NSAppTransportSecurity</key>\n\t<dict>\n'
                 '\t\t<!-- Episode files are served from third-party video hosts over HTTPS. -->\n'
                 '\t\t<key>NSAllowsArbitraryLoadsForMedia</key>\n\t\t<true/>\n\t</dict>\n')
        text = text.replace('\t<key>UILaunchStoryboardName</key>',
                            block + '\t<key>UILaunchStoryboardName</key>')
    write(plist, text)

    project = os.path.join(ROOT, 'ios', 'Runner.xcodeproj', 'project.pbxproj')
    write(project, _rebrand(read(project)))


def main():
    drop_template_test()
    android()
    ios()
    print('platform folders configured for %s' % APP_ID)


if __name__ == '__main__':
    main()
