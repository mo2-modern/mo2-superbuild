# TEMPORARY hand-over note — delete this file before `cutting-edge` is merged anywhere

Written 2026-12-03 when the "everything to cutting edge" work moved from the laptop to the desktop
PC. It records what is done, what is not, and what a fresh machine needs. It is not documentation.
`docs/` and `README.md` were brought in line with this branch on 2026-12-03; where this note and
they disagree, they are right.

## Where things stand

Branch `cutting-edge` exists in the superbuild and in four submodules (cmake_common, modorganizer,
plugin_python, usvfs). One commit per step.
The last build (desktop PC, 2026-12-03, after step 6b, from a deleted `build\` and `install\`) was
0 errors and one warning that is not from this branch (trap 7), and `ModOrganizer.exe` started as
an empty portable instance.

| Step | Component | Old | New | Result | Commits |
| --- | --- | --- | --- | --- | --- |
| 0 | Baseline build + install | — | — | green, 0 warnings | — |
| 2 | microsoft/vcpkg baseline (root manifest, usvfs, `vcpkg` submodule) | `6e8a494b` | `aa511889` | green, no port changed | superbuild `80002c6`, usvfs `bfa673e` |
| 3 | spdlog | 1.15.3 (mo2-modern registry) | 1.17.0 (microsoft/vcpkg) | green, usvfs x86+x64 rebuilt, no source change | superbuild `622af3b`, usvfs `f9d613f` |
| 4 | pybind11 | 2.13.6 | 3.1.0 | green after one source fix; plugin_python tests pass | superbuild `531515a`, plugin_python `09bbf3b` |
| 5 | Python | 3.14 | 3.15.2 | green, start test passed | superbuild `a1273c5`, cmake_common `725f749` |
| 6a | mo2-dds-header (DirectXTex `DDS.h`) | jun2024 | may2026 | green after a port fix | superbuild `018abdf` |
| 6b | asmjit | `fb9f82c` (2016-11-11) | upstream master `c5e044a` (2026-11-25) | green: generated code byte-identical, usvfs suites 12/12, start test passed; game launch verified by Leo, see below | usvfs `72ef1e9`, superbuild: the commit after `9a89324` |
| 7 | Full clean rebuild, wipe and reinstall `install\` | | | green at superbuild `872d6bd`, usvfs `72ef1e9`: 0 errors, 1 warning not from this branch, 1222 files installed | — |
| 8 | Start test from a copy, read the log | | | passed on the clean rebuild, as a forced portable instance (see below) | — |

Already current, nothing to do: Qt 6.12.1, PyQt6 6.12.1, SIP 6.17.3, PyQt6-sip 13.13.1, aqtinstall
pin `4c759852`, 7zip 26.06, libloot 0.29.8, mo2-libbsarch 0.1.2, Explorer++ 1.4.0, the nine
stylesheets, the GitHub Actions majors, and every pin in `cmake/aqt-requirements.txt`.

Apart from the asmjit port in usvfs (see below), the only source fix is in plugin_python, `shared_cpp_owner.h`: pybind11 3 has smart_holder
built in, so its `std::shared_ptr<T>` caster no longer has the `holder` member that
`shared_cpp_owner_caster` replaces. `MO2_PYBIND11_SHARED_CPP_HOLDER` now opts each type (and
`const` type) out through pybind11's own trait
`copyable_holder_caster_shared_ptr_with_smart_holder_support_enabled`, and the caster for
`shared_ptr<const T>` is instantiated with `const T`.

The commits are signed with Leo's key (4BA9363188CBA710, on his YubiKey) and carry no tool
attribution. They were re-signed on 2026-12-03 before the first push, so earlier, unsigned ids such
as 7d34839 in cutting-edge.log name the same changes.

## Overlay ports, and what the registry must publish later

`vcpkg.json` now has `"overlay-ports": ["cmake/vcpkg-overlay-ports", "repos/usvfs/cmake/vcpkg-overlay-ports"]`.
The overlays are stand-ins for a `mo2-modern/vcpkg-registry` release that has not happened; nothing
was pushed to the registry. Once it publishes, delete the overlay and move the registry baseline
instead.

| Overlay | Why it exists | Registry must publish |
| --- | --- | --- |
| `cmake/vcpkg-overlay-ports/pybind11` | The registry port at 3.1.0. The registry port is kept (not microsoft/vcpkg's) because it sets `PYBIND11_NOPYTHON=ON` and has no `python3` dependency; microsoft's port would build CPython. | pybind11 3.1.0 |
| `cmake/vcpkg-overlay-ports/mo2-dds-header` | may2026, plus two fixes to the port: the download gets a version-specific file name and is installed as `DDS.h` with `RENAME`, and the DirectXTex licence is installed. | mo2-dds-header may2026 **with both port fixes** |
| `repos/usvfs/cmake/vcpkg-overlay-ports/asmjit` | Upstream master `c5e044a`, no source patch. It lives in usvfs because usvfs resolves through its own `vcpkg-configuration.json`; the root manifest lists the same directory so that both resolve the same asmjit. | asmjit `c5e044a` (the registry port's 906-line patch goes away) |

spdlog needs no overlay: it was taken out of the registry's `packages` list (root `vcpkg.json` and
`repos/usvfs/vcpkg-configuration.json`), so it now comes from microsoft/vcpkg with
`default-features: false` and the features `tz-offset`, `wchar`. The registry entry for spdlog
1.15.3 is dead weight until someone removes it.

## Registry side: prepared on 2026-12-03, not published

A clone of `mo2-modern/vcpkg-registry` next to the superbuild (`..\vcpkg-registry`) has a local
branch `cutting-edge`: `main` (`b30c422`) plus three signed commits, made by the port bump recipe
in ARCHITECTURE.md (port committed first, then `x-add-version`, folded into the same commit).
Nothing is pushed.

| Commit | Port | Version entry |
| --- | --- | --- |
| `3a60ae0` | pybind11 | `3.1.0` |
| `82be9b3` | mo2-dds-header, with both port fixes | `may2026` |
| `6b34bec` | asmjit, `asmjit.patch` removed, README row | `2026-11-25` (a `version-date`; it was the `version-string` `fb9f82c`) |

The ports are the overlays' files with LF line endings (the registry's `.gitattributes` asks for
LF); the asmjit portfile's first comment line no longer says "Overlay port". Checked: each version
entry's `git-tree` is the committed port tree, and a scratch manifest whose registry is the local
clone at `6b34bec` resolved and built all three for `x64-windows-static-md` and for
`x86-windows-static-md`, the two triplets usvfs uses. Not checked: a superbuild build against the
published registry.

asmjit is the last commit on purpose: pushing `82be9b3` publishes the other two without it.

To publish (the registry works on `main`, ADR-008):

```powershell
git -C ..\vcpkg-registry switch main
```

```powershell
git -C ..\vcpkg-registry merge --ff-only cutting-edge
```

```powershell
git -C ..\vcpkg-registry push origin main
```

### What the superbuild needs after the publish

`<new>` is the registry commit that was pushed: `6b34becc6d64c8b9ecf55bb2a5497f5c5f466344` if the
branch goes out unchanged.

1. usvfs, one commit: in `repos/usvfs/vcpkg-configuration.json` set the baseline of the
   `mo2-modern/vcpkg-registry` entry to `<new>` and delete the `"overlay-ports"` line; delete
   `repos/usvfs/cmake/vcpkg-overlay-ports/`.
2. Superbuild, one commit: in `vcpkg.json` set the same baseline to `<new>` and delete the
   `"overlay-ports"` line; delete `cmake/vcpkg-overlay-ports/`; move the `repos/usvfs` gitlink to
   the commit of step 1. The `packages` lists stay as they are: they already name the three ports.
   The other per-repo manifests are inert in this build (ARCHITECTURE.md).
3. Delete `build\usvfs-install`, then configure, build and install as below. In the three vcpkg
   runs of the configure the ports must be listed as
   `git+https://github.com/mo2-modern/vcpkg-registry@<tree>`, with the trees `9027f7bc` (pybind11),
   `e530012a` (mo2-dds-header) and `d915b6a0` (asmjit), and none from a path inside the checkout.
4. Start test as below. The usvfs suites and the dump harness if usvfs is to be re-proven.
5. Docs: ADR-030 gets its end, the "Overlay ports" subsection and the registry baseline in
   ARCHITECTURE.md go, the "Registry ports" table in UPSTREAM.md turns into published fixes, and
   the overlay section of this note goes.

## What a fresh machine needs (as observed on the laptop)

- **Visual Studio 2026**, toolset v145. Observed: Enterprise 18.13 (Insiders channel), MSVC 14.52,
  workloads NativeDesktop and ManagedDesktop, components VC.Tools.x86.x64, VC.CMake.Project,
  VC.ATL, Windows 11 SDK 26100, .NET Framework 4.8 SDK and 4.8/4.7.2 targeting packs, .NET SDK
  (11.0.100 present). `.vsconfig` in the repo root lists what to select, including
  `VC.CLI.Support` for the C++/CLI plugins.
- **CMake is not on PATH.** Use the one inside Visual Studio (4.3.1 here):
  `<VS>\Common7\IDE\CommonExtensions\Microsoft\CMake\CMake\bin\cmake.exe`.
- **Python 3.15** with headers and `python315.lib`, from python.org, registered in the registry
  (CMake finds it there, not on PATH). Installed on the laptop per user with:

  ```powershell
  winget install --id Python.Python.3.15 --exact --source winget --scope user --silent --override "/quiet InstallAllUsers=0 PrependPath=0 Include_launcher=0 InstallLauncherAllUsers=0 Include_test=0 Include_doc=0 AssociateFiles=0 Shortcuts=0"
  ```

  3.15 alone is enough to build. Python 3.14 is only needed for the repos' tooling as the docs
  write it (`py -3.14 -m pre_commit`); pre-commit itself was not installed on the laptop.
- **Git** on PATH (2.56.1 here), and the `py` launcher on PATH (configure runs `py -3` to create
  the venv that downloads Qt).
- **Disk:** about 25 GB. Observed: `build\` 6.9 GB, `qt\` 3.6 GB, `install\` 0.9 GB,
  `%LOCALAPPDATA%\vcpkg` 4.0 GB. A first configure downloads Qt and builds every vcpkg port
  (x64 and x86), which takes a while on a cold cache.
- Clone with `git clone --recurse-submodules -b cutting-edge https://github.com/mo2-modern/mo2-superbuild`,
  then run `vcpkg\bootstrap-vcpkg.bat` once.
- Build, install and start are three separate things:

  ```powershell
  cmake --preset vs2026 --log-level=VERBOSE
  ```

  ```powershell
  cmake --build build --config RelWithDebInfo -- -m -v:n -nologo
  ```

  ```powershell
  cmake --install build --config RelWithDebInfo
  ```

  Never trust the exit code alone: check that `install\bin\ModOrganizer.exe` exists and is new.

## Traps hit on this branch

1. **MSBuild compiles nothing after a header-only port bump and reports success.** vcpkg installs
   header-only ports with the tarball's timestamps (pybind11's headers were dated 2026-06-08), so
   MSBuild's tracker sees nothing newer than its outputs. The pybind11 step "passed" with 0
   translation units compiled. Force it: delete the `*.dir` object directories of the consumers
   (for pybind11: `build\plugin_python\src\{mobase\mobase.dir,proxy\proxy.dir,pybind11-qt\pybind11-qt.dir,pybind11-utils\pybind11-utils.dir,runner\runner.dir}`),
   or do a clean build. Always look at the number of compiled files, not only at errors.
