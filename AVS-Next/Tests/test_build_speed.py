# SPDX-License-Identifier: GPL-3.0-only
"""Cache, fail-safe and genuinely independent phase regression tests."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import threading
import time
import unittest

sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"Tools"))
import build_speed as b


class Speed(unittest.TestCase):
    def setUp(self):
        self.temp=tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.base=Path(self.temp.name)
        self.source=self.base/"source"
        self.cache=self.base/"cache"
        self.cache.mkdir()
        self.work=self.base/"work"
        self.populate(self.source)
        self.populate(self.work)
        self.commands=[]
        self.events=[]
        self.notes={}
        self.identity=lambda *a:("tool-a","host-a")

    def populate(self,source):
        (source/"Core/src").mkdir(parents=True)
        (source/"Tests").mkdir()
        sample={"Core/Cargo.toml":"[workspace]\n","Core/src/lib.rs":"fixture",
                "Tests/native_smoke.py":"# fixture\n"}
        for n,data in sample.items():(source/n).write_text(data,encoding="utf8")
        self.manifest(source)

    @staticmethod
    def manifest(source):
        m={p.relative_to(source).as_posix():b.digest(p) for k in ("Core","Tests") for p in (source/k).rglob("*") if p.is_file()}
        (source/"NEXT-MANIFEST.json").write_text(json.dumps({"files":m}),encoding="utf8")

    def guest(self,args,cwd,env):
        self.commands.append((list(args),cwd,dict(env)))
        if args[1]=="test" and not (cwd/"Cargo.lock").exists():
            (cwd/"Cargo.lock").write_text("fixture lock",encoding="utf8")
        if args[1]=="build":
            host=args[args.index("--target")+1] if "--target" in args else ""
            kind=b.NATIVE[b.platform.system()]
            lib=Path(env["CARGO_TARGET_DIR"])/host/"release"/kind
            lib.parent.mkdir(parents=True,exist_ok=True)
            lib.write_bytes(b"fixture cdylib")

    def gate(self,label,fn):
        try:fn()
        except (ValueError,b.CacheError,subprocess.SubprocessError) as e:
            self.events.append((label,False,str(e)));return False
        self.events.append((label,True,""));return True

    def test_memory_and_cpu_limits_are_conservative(self):
        self.assertEqual(b.budget(1,32*b.GIB,{}),b.Budget(1,1,False))
        self.assertEqual(b.budget(32,2*b.GIB,{}),b.Budget(1,1,False))
        self.assertEqual(b.budget(16,32*b.GIB,{"AVS_NEXT_BUILD_JOBS":"2"}),b.Budget(1,2,True))
        self.assertFalse(b.budget(16,32*b.GIB,{"AVS_NEXT_BUILD_SERIAL":"1"}).overlap)
        with self.assertRaisesRegex(ValueError,"JOBS"):b.budget(16,32*b.GIB,{"AVS_NEXT_BUILD_JOBS":"999"})

    def test_stable_projection_ignores_generated_lock_and_keeps_mtime(self):
        root=self.cache/"src";root.mkdir()
        files=b.projected(self.source)
        a,n=b.snapshot(self.source,root,files)
        mt=(a/"Core/src/lib.rs").stat().st_mtime_ns
        (a/"Core/Cargo.lock").write_text("fixture generated")
        b.check_projection(a,files,local_generated=True)
        x,warm=b.snapshot(self.source,root,files)
        self.assertEqual(a,x)
        self.assertEqual([n,warm],["cold source","warm source"])
        self.assertEqual(mt,(x/"Core/src/lib.rs").stat().st_mtime_ns)

    def test_altered_test_input_changes_snapshots_even_when_core_unchanged(self):
        area=self.cache/"src";area.mkdir()
        a,_=b.snapshot(self.source,area,b.projected(self.source))
        (self.source/"Tests/native_smoke.py").write_text("# changed\n")
        self.manifest(self.source)
        q,_=b.snapshot(self.source,area,b.projected(self.source))
        self.assertNotEqual(a,q)

    def test_extra_or_corrupt_cached_source_not_consumed(self):
        area=self.cache/"src";area.mkdir()
        files=b.projected(self.source)
        a,_=b.snapshot(self.source,area,files)
        (a/"Core/src/lib.rs").write_text("changed behind tool's back")
        with self.assertRaisesRegex(b.CacheError,"verification failed"):b.snapshot(self.source,area,files)

    def test_same_cache_is_exclusive_and_reusable_after_release(self):
        f=self.cache/"hold"
        errors=[]
        with b.lock(f):
            def contend():
                try:
                    with b.lock(f,seconds=.15):
                        errors.append(False)
                except b.CacheError:errors.append(True)
            t=threading.Thread(target=contend);t.start();t.join(timeout=3)
            self.assertEqual(errors,[True])
        with b.lock(f,seconds=.1):
            self.assertTrue(f.is_file())

    def test_scoped_cargo_profiles_and_unchanged_tests_rerun(self):
        for index in range(2):
            job=self.base/f"job{index}";self.populate(job)
            r=b.host_rust(self.source,job,"cargo","rustc","windows",self.cache,3,self.gate,self.notes,
                          environ={"CARGO_TARGET_DIR":"ignored"},call=self.guest,identity=self.identity)
            self.assertTrue(r)
            self.assertTrue((job/"Core/target/release"/b.NATIVE[b.platform.system()]).is_file())
        self.assertEqual([c[0][1] for c in self.commands],["test","build","fetch","test","build"])
        cold,warm=self.commands[0],self.commands[3]
        self.assertEqual(cold[1],warm[1])
        self.assertIn("--locked",warm[0])
        self.assertIn("--offline",warm[0])
        self.assertEqual(warm[2]["CARGO_BUILD_JOBS"],"3")
        self.assertNotEqual(warm[2]["CARGO_TARGET_DIR"],"ignored")
        self.assertEqual(self.notes["rustCache"],"warm source")

    def test_windows_and_android_reuse_native_cargo_outputs_not_test_result(self):
        from unittest.mock import patch
        def versions(argv, **kwargs):
            return "host: x86_64-pc-windows-msvc" if argv[-1]=="-vV" else "cargo test version"
        with patch.object(b.platform,"system",return_value="Windows"), patch.object(b.subprocess,"check_output",side_effect=versions):
            env={"CARGO_HOME":str(self.cache/"fixture-cargo-home"),"PATH":""}
            win=b.rust_identity("cargo","rustc","windows",env)
            self.assertEqual(win,b.rust_identity("cargo","rustc","android",env))
            self.assertEqual(b.rust_identity("cargo","rustc","windows",dict(env,AVS_NEXT_OS_PARALLEL_LANE="native")),
                             b.rust_identity("cargo","rustc","android",dict(env,AVS_NEXT_OS_PARALLEL_LANE="android")))
            self.assertNotEqual(win,b.rust_identity("cargo","rustc","android",dict(env,PATH="another toolchain")))
            self.assertNotEqual(win,b.rust_identity("cargo","rustc","linux",env))
            self.assertNotEqual(win,b.rust_identity("cargo","rustc","android",dict(env,RUSTFLAGS="-C opt-level=1")))
            self.assertNotEqual(win,b.rust_identity("cargo","rustc","android",dict(env,ANDROID_NDK_HOME="different")))
            for target in ("windows","android"):
                job=self.base/target;self.populate(job)
                self.assertTrue(b.host_rust(self.source,job,"cargo","rustc",target,self.cache,2,self.gate,self.notes,
                                            environ=env,call=self.guest))
                self.assertEqual((job/"Core/target/release/avs_ffi.dll").read_bytes(),b"fixture cdylib")
            self.assertEqual([c[0][1] for c in self.commands],["test","build","fetch","test","build"])
            self.assertEqual(self.commands[0][1],self.commands[3][1])
            self.assertEqual(self.commands[0][2]["CARGO_TARGET_DIR"],self.commands[3][2]["CARGO_TARGET_DIR"])
            self.assertEqual(self.notes["rustCache"],"warm source")
        with patch.object(b.platform,"system",return_value="Linux"), patch.object(b.subprocess,"check_output",side_effect=versions):
            self.assertNotEqual(b.rust_identity("cargo","rustc","windows",env),
                                b.rust_identity("cargo","rustc","android",env))

    def test_shared_host_lock_wait_does_not_spawn_duplicate_compile(self):
        from unittest.mock import patch
        with patch.object(b.platform,"system",return_value="Windows"), patch.object(b,"lock",side_effect=b.CacheBusy("busy")) as held:
            self.assertFalse(b.host_rust(self.source,self.work,"cargo","rustc","android",self.cache,2,self.gate,self.notes,
                                         environ={},call=self.guest,identity=self.identity))
        self.assertEqual(held.call_args.kwargs["seconds"],7200)
        self.assertEqual(self.commands,[])
        self.assertEqual(self.events[0][:2],("Rust shared host cache lock",False))

    def test_cached_host_does_not_copy_private_test_fixtures(self):
        shutil.rmtree(self.work/"Tests")
        self.assertTrue(b.host_rust(self.source,self.work,"cargo","rustc","windows",self.cache,1,
                                   self.gate,self.notes,environ={},call=self.guest,identity=self.identity))
        self.assertFalse((self.work/"Tests").exists())
        self.assertTrue((self.commands[0][1].parent/"Tests/native_smoke.py").is_file())

    def test_uncached_and_rejected_cache_keep_private_test_fixtures(self):
        for i,cache in enumerate((None,self.cache)):
            job=self.base/f"isolated_fixture_{i}";self.populate(job)
            shutil.rmtree(job/"Tests")
            def unavailable(*args):
                raise b.CacheError("fixture cache rejected before gates")
            self.assertTrue(b.host_rust(self.source,job,"cargo","rustc","windows",cache,1,
                                       self.gate,self.notes,environ={},call=self.guest,identity=unavailable))
            self.assertEqual(b.digest(job/"Tests/native_smoke.py"),b.digest(self.source/"Tests/native_smoke.py"))

    def test_rust_test_failure_still_reported_and_not_retried(self):
        def call(a,cwd,e):
            if a[1]=="test":
                self.commands.append((a,cwd,e))
                raise subprocess.CalledProcessError(101,a)
            self.guest(a,cwd,e)
        self.assertTrue(b.host_rust(self.source,self.work,"cargo","rustc","linux",self.cache,4,self.gate,
                                    self.notes,environ={},call=call,identity=self.identity))
        self.assertEqual([c[0][1] for c in self.commands],["test","build"])
        self.assertEqual(self.events[0][:2],("Rust workspace tests",False))

    def test_offline_cold_never_invokes_a_network_fetch(self):
        result=b.host_rust(self.source,self.work,"cargo","rustc","linux",self.cache,2,self.gate,self.notes,
                           environ={"AVS_NEXT_DEPS_OFFLINE":"1"},call=self.guest,identity=self.identity)
        self.assertFalse(result)
        self.assertEqual(self.commands,[])
        self.assertEqual(self.events[0][:2],("Rust dependency cache",False))

    def test_linked_cache_rejected_where_supported(self):
        root=self.base/"other"
        root.mkdir()
        alias=self.base/"link"
        try:alias.symlink_to(root,target_is_directory=True)
        except OSError:self.skipTest("symlinks unavailable on this owner workstation")
        with self.assertRaisesRegex(b.CacheError,"boundary"):
            b.build_cache_root(self.source,{"AVS_NEXT_BUILD_CACHE":str(alias)})

    def test_source_is_never_a_cache_destination(self):
        with self.assertRaisesRegex(b.CacheError,"boundary"):
            b.build_cache_root(self.source,{"AVS_NEXT_BUILD_CACHE":str(self.source/"owned")})

    def app(self,name,extra=""):
        app=self.base/name
        app.mkdir()
        (app/"pubspec.yaml").write_text(f"name: avs\n{extra}",encoding="utf8")
        return app

    def pub(self,app,offline_missing=False,options=None,target="linux",sdk="framework-a"):
        def runner(*args,cwd):
            self.commands.append(args)
            if "--enforce-lockfile" in args:
                if "--offline" in args and offline_missing:raise subprocess.CalledProcessError(1,args)
                self.assertTrue((cwd/"pubspec.lock").is_file())
            else:(cwd/"pubspec.lock").write_text("packages: stable\n",encoding="utf8")
        b.flutter_pub("flutter",app,target,self.cache,runner,self.notes,environ=options or {},
                      fingerprint=lambda _:{"sdk":sdk})

    def test_pub_reuses_only_lock_regenerating_per_tree_metadata(self):
        a=self.app("build-one");z=self.app("build-two")
        self.pub(a)
        self.pub(z)
        self.assertEqual(self.notes["pubLock"],"warm pinned offline")
        self.assertEqual(self.commands[1][-2:],("--offline","--enforce-lockfile"))
        self.assertEqual((a/"pubspec.lock").read_bytes(),(z/"pubspec.lock").read_bytes())
        self.assertFalse((z/".dart_tool").exists())

    def test_incomplete_offline_registry_falls_back_to_same_lock(self):
        self.pub(self.app("first"))
        self.pub(self.app("second"),offline_missing=True)
        self.assertEqual(self.notes["pubLock"],"pinned online fetch")
        self.assertEqual(self.commands[-1][-1],"--enforce-lockfile")
        self.assertNotIn("--offline",self.commands[-1])

    def test_different_sdk_or_target_is_never_admitted_as_warm(self):
        self.pub(self.app("first"))
        self.pub(self.app("second"),sdk="changed")
        self.assertEqual(self.notes["pubLock"],"cold resolution")
        self.pub(self.app("third"),target="other")
        self.assertEqual(self.notes["pubLock"],"cold resolution")
        self.assertTrue(all("--enforce-lockfile" not in a for a in self.commands))

    def test_flutter_local_git_and_offline_guard(self):
        self.pub(self.app("local","    path: ../plugin\n"))
        self.assertEqual(self.notes["pubLock"],"uncached resolver")
        with self.assertRaisesRegex(b.CacheError,"No verified pub"):
            self.pub(self.app("offline"),options={"AVS_NEXT_DEPS_OFFLINE":"1"})
        self.assertEqual(len(self.commands),1)

    def test_diagnostics_distinguish_stopped_gates(self):
        timing=b.Timings(self.base/"build-timing.json")
        timing.run("ok",lambda:None)
        with self.assertRaises(ValueError):
            timing.run("broken",lambda: (_ for _ in ()).throw(ValueError("stop")))
        timing.write({"target":"linux"})
        j=json.loads(timing.path.read_text())
        self.assertEqual(j["stages"]["broken"]["status"],"STOP")
        self.assertEqual(j["stages"]["ok"]["status"],"PASS")
        self.assertGreaterEqual(j["elapsedSeconds"],0)


if __name__ == "__main__":
    unittest.main()

