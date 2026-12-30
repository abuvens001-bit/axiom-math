"""Fail-closed manifest check: python3 tools/check_release_apk.py AAPT APK"""
import re
import subprocess
import sys

aapt, apk = sys.argv[1:3]
run = lambda *args: subprocess.run([aapt, "dump", *args], check=True, capture_output=True, text=True).stdout
tree, badging = run("xmltree", apk, "AndroidManifest.xml"), run("badging", apk)

elements = []  # (tag, {android attribute: raw value})
for line in tree.splitlines():
    if m := re.match(r"\s*E: (\S+)", line):
        elements.append((m[1], {}))
    elif elements and (m := re.match(r'\s*A: (?:android:)?(\w+)(?:\(0x\w+\))?=(?:"([^"]*)"|\(type 0x\w+\)(0x\w+))', line)):
        elements[-1][1][m[1]] = m[2] if m[2] is not None else m[3]

true = lambda value: value is not None and int(value, 16) != 0
apps = [a for t, a in elements if t == "application"]
permissions = sorted(a.get("name", "") for t, a in elements if t.startswith("uses-permission"))
exported = [a.get("name", "") for t, a in elements
            if t in ("activity", "activity-alias", "service", "receiver", "provider") and true(a.get("exported"))]

errors = []
if len(apps) != 1:
    errors.append("manifest has no single <application>")
else:
    if true(apps[0].get("debuggable")):
        errors.append("debuggable")
    if apps[0].get("allowBackup") is None or true(apps[0]["allowBackup"]):
        errors.append("allowBackup is not false")
if permissions != ["android.permission.INTERNET"]:
    errors.append(f"permissions: {permissions}")
if exported != ["com.godot.game.GodotApp"]:
    errors.append(f"exported components: {exported}")
if "package: name='com.nexora.empires'" not in badging:
    errors.append("wrong package name")

print(*[l for l in badging.splitlines() if l.startswith(("package:", "sdkVersion", "targetSdkVersion"))], sep="\n")
print("permissions:", permissions)
print("exported:", exported)
if any(t == "profileable" and true(a.get("shell")) for t, a in elements):
    print("::warning::NOT MET: release APK is profileable by adb shell (Godot prebuilt template)")
print("RELEASE MANIFEST:", "FAIL " + "; ".join(errors) if errors else "PASS (profileable reported separately)")
sys.exit(1 if errors else 0)
