#!/usr/bin/env python3
"""Harden the Godot Android Gradle template before creating a release APK.

The prebuilt Godot 4.3 template enables shell profiling and merges the
AndroidX ProfileInstaller receiver. Remove shell profiling and add an
Android manifest-merger removal directive for that receiver.
"""
from pathlib import Path
import sys
import xml.etree.ElementTree as ET

ANDROID = "http://schemas.android.com/apk/res/android"
TOOLS = "http://schemas.android.com/tools"
ET.register_namespace("android", ANDROID)
ET.register_namespace("tools", TOOLS)

def main() -> int:
    if len(sys.argv) != 2:
        print("usage: harden_android_manifest.py PATH/AndroidManifest.xml", file=sys.stderr)
        return 2
    manifest_path = Path(sys.argv[1])
    if not manifest_path.is_file():
        print(f"Android manifest not found: {manifest_path}", file=sys.stderr)
        return 2

    tree = ET.parse(manifest_path)
    root = tree.getroot()
    application = root.find("application")
    if application is None:
        raise SystemExit("Android manifest has no <application> element")

    removed_profileable = 0
    for child in list(application):
        if child.tag.rsplit("}", 1)[-1] == "profileable":
            application.remove(child)
            removed_profileable += 1

    receiver_name = "androidx.profileinstaller.ProfileInstallReceiver"
    receiver = None
    for child in list(application):
        if child.tag.rsplit("}", 1)[-1] == "receiver" and child.get(f"{{{ANDROID}}}name") == receiver_name:
            receiver = child
            break
    if receiver is None:
        receiver = ET.SubElement(application, "receiver", {f"{{{ANDROID}}}name": receiver_name})
    receiver.set(f"{{{TOOLS}}}node", "remove")

    ET.indent(tree, space="    ")
    tree.write(manifest_path, encoding="utf-8", xml_declaration=True)

    # Reparse the written file and fail closed if the intended policy is absent.
    verified = ET.parse(manifest_path).getroot()
    verified_app = verified.find("application")
    if verified_app is None:
        raise SystemExit("Hardened manifest lost its <application> element")
    if any(child.tag.rsplit("}", 1)[-1] == "profileable" for child in list(verified_app)):
        raise SystemExit("profileable element remains in release manifest")
    removals = [
        child for child in list(verified_app)
        if child.tag.rsplit("}", 1)[-1] == "receiver"
        and child.get(f"{{{ANDROID}}}name") == receiver_name
        and child.get(f"{{{TOOLS}}}node") == "remove"
    ]
    if len(removals) != 1:
        raise SystemExit("ProfileInstallReceiver removal directive missing or duplicated")
    print(f"Android manifest hardened: removed {removed_profileable} profileable element(s); "
          "added exact ProfileInstallReceiver merge-removal directive")
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