2. **Stale `DDS.h` in vcpkg's downloads cache.** vcpkg keeps one downloads folder for all versions.
   Asked for `DDS.h` while one with another hash is cached, it saves the new file as
   `DDS-<hash8>.h`, and the old registry port installed it under that name: 28 times
   `error C1083: Cannot open include file: 'DDS.h'`. A fresh machine does not hit it; any machine
   that built jun2024 does. Fixed in the overlay port.
3. **`py` now defaults to 3.15** once 3.15 is installed. Write `py -3.14` or `py -3.15` explicitly.
4. **Three aqt dependencies have no cp315 wheels** (inflate64 1.0.4, pybcj 1.0.8, pyppmd 1.3.1).
   On 3.15 pip builds them from the hash-verified sdists, which needs the MSVC compiler. It worked
   in a scratch venv, and aqt then listed the Qt 6.12.1 modules. It only matters when configure
   has to download Qt.
5. **`build\pylibs` and `install\` keep old files.** `pip --target` never uninstalls and
   `cmake --install` never deletes. After the Python bump both were wiped, otherwise the cp314
   binaries and `python314.dll` stay beside the new ones.
6. **The usvfs stamp** (`build\usvfs-install\.mo2-usvfs-complete`) is keyed on toolchain, usvfs
   revision and dirty state. A dependency or overlay change outside `repos\usvfs` does not
   invalidate it: delete `build\usvfs-install` to force the rebuild.
7. Not from this branch, present at baseline: `manifest authoring warning 81010003` on
   `modorganizer\src\app.manifest`, C4996 `getenv` warnings in plugin_python's
   `tests\runner\*.cpp` (only built with tests on), and on a full build one uic warning that the
   names `horizontalSpacer` and `horizontalLayout` in `modorganizer\src\settingsdialog.ui` are
   already in use.

## Running the tests

**plugin_python** (pytest against `mobase`, gtest for the runner). Result on pybind11 3.1.0:
ctest 7/7, pytest 22/22 including the four `shared_cpp_owner` tests, 6 runner gtests.

1. Temporarily add `"gtest"` to the `dependencies` of the root `vcpkg.json`. Do not commit it.
2. `cmake --preset vs2026 --log-level=VERBOSE -DBUILD_TESTING=ON`
3. `cmake --build build --config RelWithDebInfo --target python-tests runner-tests -- -m -v:n -nologo`
4. `ctest --test-dir build\plugin_python -C RelWithDebInfo --output-on-failure`
5. Take `gtest` out again and configure with `-DBUILD_TESTING=OFF`.

Formatting there uses clang-format 23.1.2 (the repo's pinned version), from a venv:
`py -3.14 -m venv cf-venv`, `pip install clang-format==23.1.2`. Never the LLVM one on PATH.

**usvfs** has its own suites behind its `testing` vcpkg feature: `shared_test`, `thooklib_test`,
`tinjectlib_test`, `tvfs_test`, `usvfs_test_runner`, `usvfs_global_test_runner`. The last two
inject usvfs into a child process and run file operations through the VFS, x86 and x64. They were
run on 2026-12-03 for the asmjit step: 12 of 12 on the old and on the new asmjit. Build usvfs
standalone, outside the superbuild's build tree (test binaries land in `repos\usvfs\test\bin`,
which is gitignored):

```powershell
cmake -S repos\usvfs -B <scratch>\ut-x64 -G "Visual Studio 18 2026" -A x64 -T v145 -DCMAKE_TOOLCHAIN_FILE=vcpkg\scripts\buildsystems\vcpkg.cmake -DVCPKG_TARGET_TRIPLET=x64-windows-static-md -DVCPKG_MANIFEST_FEATURES=testing -DBUILD_TESTING=ON "-DVCPKG_INSTALL_OPTIONS=--x-buildtrees-root=$env:LOCALAPPDATA/vcpkg/buildtrees;--x-packages-root=$env:LOCALAPPDATA/vcpkg/packages;--downloads-root=$env:LOCALAPPDATA/vcpkg/downloads" --log-level=VERBOSE
```

```powershell
cmake --build <scratch>\ut-x64 --config RelWithDebInfo -- -m -v:n -nologo
```

```powershell
ctest --test-dir <scratch>\ut-x64 -C RelWithDebInfo --output-on-failure
```

Repeat with `-A Win32`, `x86-windows-static-md` and `ut-Win32`. Each tree registers the `_x64` and
the `_x86` test executables, so run ctest after both are built.

Two things the commands above do not tell you:

- A RelWithDebInfo build leaves `usvfs_x64.dll`, `usvfs_x86.dll` and the two proxies in the build
  trees, but the suites load them from the source tree. Before ctest, copy the DLLs (with PDBs) and
  `usvfs_proxy_x64.exe` / `usvfs_proxy_x86.exe` from `<tree>\src\usvfs_dll\RelWithDebInfo` and
  `<tree>\src\usvfs_proxy\RelWithDebInfo` into `repos\usvfs\lib`, and the proxies into
  `repos\usvfs\bin` as well. Both folders are gitignored. Check their timestamps: a stale DLL there
  is what the suites test.
- Do not put the trees under `%TEMP%`. MSBuild warns MSB8029 there, and an incremental build then
  recompiled thooklib without relinking `usvfs_x64.dll`. Build with `--clean-first` or elsewhere.

## Start test without leaving a window on the desktop

MO2 only runs from `install\`. Run it from a **copy**, hidden, and end it by PID. Do not touch any
other `ModOrganizer.exe`.

**The copy needs two files beside the exe: an empty `ModOrganizer.ini` and `portable.txt`.** The
INI alone is not enough on a machine where MO2 is in use. `InstanceManager::currentInstance()`
takes the instance named in the registry (`HKCU\Software\Mod Organizer Team\Mod Organizer`,
`CurrentInstance`) before it looks for a portable INI; only `portable.txt` forces the portable
instance. On the desktop PC the recipe without it opened Leo's real instance on 2026-12-03 and
rewrote `%LOCALAPPDATA%\ModOrganizer\downloadhandler.ini`. The laptop did not show this,
presumably because no instance was registered there.

```powershell
if (Get-Process ModOrganizer -ErrorAction SilentlyContinue) { throw "MO2 is running: do not start a test now" }
$copy = "<scratch>\run-test"
Copy-Item -Recurse install\bin $copy
New-Item -ItemType File "$copy\ModOrganizer.ini", "$copy\portable.txt" | Out-Null
$p = Start-Process "$copy\ModOrganizer.exe" -WorkingDirectory $copy -WindowStyle Hidden -PassThru
$log = "$copy\logs\mo_interface.log"; $sw = [Diagnostics.Stopwatch]::StartNew()
while ($sw.Elapsed.TotalSeconds -lt 150) {
  Start-Sleep -Milliseconds 500; $p.Refresh(); if ($p.HasExited) { break }
  if ((Test-Path $log) -and (Select-String -Path $log -Pattern 'managed game was not found' -Quiet)) { break }
}
$mods = if (-not $p.HasExited) { (Get-Process -Id $p.Id).Modules }
if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
Get-Content $log
```

- The log is written with a hidden window. The end state is the line
  `Cannot open instance 'Portable', the managed game was not found in the INI file`: that is the
  expected "no game selected" result, reached after every plugin has loaded.
- It took 45 to 50 seconds from a fresh copy on the laptop and about one second on the desktop PC.
  Wait for the line, not for a time. Killing it earlier interrupts plugin loading, and the next
  start from the same copy then reports a plugin load failure. Use a fresh copy each time.
- The first log lines name the data path. If it is not the copy, kill the process at once.
- Do not run it while another MO2 is open or an nxm link may be clicked, and compare afterwards
  that `%LOCALAPPDATA%\ModOrganizer\downloadhandler.ini` and the real instance's INI kept their
  timestamps. Each run leaves `C:\ProgramData\USVFS\__shm_sink_usvfs` behind; delete it if the run
  created it.
- Without the kill, MO2 shows a modal "Error" dialog and waits.
- Worth checking in `$mods`: `python315.dll`, `mobase.cp315-win_amd64.pyd`, `usvfs_x64.dll`,
  `Qt6Core.dll`, `plugin_python.dll`, and that nothing `*314*` is loaded or installed.
- This does not prove usvfs works. That needs a real game launch and
  `type overwrite` / `type chained patch` lines in the instance's `logs\usvfs-*.log` (BUILD.md).

## How Leo wants the work logged and reported

- One log file outside every repo that he tails (`..\cutting-edge.log` on the laptop). It is never
  committed.
- Before every command: a `>>> ` line with one sentence on what it does and why, then a `$ ` line
  with the exact command. A header line with time and step before each step, a result line after.
- Full output of every configure, build, install, vcpkg and bootstrap command is appended.
  Configure with `--log-level=VERBOSE`, MSBuild with `-v:n` (not detailed or diagnostic).
- On a failure: the error lines and one sentence on the conclusion and the next attempt. On a file
  edit: one line naming the file and the change.
- A short status after every finished step, and the checklist kept current.
- One change per build. Fix warnings, do not suppress them. Do not skip targets. If a step cannot
  be made to work, revert it, keep the rest, and report the error text.
- Do not commit `.vs/launch.vs.json` or the `*_en.ts` churn that `lupdate` leaves in the
  submodules. CRLF everywhere (check for bare LF before committing).

## asmjit (step 6b): done on 2026-12-03, game launch verified the same day

- Before: the registry's asmjit `fb9f82c` from 2016-11-11 with a 906-line CMake patch.
  microsoft/vcpkg's port is labelled `2025-10-13` but builds a commit from 2025-05-08. Now: the
  overlay port in usvfs on upstream master `c5e044a` (2026-11-25, reports itself as 1.25.0).
- Only usvfs uses asmjit. Ported: `src/thooklib/ttrampolinepool.cpp` and `.h` (hook trampolines),
  `src/tinjectlib/injectlib.cpp` (the injection stub), the two `asmjit_sane.h` and one include in
  `hooklib.cpp`. The root `vcpkg.json` still lists asmjit as a dependency although nothing in the
  root build uses it.
- API, old to new: `JitRuntime` + `X86Assembler` to `CodeHolder` (`init(Environment::host())`) +
  `x86::Assembler`; `newLabel` to `new_label`; `getCodeSize` to `code_size()` on the holder and
  `offset()` on the assembler; `relocCode(spot)` to `flatten()`, `relocate_to_base(spot)`,
  `copy_flattened_data(spot, size)`; `getBuffer` to `buffer_data`; the type `Ptr` is gone.
- What the new asmjit does differently, and what the port does about it:
  - `<asmjit/asmjit.h>` is an empty file upstream and is not installed. Include `<asmjit/x86.h>`.
  - `pushf`/`popf` are the 16-bit forms now (`66 9C`, `66 9D`). The code uses `pushfq`/`popfq` on
    x64 and `pushfd`/`popfd` on x86.
  - A register-to-register `mov` is encoded as `89 /r`; the 2016 asmjit emitted `8B /r`. Both do
    the same. `mod_rm()` at three sites keeps the old bytes, only so that old and new compare equal.
  - It reports an instruction it cannot encode as an error and carries on. `HostCode` (one small
    class in each of the two files) installs an error handler and throws before code is copied to
    a trampoline buffer or written to the target process. Checked once on x64 and x86 with a
    deliberately unencodable instruction that was removed again.
  - `mov(dword_ptr(rax), r10)` in the x64 barrier stays as it was: the new asmjit emits the same
    64-bit store (`4C 89 10`).
- How it was checked against the old asmjit:
  - The usvfs suites: ctest 12 of 12 on both, 39 gtest cases per architecture (78), the same list
    of cases. (Adding up gtest's `PASSED n` lines gives 86, because the child processes of
    `usvfs_global_test` print their 4 cases a second time.)
  - A scratch harness that calls the four `TrampolinePool::storeStub`/`storeTrampoline` variants
    and `WriteInjectionStub` with fixed inputs and dumps the bytes: 55 cases (31 x64, 24 x86), all
    byte-identical. It reaches every emit statement of both files but never runs the code.
  - Run by the suites: on x64 `storeTrampoline` and `storeStub` with a return address (hook type
    "chained patch") and `storeTrampoline` with a preamble ("overwrite"); on x86 `storeTrampoline`
    and `storeStub` with a preamble; the injection stub in a child process on both.
  - Only generated and compared, run by no test: x64 `storeStub` with a preamble including
    `copyCode`, the x86 return-address variants, the stub's failure branch (`int3`).
  - Covered by nothing: the "buffer full, allocate another" path, `InjectDLLRemoteThread`
    (disabled upstream), and, when this was written, a real game launch.
  - Superbuild: usvfs x86 and x64 rebuilt, 0 warnings, installed, start test passed.
  - Game launch, 2026-12-03: Leo started Skyrim SE through MO2 from this build with USSEP and
    Noble Skyrim enabled, and the textures were loaded. The usvfs log of that session shows
    injection into eight processes (loader and game twice, LOOT and lootcli), 8 times
    `inithooks … successful`, 360 hooks `type overwrite` and 8 `type chained patch`. All x64; the
    x86 code was not run by it.
- To drop the step alone: revert the superbuild commit of this step and usvfs `72ef1e9`, then
  delete `build\usvfs-install`.

## What Leo's first session found (2026-12-03), fixed and verified the same day

Leo used the build as a portable instance: created it, logged in to Nexus, started the game, ran
LOOT. Four things came up. One is fixed in the superbuild, three in modorganizer; the why of the
two Qt ones is in TRAPS.md.

| Seen | Cause | Fix | Verified |
| --- | --- | --- | --- |
| LOOT report stays white | `d3dcompiler_47.dll` not installed | superbuild `b73cfb5` | Leo: the report paints its dark page |
| LOOT report dark, no text | Qt 6.12 refuses `qrc:` to a `setHtml()` page without a base URL | modorganizer `e90a2662` | Leo: the report shows its text. The update dialog got the same change and was only covered by a standalone program |
| Main window disappears for a moment when LOOT or the mod info dialog first opens | Qt recreates the native window for the first web view below it (QTBUG-137354, open) | modorganizer `db06f585`, a workaround to remove when Qt fixes the bug | Leo: the window stays. A start with Qt's `qt.widgets.painting` logging showed the window on the Direct3D surface from its creation and no recreation |
| Crash a moment after the create-instance dialog, when its Nexus page had been used | `cid::Page` had no virtual destructor, so the page's Nexus connection object outlived the dialog and was called again | modorganizer `9cd8a0e1` | Leo: created an instance and logged in to Nexus, no crash. One run |

The three modorganizer commits apply to upstream as they are (its code is the same at these
places); they are not listed in UPSTREAM.md yet.

Not covered, or seen and not explained:

- The install dialog's tutorial overlay is a second trigger for the window recreation, for that
  dialog itself. Not looked at.
- The session without `d3dcompiler_47.dll` ended with a crash dump written while MO2 was closing:
  Chromium's own abort in its GL initialisation, on its GPU thread, with no GL implementation set.
  The two sessions after the file was installed closed without one. If a dump appears again after
  a normal close, the missing file was not the reason.
- With no instance at all and no `portable.txt`, the create-instance dialog opens before
  `NexusInterface` exists (`moapplication.cpp`), and its Nexus page asks for that object. Read in
  the source only, same upstream; not tried.

## Still open for Leo

- Registry: publish pybind11 3.1.0, mo2-dds-header may2026 (with the port fixes) and asmjit
  `c5e044a`. The commits are prepared locally (see "Registry side" above); then do the superbuild
  follow-up listed there.
- The asmjit dump harness is in no repository. It is kept next to the superbuild checkout, in
  `..\asmjit-dump-harness`, with a how-to and the reference dumps.
- The inert per-repo manifests and the registry still name spdlog 1.15.3.
- `docs/` and `README.md` are updated (2026-12-03); `docs/history/` is frozen and was left alone.
  The commit messages of the asmjit step say "950-line patch"; the file has 906 lines.
- usvfs game-launch verification after any usvfs change.
