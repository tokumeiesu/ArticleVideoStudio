# SPDX-License-Identifier: GPL-3.0-only
"""Local build acceleration without bypassing compilation, tests or signing."""
from contextlib import contextmanager
from dataclasses import dataclass
import ctypes
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import platform
import re
import shutil
import subprocess
import sys
import tempfile
import time

GIB = 1024**3
FORMAT = 1
NATIVE = {"Windows": "avs_ffi.dll", "Linux": "libavs_ffi.so", "Darwin": "libavs_ffi.dylib"}


class CacheError(RuntimeError):
    pass


class CacheBusy(CacheError):
    """An active cache writer still owns the OS lock."""


def info(message):
    print(message, flush=True)


def digest(p):
    with Path(p).open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def stable(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()).hexdigest()


def linked(p):
    try:
        st = p.lstat()
        return p.is_symlink() or bool(getattr(st, "st_file_attributes", 0) & 0x400)
    except FileNotFoundError:
        return False


def atomic_copy(source, dest):
    dest.parent.mkdir(parents=True, exist_ok=True)
    if linked(dest) or linked(dest.parent):
        raise CacheError("Linked cache output")
    with tempfile.NamedTemporaryFile(dir=dest.parent, prefix=".part-", delete=False) as stream:
        path = Path(stream.name)
        try:
            with source.open("rb") as f:
                shutil.copyfileobj(f, stream)
            stream.flush()
        except BaseException:
            stream.close()
            path.unlink(missing_ok=True)
            raise
    try:
        os.replace(path, dest)
    finally:
        path.unlink(missing_ok=True)


def atomic_bytes(dest, data):
    dest.parent.mkdir(parents=True, exist_ok=True)
    if linked(dest) or linked(dest.parent):
        raise CacheError("Linked receipt")
    with tempfile.NamedTemporaryFile(dir=dest.parent, prefix=".json-", delete=False) as f:
        f.write(data)
        path = Path(f.name)
    try:
        os.replace(path, dest)
    finally:
        path.unlink(missing_ok=True)


def atomic_json(dest,value):
    atomic_bytes(dest,(json.dumps(value,ensure_ascii=False,indent=2)+"\n").encode())


@contextmanager
def lock(path, seconds=900):
    if linked(path) or linked(path.parent):
        raise CacheError("Linked cache lock")
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a+b", buffering=0) as stream:
        # Stable inode/handle: never unlink a live lock or base exclusion on
        # a pid file. The OS releases this lock even on a crash.
        if not stream.seek(0, os.SEEK_END):
            stream.write(b"1")
        stream.seek(0)
        deadline = time.monotonic() + seconds
        while True:
            try:
                if os.name == "nt":
                    import msvcrt
                    msvcrt.locking(stream.fileno(), msvcrt.LK_NBLCK, 1)
                else:
                    import fcntl
                    fcntl.flock(stream, fcntl.LOCK_EX | fcntl.LOCK_NB)
                break
            except OSError as e:
                if time.monotonic() >= deadline:
                    raise CacheBusy("Build cache is busy; retry after the other build") from e
                time.sleep(.1)
        try:
            yield
        finally:
            stream.seek(0)
            if os.name == "nt":
                msvcrt.locking(stream.fileno(), msvcrt.LK_UNLCK, 1)
            else:
                fcntl.flock(stream, fcntl.LOCK_UN)


