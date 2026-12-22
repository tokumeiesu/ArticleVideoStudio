# SPDX-License-Identifier: GPL-3.0-only
"""Turn verified native build candidates into real distribution containers.

Never sign a bundle or submit it. A package receipt is not runtime, signing or
store approval. The CLI accepts a previously built application, not raw sources.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import platform
import plistlib
import re
import shutil
import stat
import struct
import subprocess
import tempfile
import zipfile
import zlib

KINDS = {"windows": "Setup.exe", "linux": "AppImage", "macos": "DMG", "android": "APK", "ios": "IPA"}
MACH_HEADERS = {b"\xcf\xfa\xed\xfe", b"\xfe\xed\xfa\xcf", b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca",
                b"\xca\xfe\xba\xbf", b"\xbf\xba\xfe\xca"}
def icon_png():
    rows=[]
    for y in range(256):
        pixels=bytearray()
        for x in range(256):
            inside=(x>=88 and x<=200 and abs(y-128)*112<=65*(200-x))
            pixels.extend((139,237,224,255) if inside else (25,45,59,255))
        rows.append(bytes((0,))+pixels)
    def chunk(name,payload):
        return struct.pack(">I",len(payload))+name+payload+struct.pack(">I",zlib.crc32(name+payload))
    return bytes.fromhex("89504e470d0a1a0a")+chunk(b"IHDR",struct.pack(">2I5B",256,256,8,6,0,0,0))+chunk(b"IDAT",zlib.compress(b"".join(rows),9))+chunk(b"IEND",b"")

DESKTOP = """[Desktop Entry]
Type=Application
Name=ArticleVideo Studio Next
Exec=avs-next
Icon=avs-next
Categories=AudioVideo;Video;
Terminal=false
"""
APP_RUN = """#!/bin/sh
set -eu
base=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
exec "$base/usr/lib/avs-next/avs_next" "$@"
"""


class PackageUnavailable(RuntimeError):
    pass


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def peek(path, count):
    with path.open("rb") as stream:
        return stream.read(count)


def pe(path):
    with path.open("rb") as f:
        prefix = f.read(64)
        require(len(prefix) == 64 and prefix[:2] == b"MZ", "Missing Windows PE header")
        offset = struct.unpack_from("<I", prefix, 60)[0]
        require(64 <= offset <= 2 * 1024 * 1024, "Windows PE header offset out of bounds")
        f.seek(offset)
        data = f.read(24)
    require(len(data) == 24 and data[:4] == b"PE\0\0", "Invalid Windows PE signature")
    machine, sections = struct.unpack_from("<HH", data, 4)
    require(machine in (0x14c, 0x8664, 0xaa64) and sections > 0, "Unsupported Windows executable")


def elf(path):
    prefix = peek(path, 64)
    require(len(prefix) == 64 and prefix[:4] == b"\x7fELF" and prefix[4:6] == b"\x02\x01",
            "Expected 64-bit little-endian Linux application")
    machine = struct.unpack_from("<H", prefix, 18)[0]
    require(machine in (62,183), "Unexpected Linux ELF architecture")
    return {62:"x86_64",183:"aarch64"}[machine]


def run_tool(args, **options):
    return subprocess.run(list(map(str, args)), check=True, **options)


def find_tool(name, env, fallback=()):
    chosen = os.environ.get(env)
    if chosen:
        path=Path(chosen).absolute()
        if not path.is_file():
            raise PackageUnavailable(env+" does not name an existing local tool.")
        return path
    path = shutil.which(name)
    if path:
        return Path(path)
    for candidate in fallback:
        if candidate.is_file():
            return candidate
    raise PackageUnavailable(f"{name} not available. Install the official tool or set {env}.")


def windows_nsis():
    roots=[os.environ.get(k) for k in ("ProgramFiles(x86)","ProgramFiles")]
    return find_tool("makensis","AVS_MAKENSIS",tuple(Path(p)/"NSIS/makensis.exe" for p in roots if p))


def check_tree(root, allow_internal_links=False):
    root=root.resolve()
    files=[]
    for p in sorted(root.rglob("*")):
        part=p.relative_to(root)
        require(all(c not in part.as_posix() for c in ('\n','\r','\x00')), "Unsafe package filename")
        if p.is_symlink():
            require(allow_internal_links and p.resolve(strict=True).is_relative_to(root)
                    and not Path(os.readlink(p)).is_absolute(), "External or unsupported linked package input")
        if p.is_file():
            files.append(p)
        elif not p.is_dir():
            raise ValueError("Invalid package input entry")
        require(p.suffix.lower() not in {".p12",".pfx",".keystore",".jks",".key",".pem"},
                "Private-key candidate in package input")
    require(files,"No bundled files")
    return files


def validate_desktop(artifact,target):
    require(artifact.is_file() and not artifact.is_symlink(), "Candidate executable not found")
    root=artifact.parent
    if target=="windows":
        require(artifact.name.lower()=="avs_next.exe" and (root/"avs_ffi.dll").is_file()
                and (root/"flutter_windows.dll").is_file(), "Not an AVS Next Windows release bundle")
        pe(artifact)
    else:
        require(artifact.name=="avs_next" and (root/"lib/libavs_ffi.so").is_file()
                and (root/"lib/libflutter_linux_gtk.so").is_file()
                and bool(artifact.stat().st_mode & 0o111), "Not an AVS Next Linux release bundle")
        elf(artifact)
    require((root/"data/flutter_assets").is_dir() and (root/"data/icudtl.dat").is_file(),
            "Missing Flutter runtime data")
    return check_tree(root)


def nsis_literal(value):
    value=str(value)
    require(not any(c in value for c in '\r\n\0'), "Invalid NSIS path component")
    return value.replace('$','$$').replace('"', '$\\"')


def windows(artifact,work,out,version,run):
    files=validate_desktop(artifact,"windows")
    tool=windows_nsis()
    script=work/"AVSNext.nsi"
    deletes=[]
    dirs=set()
    for item in files:
        rel=item.relative_to(artifact.parent)
        names=nsis_literal(str(rel).replace('/','\\'))
        deletes.append(f'Delete "$INSTDIR\\{names}"')
        dirs.update(p for p in rel.parents if p!=Path('.'))
    remove=[f'RMDir "$INSTDIR\\{nsis_literal(str(p).replace(chr(47),chr(92)))}"'
            for p in sorted(dirs,key=lambda d:(-len(d.parts),str(d)))]
    script.write_text("\n".join([
        "Unicode true", 'Name "ArticleVideo Studio Next"', f'OutFile "{nsis_literal(out)}"',
        'InstallDir "$LOCALAPPDATA\\Programs\\ArticleVideoStudioNext"', 'RequestExecutionLevel user',
        'VIProductVersion "0.1.0.0"', f'VIAddVersionKey "ProductVersion" "{version}"',
        f'VIAddVersionKey "FileVersion" "{version}"',
        'VIAddVersionKey "LegalCopyright" "ArticleVideo Studio Next contributors"',
        'VIAddVersionKey "ProductName" "ArticleVideo Studio Next"', 'VIAddVersionKey "FileDescription" "AVS Next installer"',
        "SetCompressor /SOLID lzma", "Page instfiles", "UninstPage uninstConfirm","UninstPage instfiles",
        'Section "AVS Next"', 'SetOutPath "$INSTDIR"',
        f'File /r "{nsis_literal(artifact.parent)}{os.sep}*"',
        'CreateShortCut "$SMPROGRAMS\\ArticleVideo Studio Next.lnk" "$INSTDIR\\avs_next.exe"',
        'WriteUninstaller "$INSTDIR\\Uninstall.exe"', "SectionEnd", 'Section "Uninstall"',
        'Delete "$SMPROGRAMS\\ArticleVideo Studio Next.lnk"', *deletes, *remove,
        'Delete "$INSTDIR\\Uninstall.exe"', 'RMDir "$INSTDIR"', "SectionEnd", ""
    ]),encoding="utf-8-sig")
    run([tool,script],cwd=work)
    pe(out)


def linux(artifact,work,out,version,run):
    validate_desktop(artifact,"linux")
    tool=find_tool("appimagetool","AVS_APPIMAGETOOL")
    app=work/"AVS-Next.AppDir"; bundle=app/"usr/lib/avs-next"
    app.mkdir()
    shutil.copytree(artifact.parent,bundle)
    apprun=app/"AppRun";apprun.write_text(APP_RUN,encoding="utf8");apprun.chmod(0o755)
    (app/"avs-next.desktop").write_text(DESKTOP,encoding="utf8")
    (app/"avs-next.png").write_bytes(icon_png())
    arch=elf(artifact)
    runtime_value=os.environ.get("AVS_APPIMAGE_RUNTIME")
    runtime=Path(runtime_value).absolute() if runtime_value else tool.parent/("runtime-"+arch)
    if not runtime.is_file() or elf(runtime)!=arch or peek(runtime,11)[8:11]!=b"AI\x02":
        raise PackageUnavailable("Set AVS_APPIMAGE_RUNTIME to a verified Type-2 runtime for "+arch+".")
    e=dict(os.environ,ARCH=arch,VERSION=version,APPIMAGE_EXTRACT_AND_RUN="1")
    run([tool,"--no-appstream","--runtime-file",runtime,app,out],cwd=work,env=e)
    require(elf(out)==e["ARCH"] and peek(out,11)[8:11]==b"AI\x02", "Not a type-2 AppImage")
    out.chmod(out.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def apple_bundle(artifact,target):
    require(artifact.is_dir() and artifact.suffix.lower()==".app" and not artifact.is_symlink(),
            "A complete .app bundle is required, not .app.partial")
    p=artifact/"Contents" if target=="macos" else artifact
    with (p/"Info.plist").open("rb") as f:
        obj=plistlib.load(f)
    exe=obj.get("CFBundleExecutable")
    require(obj.get("CFBundlePackageType")=="APPL" and isinstance(exe,str)
            and re.fullmatch(r"[A-Za-z0-9._-]+",exe) and exe not in (".",".."), "Invalid application bundle metadata")
    f=p/("MacOS/"+exe if target=="macos" else exe)
    require(f.is_file() and peek(f,4) in MACH_HEADERS and bool(f.stat().st_mode & 0o111), "Invalid Apple executable")
    frames=p/"Frameworks"
    flavor="FlutterMacOS" if target=="macos" else "Flutter"
    require((frames/(flavor+".framework")/flavor).is_file() and (frames/"App.framework/App").is_file(),
            "Missing Flutter device engine or App AOT framework")
    return check_tree(artifact,allow_internal_links=target=="macos")


def apple_volume_inventory(root):
    return {f.relative_to(root).as_posix():(digest(f),stat.S_IMODE(f.stat().st_mode))
            for f in check_tree(root)}

def macos(artifact,work,out,run):
    apple_bundle(artifact,"macos")
    folder=work/"volume";folder.mkdir()
    if platform.system()=="Darwin":
        tool=find_tool("hdiutil","AVS_HDIUTIL")
        shutil.copytree(artifact,folder/"ArticleVideo Studio Next.app",symlinks=True)
        run([tool,"create","-fs","HFS+","-format","UDZO","-volname","ArticleVideo Studio Next","-srcfolder",folder,out],cwd=work)
        run([tool,"verify",out],cwd=work)
    elif platform.system()=="Linux":
        # Linux/WSL packaging has no keychain access. Do not dereference
        # framework symlinks: use the native Mac route if the HFS+ tools
        # cannot represent the complete app tree byte-for-byte.
        check_tree(artifact)
        shutil.copytree(artifact,folder/"ArticleVideo Studio Next.app")
        mkfs=find_tool("mkfs.hfsplus","AVS_MKFS_HFSPLUS")
        hfs=find_tool("hdutil","AVS_HFSPLUS_HDUTIL")
        dmg=find_tool("dmg","AVS_DMG_TOOL")
        expected=apple_volume_inventory(folder)
        image=work/"volume.raw"
        size=max(128*1024**2,2*sum((folder/n).stat().st_size for n in expected)+64*1024**2)
        require(shutil.disk_usage(work).free>2*size+64*1024**2,"Insufficient working space for WSL DMG verification")
        with image.open("xb") as f:f.truncate(size)
        run([mkfs,"-v","ArticleVideo Studio Next",image],cwd=work)
        run([hfs,image,"addall",folder,"/"],cwd=work)
        for n,(_,mode) in expected.items():run([hfs,image,"chmod",format(mode,"04o"),"/"+n],cwd=work)
        run([dmg,"build",image,out],cwd=work)
        restore=work/"read-back";restore.mkdir()
        run([hfs,out,"extractall","/",restore],cwd=work)
        require(apple_volume_inventory(restore)==expected,"WSL DMG payload/mode comparison failed")
    else:
        raise PackageUnavailable("Use native Mac packaging, or a verified link-free bundle and WSL HFS+ tools.")
    with out.open("rb") as f:
        f.seek(-512,os.SEEK_END)
        require(f.read(4)==b"koly","DMG UDIF trailer missing")


def ios_device_payload(artifact):
    with (artifact/"Info.plist").open("rb") as f: info=plistlib.load(f)
    require("iPhoneOS" in info.get("CFBundleSupportedPlatforms",[]) and "Assets.car" in {p.name for p in artifact.iterdir()},
            "iOS device app assets are not complete")
    # Native Flutter-generated iOS projects declare a launch storyboard;
    # don't package an uncompiled source storyboard / partial WSL bundle.
    launch=info.get("UILaunchStoryboardName")
    if launch:
        require(isinstance(launch,str) and re.fullmatch(r"[A-Za-z0-9_-]+",launch) and
                any(p.is_dir() for p in artifact.glob("**/"+launch+".storyboardc")),
                "Missing compiled iOS launch storyboard")
    require(launch or info.get("UILaunchScreen"),"Missing iOS launch screen")
    with (artifact/info["CFBundleExecutable"]).open("rb") as f:
        header=f.read(32)
        require(len(header)==32,"Truncated iOS executable")
        magic,cpu,_,ty,count,length,_,_=struct.unpack("<8I",header)
        require(magic==0xfeedfacf and cpu==0x0100000c and ty==2 and 0<count<2001 and
                0<length<=1024*1024,"Expected thin ARM64 iOS device app executable")
        commands=f.read(length)
    off=0;seen=0
    for _ in range(count):
        require(off+8<=len(commands),"Truncated iOS load commands")
        cmd,n=struct.unpack_from("<2I",commands,off)
        require(n>=8 and n%8==0 and off+n<=len(commands),"Invalid iOS load command")
        if cmd==0x32:
            require(n>=24 and struct.unpack_from("<I",commands,off+8)[0]==2,
                    "Not an iOS device build (simulator or other platform)")
            seen+=1
        off+=n
    require(seen==1 and off==length,"Missing or ambiguous iOS build platform")


def ios(artifact,work,out,run,unsigned_dev=False):
    files=apple_bundle(artifact,"ios")
    ios_device_payload(artifact)
    codesign=None
    if unsigned_dev:
        require(not (artifact/"embedded.mobileprovision").exists() and
                not (artifact/"_CodeSignature").exists(),
                "The RESIGN-REQUIRED path accepts an unsigned build only; it never strips signing")
    else:
        require((artifact/"embedded.mobileprovision").is_file() and
                (artifact/"_CodeSignature/CodeResources").is_file(),
                "Signed IPA not generated: use a signed, provisioned device app or explicitly use --unsigned-ios-development.")
        if platform.system()!="Darwin":
            raise PackageUnavailable("macOS codesign verification is required before creating a signed IPA.")
        codesign=find_tool("codesign","AVS_CODESIGN")
        run([codesign,"--verify","--deep","--strict",artifact],cwd=work)
    expected={}
    with zipfile.ZipFile(out,"x",zipfile.ZIP_DEFLATED,compresslevel=5,allowZip64=True) as z:
        for file in files:
            member="Payload/"+artifact.name+"/"+file.relative_to(artifact).as_posix()
            expected[member]=digest(file)
            z.write(file,member)
    with zipfile.ZipFile(out) as z:
        require(set(z.namelist())==set(expected),"IPA payload membership mismatch")
        for member,h in expected.items():
            with z.open(member) as f:
                require(hashlib.file_digest(f,"sha256").hexdigest()==h,"IPA changed app bundle payload")
    if codesign:run([codesign,"--verify","--deep","--strict",artifact],cwd=work)


def android(artifact,work,out):
    require(artifact.is_file() and artifact.suffix.lower()==".apk","Verified Android release APK required")
    with zipfile.ZipFile(artifact) as z:
        names=set(z.namelist())
        require("AndroidManifest.xml" in names and "classes.dex" in names
                and any(n.startswith("lib/arm64-v8a/") and n.endswith("/libavs_ffi.so") for n in names),
                "Not an AVS Next APK")
        require(len(names)==len(z.namelist()) and z.testzip() is None,"APK integrity check failed")
    shutil.copy2(artifact,out)
    require(digest(artifact)==digest(out),"APK candidate changed while copying")


def create(target, artifact, output, version, *, run=run_tool, unsigned_ios_development=False):
    require(target in KINDS and re.fullmatch(r"[0-9A-Za-z][A-Za-z0-9._-]{0,79}",version),"Unsupported package identity")
    require(not unsigned_ios_development or target=="ios","Development resign flag is iOS only")
    require(artifact.exists() and not artifact.is_symlink(),"Missing or linked candidate")
    # output is a brand-new dir, never the build bundle or a user existing folder.
    raw=artifact.resolve()
    output=output.absolute()
    out_dir=output.resolve()
    require(target=="android" or not out_dir.is_relative_to(raw if raw.is_dir() else raw.parent),
            "Distribution output must be outside the application bundle")
    formats=KINDS[target]
    output.mkdir(parents=True,exist_ok=False)
    ext={"windows":"-Setup.exe","linux":".AppImage","macos":".dmg","ios":".ipa","android":".apk"}[target]
    if unsigned_ios_development:ext='-RESIGN-REQUIRED.ipa'
    result={"format":formats,"status":"NOT_GENERATED","runtimeVerified":False,"storeReady":False,
            "uploaded":False,"signature":"verified-existing" if target=="ios" else "not-attested"}
    try:
        with tempfile.TemporaryDirectory(prefix=".build-distribution-",dir=output) as tmp:
            work=Path(tmp)
            dest=work/("AVS-Next-"+version+ext)
            if target in ("windows","linux"):globals()[target](artifact.absolute(),work,dest,version,run)
            elif target=="android":android(artifact,work,dest)
            elif target=='ios':ios(artifact.absolute(),work,dest,run,unsigned_dev=unsigned_ios_development)
            else:macos(artifact.absolute(),work,dest,run)
            require(dest.is_file() and dest.stat().st_size>0,"Packager produced no file")
            checksum=digest(dest)
            final=output/dest.name
            dest.rename(final)
            require(digest(final)==checksum,"Packaged file changed")
        result.update(status="GENERATED_RESIGN_REQUIRED" if unsigned_ios_development else "GENERATED_LOCAL_CANDIDATE",
                      path=final.name,sha256=checksum,bytes=final.stat().st_size)
        if unsigned_ios_development:result["signature"]="unsigned-resign-required"
    except (OSError,ValueError,PackageUnavailable,subprocess.SubprocessError,zipfile.BadZipFile,
            plistlib.InvalidFileException) as e:
        result.update(reason=str(e),signature="not-attested")
    (output/"distribution.json").write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n",encoding="utf8")
    return result


def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("target",choices=KINDS)
    p.add_argument("application",type=Path)
    p.add_argument("new_output_directory",type=Path)
    p.add_argument("--version",required=True)
    p.add_argument("--unsigned-ios-development",action="store_true")
    args=p.parse_args()
    try:r=create(args.target,args.application,args.new_output_directory,args.version,unsigned_ios_development=args.unsigned_ios_development)
    except (OSError,ValueError) as e:
        p.error(str(e))
    print(json.dumps(r,ensure_ascii=False,indent=2))
    return 0 if r["status"].startswith("GENERATED_") else 2


if __name__=="__main__":
    raise SystemExit(main())
