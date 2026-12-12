"""Complète les dossiers natifs générés par `flutter create` (idempotent).

Usage : python3 tool/patch_platforms.py   (depuis la racine du projet)
"""
import plistlib
import re
import shutil
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def android():
    man = ROOT / "android/app/src/main/AndroidManifest.xml"
    if not man.exists():
        return
    s = man.read_text(encoding="utf-8")
    perms = [
        "android.permission.INTERNET",
        "android.permission.ACCESS_NETWORK_STATE",
        "android.permission.ACCESS_WIFI_STATE",
        "android.permission.CHANGE_WIFI_MULTICAST_STATE",
        "android.permission.CAMERA",
    ]
    block = "".join(f'    <uses-permission android:name="{p}"/>\n' for p in perms if p not in s)
    if block:
        s = s.replace("<application", block + "    <application", 1)
    s = re.sub(r'android:label="[^"]*"', 'android:label="Print Humanum"', s, count=1)
    man.write_text(s, encoding="utf-8")

    # R8 : ML Kit référence des modules de langues non embarqués (chinois, japonais, coréen, devanagari)
    (ROOT / "android/app/proguard-rules.pro").write_text(
        "-dontwarn com.google.mlkit.vision.text.chinese.**\n"
        "-dontwarn com.google.mlkit.vision.text.devanagari.**\n"
        "-dontwarn com.google.mlkit.vision.text.japanese.**\n"
        "-dontwarn com.google.mlkit.vision.text.korean.**\n"
        "-keep class com.google.mlkit.** { *; }\n",
        encoding="utf-8",
    )

    # minSdk 24 (ML Kit)
    for name in ("build.gradle.kts", "build.gradle"):
        g = ROOT / "android/app" / name
        if g.exists():
            t = g.read_text(encoding="utf-8")
            t = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion", "minSdk = 24", t)
            t = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion", "minSdkVersion 24", t)
            g.write_text(t, encoding="utf-8")


def macos():
    runner = ROOT / "macos/Runner"
    if not runner.exists():
        return
    shutil.copy(ROOT / "platform_overrides/macos/Runner/MainFlutterWindow.swift", runner / "MainFlutterWindow.swift")
    ent = {
        "com.apple.security.app-sandbox": True,
        "com.apple.security.network.client": True,
        "com.apple.security.network.server": True,  # mDNS (découverte des scanners)
        "com.apple.security.print": True,
        "com.apple.security.files.user-selected.read-write": True,
        "com.apple.security.files.downloads.read-write": True,
    }
    for name in ("DebugProfile.entitlements", "Release.entitlements"):
        f = runner / name
        cur = plistlib.loads(f.read_bytes()) if f.exists() else {}
        cur.update(ent)
        f.write_bytes(plistlib.dumps(cur))
    info = runner / "Info.plist"
    d = plistlib.loads(info.read_bytes())
    d["CFBundleDisplayName"] = "Print Humanum"
    d["NSLocalNetworkUsageDescription"] = "Print Humanum recherche les imprimantes et scanners de votre réseau local."
    d["NSBonjourServices"] = ["_uscan._tcp", "_uscans._tcp", "_ipp._tcp", "_ipps._tcp"]
    info.write_bytes(plistlib.dumps(d))
    cfg = ROOT / "macos/Runner/Configs/AppInfo.xcconfig"
    if cfg.exists():
        t = cfg.read_text(encoding="utf-8")
        t = re.sub(r"PRODUCT_NAME = .*", "PRODUCT_NAME = Print Humanum", t)
        t = re.sub(r"PRODUCT_COPYRIGHT = .*", "PRODUCT_COPYRIGHT = HUMANUM CONSEILS & FORMATION", t)
        cfg.write_text(t, encoding="utf-8")


def windows():
    main = ROOT / "windows/runner/main.cpp"
    if main.exists():
        t = main.read_text(encoding="utf-8")
        t = re.sub(r'window\.Create\(L"[^"]*"', 'window.Create(L"Print Humanum"', t)
        t = re.sub(r"Win32Window::Size size\(\d+, \d+\);", "Win32Window::Size size(1280, 820);", t)
        main.write_text(t, encoding="utf-8")
    rc = ROOT / "windows/runner/Runner.rc"
    if rc.exists():
        t = rc.read_text(encoding="utf-8", errors="ignore")
        t = re.sub(r'VALUE "ProductName", "[^"]*"', 'VALUE "ProductName", "Print Humanum"', t)
        t = re.sub(r'VALUE "FileDescription", "[^"]*"', 'VALUE "FileDescription", "Print Humanum"', t)
        t = re.sub(r'VALUE "CompanyName", "[^"]*"', 'VALUE "CompanyName", "HUMANUM CONSEILS & FORMATION"', t)
        rc.write_text(t, encoding="utf-8")


if __name__ == "__main__":
    android()
    macos()
    windows()
    print("Plateformes complétées.")