def available_memory():
    values = []
    try:
        if os.name == "nt":
            # MEMORYSTATUSEX, seven DWORDLONG counters plus two DWORDs.
            class Memory(ctypes.Structure):
                _fields_ = [("length", ctypes.c_uint32), ("load", ctypes.c_uint32)] + [
                    (x, ctypes.c_ulonglong) for x in ("total_phys", "avail_phys", "total_page",
                    "avail_page", "total_virtual", "avail_virtual", "extended")]
            info = Memory()
            info.length = ctypes.sizeof(info)
            if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(info)):
                values.append(info.avail_phys)
        elif sys.platform.startswith("linux"):
            line = re.search(r"(?m)^MemAvailable:\s+(\d+)", Path("/proc/meminfo").read_text())
            if line:
                values.append(int(line[1]) * 1024)
            maxf, used = Path("/sys/fs/cgroup/memory.max"), Path("/sys/fs/cgroup/memory.current")
            if maxf.is_file() and used.is_file():
                s = maxf.read_text().strip()
                if s.isdecimal():
                    values.append(max(0, int(s) - int(used.read_text())))
        else:
            cap = int(os.sysconf("SC_PHYS_PAGES")) * int(os.sysconf("SC_PAGE_SIZE"))
            if cap > 0:
                values.append(cap // 2)
    except (OSError, ValueError, AttributeError, TypeError):
        pass
    return min(values) if values else 4 * GIB


@dataclass(frozen=True)
class Budget:
    cargo: int
    flutter: int
    overlap: bool


def budget(cpu=None, memory=None, environ=None):
    environ = os.environ if environ is None else environ
    if cpu is None:
        cpu = len(os.sched_getaffinity(0)) if hasattr(os, "sched_getaffinity") else os.cpu_count()
    cpu = max(1, cpu or 1)
    mem = available_memory() if memory is None else memory
    allowed = min(8, max(1, cpu - 1), max(1, mem // (2 * GIB)))
    requested = environ.get("AVS_NEXT_BUILD_JOBS", "").strip()
    if requested:
        if not requested.isascii() or not requested.isdecimal() or len(requested) > 2 or int(requested) < 1:
            raise ValueError("AVS_NEXT_BUILD_JOBS must be 1..99")
        allowed = min(allowed, int(requested))
    overlap = cpu >= 4 and mem >= 6 * GIB and allowed >= 2 and environ.get("AVS_NEXT_BUILD_SERIAL") != "1"
    return Budget(max(1, allowed - int(overlap)), max(1, min(6, allowed, mem // (2 * GIB))), overlap)


def build_cache_root(source, environ=None):
    environ = os.environ if environ is None else environ
    value = environ.get("AVS_NEXT_BUILD_CACHE")
    if value == "off":
        return None
    if value:
        root = Path(value)
        if not root.is_absolute():
            raise CacheError("AVS_NEXT_BUILD_CACHE needs an absolute path or off")
    elif os.name == "nt":
        root = Path(environ.get("LOCALAPPDATA", Path.home())) / "AVS-Next" / "BuildCache"
    else:
        root = Path(environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "avs-next" / "build-v1"
    source = Path(source).resolve()
    path = root.resolve()
    if path.is_relative_to(source) or source.is_relative_to(path) or any(linked(p) for p in (root,*root.parents)):
        raise CacheError("Unsafe build cache boundary")
    root.mkdir(parents=True, exist_ok=True)
    return root


def projected(source):
    manifest = json.loads((source / "NEXT-MANIFEST.json").read_text(encoding="utf8"))
    files = manifest.get("files")
    if not isinstance(files, dict) or not {"Core/Cargo.toml","Tests/native_smoke.py"} <= files.keys():
        raise CacheError("Build cache needs canonical Rust and test inventories")
    result = {}
    for n, h in files.items():
        if not n.startswith(("Core/","Tests/")):
            continue
        p = PurePosixPath(n)
        if p.as_posix() != n or any(x in (".","..") or any(c in x for c in "\\:\0") for x in p.parts):
            raise CacheError("Unsafe Rust source path")
        if re.fullmatch(r"[0-9a-f]{64}", str(h)) is None:
            raise CacheError("Invalid source manifest hash")
        result[n] = h
    return result


def stage_test_fixtures(source, work):
    """Materialize and verify manifest-listed test inputs in the private work area."""
    files={n:h for n,h in projected(source).items() if n.startswith("Tests/")}
    target=work/"Tests"
    target.mkdir()
    for name,expected in files.items():
        origin=source/name
        if linked(origin) or not origin.is_file() or not origin.resolve().is_relative_to((source/"Tests").resolve()):
            raise CacheError("Missing or unsafe test input: "+name)
        destination=work/name
        destination.parent.mkdir(parents=True,exist_ok=True)
        shutil.copyfile(origin,destination)
        if digest(destination)!=expected:
            raise CacheError("Test input differs from manifest: "+name)
    return target


def check_projection(root, files, *, local_generated=False):
    on_disk = set()
    for top in ("Core","Tests"):
        folder = root / top
        if linked(folder) or not folder.is_dir():
            raise CacheError("Missing/linked Rust cache input directory")
        for base, dirs, names in os.walk(folder,followlinks=False):
            base = Path(base)
            for name in [*dirs,*names]:
                if linked(base/name):
                    raise CacheError("Linked Rust cache input")
            if base == folder and top == "Core" and local_generated and "target" in dirs:
                dirs.remove("target")
            for name in names:
                p = base / name
                n = p.relative_to(root).as_posix()
                if local_generated and n == "Core/Cargo.lock" and n not in files:
                    continue
                if n not in files or not p.is_file() or digest(p) != files[n]:
                    raise CacheError("Rust cache source verification failed: "+n)
                on_disk.add(n)
    if on_disk != set(files):
        raise CacheError("Missing Rust cache source/fixtures")


def snapshot(source, snapshots, files):
    dest = snapshots / stable(files)[:24]
    if linked(dest):
        raise CacheError("Linked compiler input snapshot")
    if dest.exists():
        check_projection(dest, files, local_generated=True)
        return dest, "warm source"
    check_projection(source, files)
    with tempfile.TemporaryDirectory(dir=snapshots, prefix=".input-") as tmp:
        staged = Path(tmp) / "source"
        for n in sorted(files):
            q = staged / n
            q.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(source/n, q)
        check_projection(staged, files)
        staged.rename(dest)
    return dest, "cold source"


# Cargo's fingerprints remain authoritative for compilation. The cache
# namespace is also isolated across target environments, compilers and flags.
# Values are hashed together and never written to the diagnostic JSON.
def rust_identity(cargo, rustc, target, env):
    def capture(*args):
        return subprocess.check_output(list(map(str,args)), env=env, text=True, encoding="utf8",
                                       errors="replace", timeout=30).strip()
    configured_rustc=env.get("RUSTC") or rustc
    rust = capture(configured_rustc,"-vV")
    cargo_v = capture(cargo,"-V")
    host = re.search(r"(?m)^host:\s*([A-Za-z0-9_-]+)$", rust)
    if not host:
        raise CacheError("Unable to identify the host Rust compiler")
    sensitive_prefixes = ("CARGO_", "RUST", "CC", "CXX", "CPP", "CFLAGS", "CMAKE", "AR", "LD", "PKG_CONFIG",
                          "SDKROOT", "MACOSX_", "ANDROID_", "VCTOOLS", "WINDOWSSDK", "CROSS", "AVS_")
    keys = {k: v for k,v in env.items() if k.upper() in ("PATH","INCLUDE","LIB","LIBPATH")
            or k.upper().startswith(sensitive_prefixes)}
    for k in ("CARGO_TARGET_DIR","CARGO_BUILD_JOBS","CARGO_NET_OFFLINE",
              "AVS_NEXT_BUILD_CACHE","AVS_NEXT_BUILD_SERIAL","AVS_NEXT_BUILD_JOBS",
              "AVS_NEXT_DEPS_OFFLINE","AVS_NEXT_REFRESH_DEPENDENCIES",
              "AVS_NEXT_OS_PARALLEL_LANE"):
        keys.pop(k,None)
    configs = {}
    for root in (Path(env.get("CARGO_HOME",Path.home()/".cargo")),):
        for n in ("config","config.toml"):
            p = root / n
            if p.is_file():
                configs[str(p)] = digest(p)
    commands = {}
    executables=("cc","c++","clang","clang++","cl","link","lld-link","ld","ar")
    wrappers=[env[k] for k in ("RUSTC_WRAPPER","RUSTC_WORKSPACE_WRAPPER","CC","CXX","AR") if env.get(k)]
    for name in (*executables,*wrappers):
        f = shutil.which(name,path=env.get("PATH"))
        if f:
            stat = Path(f).stat()
            commands[name] = [str(Path(f).resolve()),stat.st_size,stat.st_mtime_ns]
    # This routine only builds the desktop host ABI. On Windows the Android
    # pipeline runs the same host workspace tests and host release library as
    # the Windows pipeline; its NDK cross-build has a separate cache path.
    # Preserve the original Windows key for identical compiler/config/env.
    host_scope = "windows" if platform.system() == "Windows" and target == "android" else target
    key = stable([FORMAT, platform.system(), platform.machine(),host_scope,str(cargo), str(rustc),
                  rust,cargo_v,configs,keys,commands])[:24]
    return key, host[1]


def scoped_run(args, cwd, env):
    argv = list(map(str,args))
    info("> "+subprocess.list2cmdline(argv))
    with subprocess.Popen(argv,cwd=cwd,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,
                          text=True,encoding="utf8",errors="replace") as process:
        for line in process.stdout:
            info(line.rstrip())
        code = process.wait()
    if code:
        raise subprocess.CalledProcessError(code,argv)


class Timings:
    def __init__(self, path):
        self.path = path
        self.stages = {}
        self.results = {}
        self.started = time.monotonic()

    def run(self, name, fn):
        start = time.monotonic()
        info("[STAGE] "+name)
        try:
            result = fn()
        except BaseException:
            self.results[name] = "STOP"
            raise
        else:
            self.results[name] = "PASS"
            return result
        finally:
            elapsed = round(time.monotonic()-start,3)
            self.stages[name] = elapsed
            info(f"[TIMING] {name}: {elapsed:.3f} s ({self.results[name]})")

    def write(self, extra):
        atomic_json(self.path,dict(schema=1,elapsedSeconds=round(time.monotonic()-self.started,3),
                                   stages={n:{"seconds":s,"status":self.results[n]} for n,s in self.stages.items()},**extra))


def host_rust(source, work, cargo, rustc, target, cache, jobs, gate, notes, *,
              environ=None, call=scoped_run, identity=rust_identity):
    """Run both host profiles every time; only compiler inputs/outputs are cached."""
    env = dict(os.environ if environ is None else environ)
    env.pop("CARGO_BUILD_TARGET",None)
    env["CARGO_BUILD_JOBS"] = str(jobs)
    offline = env.get("AVS_NEXT_DEPS_OFFLINE") == "1" or env.get("CARGO_NET_OFFLINE","").lower() in ("1","true")
    refresh = env.get("AVS_NEXT_REFRESH_DEPENDENCIES") == "1"
    if offline and refresh:
        return gate("Rust dependency policy",lambda: (_ for _ in ()).throw(CacheError("Cannot refresh dependencies offline")))
    expected = projected(source)
    def compile_at(core,out,host=None,receipt=None):
        argv = [cargo]
        env["CARGO_TARGET_DIR"] = str(out)
        arch = ["--target",host] if host else []
        fixed = core/"Cargo.lock"
        if linked(fixed):
            raise CacheError("Linked Cargo.lock")
        has_lock = fixed.is_file()
        pin = expected.get("Core/Cargo.lock")
        if pin and (not has_lock or digest(fixed)!=pin):
            raise CacheError("Canonical Cargo.lock mismatch")
        if receipt and receipt.is_file():
            if linked(receipt) or not has_lock or receipt.read_text().strip()!=digest(fixed):
                raise CacheError("Cached Cargo.lock failed hash verification")
        if refresh and has_lock and not pin:
            # Generated only, never touch a canonical lockfile. Retain the old receipt on disk.
            retired = fixed.with_name("Cargo.lock.previous-"+str(time.time_ns()))
            if receipt:
                # Put archived locks outside the immutable Core projection.
                retired = receipt.parent / retired.name
            fixed.rename(retired)
            if receipt: receipt.unlink(missing_ok=True)
            has_lock=False
        if offline and not has_lock:
            return gate("Rust dependency cache",lambda: (_ for _ in ()).throw(CacheError("No pinned Cargo.lock for offline build")))
        flags = ["--locked"] if has_lock else []
        if has_lock:
            try:
                call([*argv,"fetch","--offline","--locked",*arch],core,env)
            except subprocess.CalledProcessError:
                if offline:
                    return gate("Rust dependency cache",lambda: (_ for _ in ()).throw(CacheError("Pinned Rust dependencies not available offline")))
            else:
                flags += ["--offline"]
        if offline and "--offline" not in flags:
            flags += ["--offline"]
        tested = gate("Rust workspace tests",lambda:call([*argv,"test","--workspace",*arch,*flags],core,env))
        if fixed.is_file() and "--locked" not in flags:
            flags+=["--locked"]
        native = gate("Rust release library",lambda:call([*argv,"build","-p","avs_ffi","--release",*arch,*flags],core,env))
        if receipt and fixed.is_file():
            atomic_bytes(receipt,(digest(fixed)+"\n").encode("ascii"))
        if not native: return False
        lib = NATIVE.get(platform.system())
        if not lib:
            return gate("Rust release library copy",lambda: (_ for _ in ()).throw(CacheError("Unsupported Rust host ABI")))
        from_dir = out / (host or "") / "release"
        dest = work/"Core/target/release"/lib
        if from_dir.resolve() != dest.parent.resolve():
            p = from_dir/lib
            if linked(p) or not p.is_file():
                raise CacheError("Host library missing or linked")
            checksum = digest(p)
            atomic_copy(p,dest)
            if checksum != digest(dest) or checksum != digest(p):
                raise CacheError("Host library copied inconsistently")
        return True
    def compile_isolated():
        fixtures = work/"Tests"
        if not fixtures.exists():
            # Native smoke uses the verified source directly. The private
            # Cargo workspace needs its own sibling fixtures only on this
            # route; cached Cargo uses its own fingerprinted snapshot.
            check_projection(source, expected)
            shutil.copytree(source/"Tests", fixtures)
        return compile_at(work/"Core", work/"Core/target")
    if cache is None:
        notes["rustCache"] = "disabled"
        return compile_isolated()
    entered = False
    try:
        key, host = identity(cargo,rustc,target,env)
        area = cache/"rust"/key
        area.mkdir(parents=True,exist_ok=True)
        if any(linked(p) for p in (area,area.parent,area/"target",area/"src")):
            raise CacheError("Linked Rust cache")
        wait = time.monotonic()
        shared_host = platform.system() == "Windows" and target in ("windows", "android")
        # Heavy cold Windows host compilation can exceed 55 minutes. Bound
        # waiting to two hours; never double-build a valid shared workspace.
        with lock(area/"hold", seconds=7200 if shared_host else 900):
            notes["rustCacheWaitSeconds"] = round(time.monotonic()-wait,3)
            snapshots=area/"src"
            snapshots.mkdir(exist_ok=True)
            cached, mode = snapshot(source,snapshots,expected)
            notes.update(rustCache=mode,rustCompilerKey=key)
            info("[CACHE] Rust "+mode+"; tests still execute")
            receipt=cached/"cargo-lock.sha256"
            # Setup/cache damage may fall back, but once a compile gate runs
            # a test failure is recorded and never bypassed with a retry.
            if linked(receipt) or receipt.exists() and (
                not (cached/"Core/Cargo.lock").is_file() or receipt.read_text().strip()!=digest(cached/"Core/Cargo.lock")):
                raise CacheError("Cached Cargo.lock failed hash verification")
            entered=True
            result=compile_at(cached/"Core",area/"target",host,receipt)
            check_projection(cached,expected,local_generated=True)
            return result
    except (OSError,CacheError,ValueError,subprocess.SubprocessError) as error:
        if isinstance(error,CacheBusy) and platform.system() == "Windows" and target in ("windows","android"):
            notes["rustCache"] = "shared cache busy"
            notes["rustCacheWaitSeconds"] = round(time.monotonic()-wait,3)
            return gate("Rust shared host cache lock",lambda: (_ for _ in ()).throw(error))
        if entered:
            return gate("Rust cache integrity",lambda: (_ for _ in ()).throw(error))
        notes["rustCache"] = "isolated fallback"
        info("[WARN] Rust cache unusable; isolated build: "+str(error))
        return compile_isolated()


def flutter_fingerprint(flutter):
    sdk = Path(flutter).resolve().parent.parent
    receipts = [sdk/"bin/cache/flutter.version.json",sdk/"bin/cache/engine.stamp", sdk/"bin/cache/dart-sdk/version"]
    if not any(p.is_file() for p in receipts):
        raise CacheError("Flutter SDK receipts not found")
    return {p.name:digest(p) for p in receipts if p.is_file()}


def flutter_pub(flutter, app, target, cache, run, notes, *, environ=None, fingerprint=flutter_fingerprint):
    env = os.environ if environ is None else environ
    offline=env.get("AVS_NEXT_DEPS_OFFLINE")=="1"
    refresh=env.get("AVS_NEXT_REFRESH_DEPENDENCIES")=="1"
    if offline and refresh:
        raise CacheError("Cannot refresh dependencies offline")
    lockfile=app/"pubspec.lock"
    spec=app/"pubspec.yaml"
    def run_get(*flags):
        return run(flutter,"pub","get",*flags,cwd=app)
    if cache is None or (app/"pubspec_overrides.yaml").exists() or re.search(
            r"(?m)^\s*(?:path|git):",spec.read_text(encoding="utf8")):
        notes["pubLock"]="uncached resolver"
        if offline:
            if not lockfile.is_file(): raise CacheError("No pinned pubspec.lock for offline build")
            return run_get("--offline","--enforce-lockfile")
        return run_get()
    try:
        key=stable([FORMAT,platform.system(),target,digest(spec),fingerprint(flutter),
                    env.get("PUB_HOSTED_URL"),env.get("PUB_CACHE"),env.get("FLUTTER_STORAGE_BASE_URL")])[:24]
    except (OSError,CacheError):
        if offline:raise
        notes["pubLock"]="no verified SDK identity"
        return run_get()
    area=cache/"pub"/key
    area.mkdir(parents=True,exist_ok=True)
    if any(linked(p) for p in (area,area.parent,area/"lock.yaml",area/"lock.sha")):
        raise CacheError("Linked pub cache")
    with lock(area/"hold"):
        saved, proof=area/"lock.yaml",area/"lock.sha"
        warm=saved.is_file() and proof.is_file() and proof.read_text().strip()==digest(saved)
        if warm and not refresh:
            atomic_copy(saved,lockfile)
            try:
                run_get("--offline","--enforce-lockfile")
            except subprocess.CalledProcessError:
                if offline:raise
                # Missing bytes can be downloaded, but the approved resolution is not changed.
                run_get("--enforce-lockfile")
                notes["pubLock"]="pinned online fetch"
            else:
                notes["pubLock"]="warm pinned offline"
            if digest(saved)!=digest(lockfile):raise CacheError("pub changed the pinned dependency resolution")
        else:
            if offline: raise CacheError("No verified pub dependency resolution available offline")
            run_get()
            if not lockfile.is_file():raise CacheError("pub did not generate a dependency lockfile")
            atomic_copy(lockfile,saved)
            atomic_bytes(proof,(digest(saved)+"\n").encode("ascii"))
            notes["pubLock"]="cold resolution" if not refresh else "refreshed resolution"


def cmake_jobs(limit, *, environ=None, cpus=None):
    """Honor the Manager's lane concurrency bound, even with --parallel."""
    env=os.environ if environ is None else environ
    host=os.cpu_count() if cpus is None else cpus
    jobs=max(1,min(limit,host or 1))
    for name in ('CMAKE_BUILD_PARALLEL_LEVEL','AVS_NEXT_BUILD_JOBS'):
        value=env.get(name,'').strip()
        if re.fullmatch(r'[0-9]{1,2}',value) and int(value)>0:
            jobs=min(jobs,int(value))
    return jobs
