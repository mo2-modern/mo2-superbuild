# Traps — the field guide

Each entry below gives a wrong answer instead of an error: a build that reports success having
compiled nothing, a grep that returns zero because it looked in the wrong place, a warning level
that is not what the CMake call says. None of them fail loudly.

Read the relevant section before asserting anything in that area. 🔴 marks the entries where the
tool reports success while doing nothing.

---

## Quick index

| If you are about to… | Read |
|---|---|
| Trust a build log's warning count | [Reading build output](#reading-build-output) |
| State what warning level a target uses | [Build configuration](#build-configuration) |
| Rebuild or clean `usvfs` | [Superbuild and clone](#superbuild-and-clone) |
| Run a survey with `grep` | [Surveys and worklists](#surveys-and-worklists) |
| Edit C++ source in bulk | [Editing source](#editing-source) |
| Touch anything vcpkg | [vcpkg](#vcpkg) |
| Believe a clangd diagnostic | [clang tooling](#clang-tooling) |
| Change toolchain versions | [Toolchain](#toolchain) |
| Verify that a change actually works | [Verification](#verification) |
| Open the superbuild in an IDE | [IDEs](#ides) |
| Trust that a clone of the superbuild works | [Superbuild and clone](#superbuild-and-clone) |

---

## Reading build output

**An incremental build under-reports warnings.** Only recompiled translation units emit
diagnostics, so any count taken after a partial rebuild is a *lower bound*. Build from clean before
trusting a total.

**Sanity-check the denominator before trusting a zero** — a full tree run produces roughly **8000
lines** of real compiler output. A "0 warnings" result from a 200-line log is measuring nothing.

> Historical note: mob's default log level printed no compiler output at all, so its logs grepped as
> "0 warnings" regardless of what the compiler said, and `message(STATUS)` was invisible because mob
> passed `--log-level=ERROR` to every cmake invocation. Both are gone with mob, but they are why
> older warning counts in this project's notes cannot be taken at face value — see
> [`history/MOB.md`](history/MOB.md).

**A zero from a silently-failed script looks exactly like a zero from a clean tree.** A
`python -c "…"` whose backslashes got eaten died with `SyntaxError`, a `2>/dev/null` hid it, and the
sweep cheerfully reported "no source found" for all 24 repos and `TOTAL: 0`. **Assert on the
denominator** — files actually checked, TUs actually compiled — before believing any numerator.

**Launching MO2 while an install is in progress aborts with *"no Qt platform plugin could be
initialized"*.** `platforms\qwindows.dll` is written by `mo2_deploy_qt` near the end, so a
half-populated `install\bin` looks like a broken build and is not one. Same for `styles\` and
`tutorials\`.
🪤 **Putting a file back with its old timestamp un-builds nothing.** After a deliberate, temporary
edit, restoring the original with a copy that preserves `LastWriteTime` — PowerShell's `Copy-Item`
does — leaves the source *older* than the object compiled from the edited version, so MSBuild keeps
that object. A check run straight afterwards measured the temporary edit, not the restored file,
and its failures looked like a regression. Touch the restored file, or build clean.

🪤 **A build tree under `%TEMP%` cannot be trusted incrementally.** MSBuild warns `MSB8029` there
and means it: one incremental build recompiled `thooklib`, did not relink `usvfs_x64.dll`, and
reported the link up to date. Put scratch trees somewhere else, or give them `--clean-first`.

**Adding up gtest's `[  PASSED  ] n tests` lines over-counts** when a test binary starts child
processes that are gtest binaries themselves. `usvfs_global_test_runner` runs each of its 4 cases
in a child, which prints its own `PASSED 1 test`, and then prints `PASSED 4 tests` itself: 8 where
there are 4. Count the `[       OK ]` lines.

**A clean full build is not silent, and two of its lines are not ours.** `manifest authoring
warning 81010003` on `modorganizer\src\app.manifest`, which MSBuild prints and does not count in
its summary, and one uic warning that the names `horizontalSpacer` and `horizontalLayout` in
`modorganizer\src\settingsdialog.ui` are already in use, which it counts. Both come with upstream's
sources. Anything beyond them is new.

---

## Build configuration

🔴 **Warning level comes from `CMakePresets.json`, not from `mo2_configure_*`.** Every C++ repo's
preset carries `"CMAKE_CXX_FLAGS": "/EHsc /MP /W4"` as a global floor. A `WARNINGS OFF` argument
therefore means only *"do not add a second `/W` flag"* — **it does not mean warnings are off.**
Targets whose CMakeLists say `WARNINGS OFF` have been compiling at `Level4` the whole time.

**This has been got wrong twice**, both times by reading the CMake call and stopping there, and both
times the correct answer was already written down. **To learn a target's real warning level, read
`<WarningLevel>` in the generated `.vcxproj`, or `CMAKE_CXX_FLAGS` in `CMakeCache.txt`.** Never
infer it from the CMake call.

> A warning level is a property of the **effective command line**, not of the call that looks like
> it sets it. The same reasoning applies to every other compile flag.

**`installer_omod` was the one genuine exception** — the sole C++ repo whose preset *omits*
`CMAKE_CXX_FLAGS`, leaving the MSVC default of `/W1`. Fixed; noted because it is the shape of
exception worth checking for when a repo's warning count looks implausibly low.

**`CXX_STANDARD 20` in a repo is not necessarily an override.** Six repos — `archive`, `bsatk`,
`esptk`, `helper`, `lootcli`, `usvfs` — **do not use `cmake_common` at all**, so that line is their
*only* standard declaration. `cmake_common/mo2_cpp.cmake` defaults to **23**, but nothing carries
that default into those six. **Deleting the line drops them to the MSVC default; it does not raise
them.** See [DECISIONS.md ADR-021](DECISIONS.md#adr-021).

🔴 **A `PRIVATE` link hides usage requirements from consumers — and the symptom appears at LINK
time, in a different project.** `thooklib` linked `asmjit::asmjit` `PRIVATE` while exposing
`<asmjit/asmjit.h>` through its public `ttrampolinepool.h`. So `usvfs_dll` compiled asmjit's headers
**without** asmjit's `ASMJIT_STATIC` usage requirement, saw `ASMJIT_API = __declspec(dllimport)`, and
imported symbols that live in a static lib — `LNK4217`/`LNK4286` on every x86 and x64 link.

**The diagnostic is a one-liner, and it beats reading CMake:** grep the *generated* `.vcxproj` for
the define. `thooklib` and `tinjectlib` had `ASMJIT_STATIC` in `<PreprocessorDefinitions>`;
`usvfs_dll` had **zero**. If a header is in your public interface, its dependency is `PUBLIC`.

**`/clr` caps at C++20, and exceeding it does not fail — it downgrades.** Feeding a C++/CLI target
anything newer yields `warning C4857: C++/CLI mode does not support C++ versions newer than C++20;
setting language to /std:c++20`. So "modernizing" `installer_omod` / `installer_fomod_csharp`
**adds** a warning and changes no flag. Their `CXX_STANDARD 20` lines are deliberate — see
[ADR-021](DECISIONS.md#adr-021).

🔴 **Under `/clr`, link `spdlog::spdlog` — never `spdlog::spdlog_header_only`.** The header-only
target pulls the `*-inl.h` implementation headers, which use `thread_local`; managed code forbids it
and the build dies with `C2482` (dynamic initialization of thread-local data) and `C2483`
(thread-storage object with a destructor). The **compiled-lib** target defines `SPDLOG_COMPILED_LIB`,
so `logger.h` stops at the class definition and compiles under `/clr` cleanly.

**The first attempt at this concluded "spdlog cannot be included from C++/CLI at all" and wrote it
down as permanent. That was wrong** — it tested only the header-only target. `logger.h` includes
`logger-inl.h` solely under `#ifdef SPDLOG_HEADER_ONLY`, and `mdc.h` is reached only from
`pattern_formatter-inl.h`; **both offenders are implementation headers, not the class definition.**
The fix is a one-target change, and it removes `LNK4248 … for 'spdlog.logger'` ×7 completely.

**Layout is identical between the two modes**, which is what makes this safe across a DLL boundary:
`logger`'s data members vary only on `SPDLOG_USE_STD_FORMAT` (uibase and the plugins all define it,
via the imported target's `INTERFACE_COMPILE_DEFINITIONS`) and `SPDLOG_WCHAR_TO_UTF8_SUPPORT` (nobody
defines it). `SPDLOG_API` is empty under a static triplet and `SPDLOG_INLINE` changes linkage, not
layout. **Always link the imported target rather than hand-rolling an include path** — that is what
keeps the definitions byte-identical.

🕰 **"Nobody defines it" is wrong as of 2026-12-03.** With spdlog 1.17.0 from `microsoft/vcpkg` and
its `wchar` feature, both imported targets carry `SPDLOG_WCHAR_TO_UTF8_SUPPORT` in their
`INTERFACE_COMPILE_DEFINITIONS`, next to `SPDLOG_USE_STD_FORMAT`. The conclusion stands, and for
the reason it gives: every consumer gets the same definitions from the imported target.

**A dependency added to a plugin repo's own `vcpkg.json` is silently not installed.** Those
manifests carry their deps under a `standalone` feature that nothing in a full-tree build enables,
and the superbuild resolves everything from the single root manifest anyway
([ADR-013](DECISIONS.md#adr-013)). A new dependency must go in the **root `vcpkg.json`** or it does
not exist.

🔴 **A repo whose preset omits `VCPKG_TARGET_TRIPLET` silently resolves to `x64-windows` — the
DYNAMIC CRT** — while the other 23 repos pin `x64-windows-static-md`. Mixing those across a DLL
boundary is an ABI mismatch, not a warning. This is dormant in any repo with no dependencies and
**fires the moment someone adds the first one**, which is exactly how it was found in
`installer_omod`. Fixed there. Still unset in `esptk`, `helper`, `preview_dds` and the Python-only
plugin repos — harmless today, a landmine on the first dependency. **Check the preset before adding
a dep to any repo.**

**`STL4038` and friends are `#pragma message`, not warnings — `/wd` cannot silence them.**
`_EMIT_STL_WARNING` expands to `_EMIT_STL_MESSAGE`, so the only fix is to stop including the header.
`<generator>` below C++23 is *empty except for that diagnostic*, so including it to obtain
`__cpp_lib_generator` charges every C++20 consumer for nothing. **Use `<version>` for library
feature-test macros** — that is precisely what it is for.

**Do not "fix" the `EXTERNAL_WARNINGS` / `EXTERNAL` keyword mismatch in `cmake_common`.**
`mo2_configure_target` parses `EXTERNAL_WARNINGS` but forwards `${ARGN}` to
`mo2_configure_warnings`, which parses `EXTERNAL`. The two never meet, so external warnings are
effectively off today. Repairing the keyword would switch `uibase` to `/external:W1` and surface Qt
header warnings tree-wide.

---

**`invalidateFilter` is deprecated since 6.13 — a version that does not exist yet.** The header
guards it with `#if QT_DEPRECATED_SINCE(6, 13)`, so `uibase`'s deliberate
`using QSortFilterProxyModel::invalidateFilter;` — the shim that keeps third-party plugins
resolving — survives **any** `QT_DISABLE_DEPRECATED_UP_TO` below `0x060D00`. It is therefore **not**
a blocker for raising the define today, only for the eventual bump to Qt 6.13. Earlier notes implied
it blocked the sweep outright; it does not.

**`-DCMAKE_CXX_FLAGS=…` REPLACES the defaults, it does not append.** Passing a lone define drops
`/DWIN32 /D_WINDOWS /EHsc`, and MSVC then warns `C4530` inside its own `<chrono>`, which `/WX` turns
into `C2220`. The build dies in a standard header having compiled nothing relevant, and a
measurement run this way returns a beautifully small error count that means nothing. Always restate
the defaults: `-DCMAKE_CXX_FLAGS="/DWIN32 /D_WINDOWS /EHsc <your define>"`. **Tell-tale:** the error
is in a file that has nothing to do with what you were measuring.

🕰 **Any historical note saying "usvfs rebuilt clean" measured nothing.** Under mob, neither `-b` nor
`-c` could force a usvfs rebuild — two bugs composed and `mob build -b usvfs` reported success in 20
seconds having compiled nothing, so the riskiest component in the project sat behind a measurement
blind spot for its entire history. The known-good 2026-07-30 log contains exactly **one** `[usvfs]`
line. Details in [`history/MOB.md`](history/MOB.md); the superbuild's guard is described under
[Superbuild and clone](#superbuild-and-clone).

---

## Surveys and worklists

🔴 **Greps under-report.** A survey for `QVariant::Type` returned **0** while the compiler found
**6** — the deprecated entity is reached through `.type()`, not by naming the type. **Never conclude
an API is unused from a grep.**

🔴 **Greps over-report just as badly inside `build/build`, because `vcpkg_installed/` sits *inside*
every repo.** A naïve `grep -r "boost/" build/build` returns **~34,000 files**; the true
tracked-source figure is **39**. That is a 900× error, and it is the kind that makes a task look
impossible rather than merely large.

```bash
git -C build/build/<repo> grep -l "include.*boost/" -- '*.cpp' '*.h' '*.hpp'   # sees tracked files only
```

The same inflation ruins any `CXX_STANDARD` / `cxx_std_*` survey. Exclude `vcpkg_installed`,
`vsbuild*` and `tidy` — or just use `git grep`.

**A grep for `find_package(mo2-` returns 66; only 63 are call sites.** The other three are two
README examples and — the one that actually caused trouble — a **comment** inside
`cmake_common/mo2_versions.cmake`, which reads *"every repository that calls
`find_package(mo2-cmake)` re-runs this file."* A recount that included it produced the figure **64,
with 28 `mo2-cmake`**, and that number reached `CMakeLists.txt`, `README.md`, `CONTRIBUTING.md` and
`ARCHITECTURE.md` before anyone looked at the matched lines. The true split is **27 `mo2-cmake` + 29
siblings + 7 vcpkg ports = 63**.

**The corroboration was available the whole time and in the same file:** the comment sits directly
above a guard whose own text says the version block *"printed these four lines 27 times in the
superbuild"* — 27 scopes, i.e. 27 real call sites. **When a count comes from a grep, read the
matched lines, and look for a second measurement that should agree with it.**

**Derive worklists from the compiler, not from a regex over paths.** A site survey built from a
regex matching files directly under `src/` silently missed all of `src/shared/`, and those sites
only surfaced when the compiler was asked again.

**Line numbers drift between batches** — from the edits themselves *and* from clang-format
reflow. A worklist built from an older log points at the wrong lines. Re-derive from a fresh `-c`
build before each batch, or match by symbol name rather than by line.

> **The compiler is the authority.** Four separate instances of grep giving a wrong answer were
> recorded in a single day of work.

---

## Editing source

🚫 **NEVER use `sed -i`, or any LF-writing tool, on these repos.** It rewrites the file as **LF**.
`.gitattributes` mandates `*.cpp text eol=crlf` and `.clang-format` sets `UseCRLF: true` /
`DeriveLineEnding: false`. Fed LF input, clang-format **reflows block comments** — one batch
shredded the GPL/KDE license headers in **11 of 16 files (~180 lines)** while the real change was
~80, and cost a force-push.

Use the Edit tool, or PowerShell `[IO.File]::ReadAllText` / `WriteAllText`, which preserve bytes.
**Before committing, check every changed file has 0 bare LF.** The runnable command is in
[BUILD.md](BUILD.md#committing).

**A global replace is not a scoped one.** Replacing `event->pos()` file-wide in `modlistview.cpp`
hit 7 sites, but only the **3** inside `dropEvent(QDropEvent*)` were deprecated; the other 4 were
`QMouseEvent::pos()`, which does not warn, and where `position().toPoint()` rounds differently.
**Replace only what the compiler flagged.**

**A "unique" string may not be.** `for (const auto& [priority, index] : ...)` appears **3×** in
`profile.cpp`; a blind replace renamed all three and fixed one. **Assert the match count before
replacing.**

**Rename the *whole* scope.** A grep for `cleanup` missed `atexit(&cleanup)`; an `i` rename
missed `rowDataList.insert(i, …)`. Both broke the build — which is the good outcome; the bad one is
a rename that compiles and changes meaning.

**clang-format reflows widely after a mass parameter edit.** Removing parameter names changes
line lengths, so wrapping and `AlignConsecutiveAssignments` runs shift — one batch reformatted **37
files**. Always run the hooks *and rebuild* afterwards; the reformat is not a no-op on the diff.

**The clang-format pin is NOT uniform across repos.** Four different states are active:

| pin | repos |
|---|---|
| `v22.1.5` | 19 repos (the majority) |
| `v22.1.2` | `lootcli`, `usvfs` |
| `v19.1.5` | `installer_bundle`, `installer_fomod_csharp`, `installer_manual` |
| disabled | `bsapacker`, `installer_omod` |

Commits are safe because pre-commit fetches the correct binary **per repo**. **Never hand-format
with the LLVM clang-format on PATH (22.1.8) — it matches no repo's pin.** To format without
committing: `py -3.14 -m pre_commit run --files <changed files>`.

🕰 2026-12-03: on the machine of that day no LLVM was installed at all; 23.1.7 is now, not on PATH,
and it matches no pin either. `py -3.14` had no `pre_commit` module there; `uvx pre-commit run
--files <changed files>` ran the same hooks from the same configuration.

**`.git/hooks` is not cloned.** A fresh clone commits unchecked. Reinstall per repo with
`py -3.14 -m pre_commit install`. This rule sat in the docs unimplemented for the whole of Phase 0–2
— only `mob` and `cmake_common` ever had hooks, and two commits bypassed clang-format silently.

🔴 **The markdown page shows text MO2 did not write, and nothing sanitises it.** `markdown.html`
— the LOOT report and the release notes in the update dialog — runs the text through marked and
assigns the result to `innerHTML`. The text is masterlist messages as lootcli reports them, plugin
file names, and the bodies of GitHub releases. Raw HTML in it passes through, and has to: the
report wraps its sorted plugin list in `<details><summary>` (`Loot::getSortedPluginListMarkdown`).
marked never sanitised here — the embedded copy from 2018 ran with its default, `sanitize: false` —
and current marked has no sanitiser at all. So **moving marked changes nothing about this, and
"switch sanitising on" is not an option that exists**; a sanitiser would be a second library with
an allow-list that keeps `<details>`. Measured on the old copy and on 18.4.0 with the same result:
an inline `onerror` or `onclick` attribute runs, a `<script>` element does not (it arrives through
`innerHTML`), a `javascript:` link target is kept.

What a link may do is decided in one place, `MarkdownPage::acceptNavigationRequest`: `qrc` and
`data` stay in the page, `http`, `https` and `mailto` go to the shell, everything else is refused
and logged (modorganizer `4fd3de30`). Before that commit every other scheme went to
`shell::Open()`, which is `ShellExecute` on whatever it is given — `file:///…exe` included. Qt asks
the same function before it opens an external protocol itself (`launchExternalURL` in
qtwebengine), so there is no second door. With the default `UnknownUrlSchemePolicy` it asks only
for a real click: **a test that clicks from script sees no request at all for `mailto:` or `nxm:`**
and concludes the wrong thing, unless it sets `AllowAllUnknownUrlSchemes`. A relative link
resolves against the `qrc:/` base and stays in the page, which replaces the report by an error
page.

Not handled: script that arrives in the text still runs inside the page. And the pattern the
commit removes from this page exists elsewhere — the Nexus description tab
(`modinfodialognexus.cpp`) and the message-of-the-day dialog pass a clicked link to
`shell::Open()` without looking at its scheme. Their text comes from outside as well and goes
through MO2's BBCode converter first; what that lets through was not examined.

---

## vcpkg

🔴 **`CMAKE_BUILD_TYPE` is ALWAYS undefined under a multi-config generator**, which puts vcpkg's
**debug prefix first** on `CMAKE_PREFIX_PATH` for *every* Visual Studio build. Consequence: **any
bare `find_library()` under vcpkg + the VS generator resolves to the DEBUG library.**

This shipped a debug-built disassembler and `MSVCRTD` inside the release `usvfs_dll` — a DLL
injected into every game process. The tree contains **exactly one** bare `find_library` and it is
now fixed; every other dependency arrives via an imported CONFIG target, which maps per-config
correctly. **New `find_library` calls must never be added bare.**

🔴 **vcvarsall.bat hijacks `VCPKG_ROOT`.** VS's `vcvarsall.bat` sets it to VS's own bundled vcpkg
(`<VS>\VC\vcpkg`), so anything resolving vcpkg from the environment silently builds against the
wrong one *while appearing to work*. This is why `CMakePresets.json` names `toolchainFile` as a
**path** and never `$env{VCPKG_ROOT}` — do not "simplify" it back. It cost a whole debugging session
under mob, where the symptom was a successful configure followed by a build dying with
`'"cmake.exe"' is not recognized`.

🔴 **vcpkg picks its own Visual Studio, independently of the build driving it.** The custom triplet
sets no `VCPKG_PLATFORM_TOOLSET`, so vcpkg auto-detects and uses the **newest installed** VS. Merely
*installing* VS2026 switched every dependency to `vc145` while the build was still on v143.

**Precise ABI rule:** the linker must be the **same version as its inputs or newer**.
deps `v143` → app `v145` is supported; deps `v145` → app `v143` is not.
**Diagnostic:** read the `vcNNN` infix in
`build\build\modorganizer\vsbuild\vcpkg_installed\x64-windows-static-md\lib`.

**Every registry change forces a baseline update in all 33 repos.** That is the recurring cost of
the current design, and the reason centralizing `vcpkg-configuration` matters — see
[ADR-013](DECISIONS.md#adr-013).

**PyQt/SIP live in `<repo>\vsbuild\pylibs`, not the system Python.** `mo2_python_pip_install`
uses `--target`, so `pip show sip` against Python 3.14 finds nothing. Check the `*.dist-info` dirs
under `pylibs`. Because `--target` never uninstalls, **stale `dist-info` accumulates** (observed:
`sip-6.15.3` and `sip-6.16.0` side by side) — module files are overwritten so builds are correct,
but `importlib.metadata` could resolve either. Clear it by deleting `build\pylibs`.
🔴 **After a header-only port moves, MSBuild compiles nothing and reports success.** vcpkg installs
a header-only port with the timestamps from its tarball — pybind11 3.1.0's headers arrived dated
2026-06-08 — so MSBuild's tracker sees no input newer than its outputs. The pybind11 2 → 3 step
"passed" with 0 translation units compiled; that `plugin_python` no longer compiled against it only
showed once its object directories were deleted. **After any port bump, look at the number of files
compiled, not at the error count**, and force the consumers: delete their `*.dir` object directories
under `build\`, or build clean.

🪤 **vcpkg's downloads folder is shared by every version of a port, and a file name is not a
version.** Asked for `DDS.h` while a `DDS.h` with another hash is already cached, vcpkg saves the
new one as `DDS-<hash8>.h`. The `mo2-dds-header` port installed whatever name it was handed, so a
machine that had built the previous header got no `DDS.h` at all: 28 × `C1083: Cannot open include
file: 'DDS.h'`. A fresh machine never sees it, and neither does CI. The port now downloads under a
version-specific name and installs with `RENAME DDS.h` ([UPSTREAM.md](UPSTREAM.md#registry-ports)).

---


## Superbuild and clone

🔴 **`cmake --build build` exits 0, links every project, and leaves `install/` untouched — by
design.** Build and install are separate steps ([ADR-023](DECISIONS.md#adr-023)), so a green build
is *not* a deployed MO2. Measured 2026-08-15 on a clean clone: exit 0, 0 errors, 0 warnings, 471
TUs, 46 projects linked, and no `install/` directory. The only `ModOrganizer.exe` was in
`build/modorganizer/src/RelWithDebInfo/`, where it has no plugins, no Qt runtime, no usvfs and no
stylesheets beside it and therefore cannot start.

Run `cmake --install build --config RelWithDebInfo`, or **Build → Install mo2** in Visual Studio.

⚠️ **`CMAKE_VS_INCLUDE_INSTALL_TO_DEFAULT_BUILD` does not do what its name suggests here.** It adds
the INSTALL **project** to the generated *solution's* default build, so it affects only
`build/mo2.slnx` opened as a solution. The flow this project documents — open the folder — is
Visual Studio's **CMake mode**, which builds through `cmake --build` and never reads the solution's
project list. If you ever reach for that variable expecting folder-mode builds to install, it will
appear to do nothing.

🔴 **Assert on `install/bin/ModOrganizer.exe`, never on a build's exit code.** A build's success
says nothing about whether anything was deployed, and after any change that renames or relocates an
artifact the install tree can be simultaneously green and stale — `cmake --install` never deletes.

🪤 **A first build leaves 25 of the 34 submodules dirty, and that is expected.**
`mo2_add_translations` runs `lupdate`, which rewrites each repository's `*_en.ts` **in place** —
41 files, all of it `<location line="…">` churn from source lines having moved. Git also warns
`LF will be replaced by CRLF` on every one, because `lupdate` writes LF against a `.gitattributes`
that mandates CRLF.

It is noise rather than damage, but it means **`git status` in a submodule is not a clean signal
after a build**, and a careless `git commit -a` in one of them commits line-number churn with the
wrong line endings — the exact hazard [Editing source](#editing-source) is about, arriving from the
build system instead of from an editor. Clear it with `git -C repos/<name> checkout -- .`.

🔴 **Building from the existing checkout does NOT test the superbuild. Clone it.** Three defects
survived every prior check and all three appeared the first time `git clone --recursive` was run
into an empty directory:

1. **`usvfs` was never a submodule.** mob fetches it through its own task, so it is absent from
   `.gitmodules` in both the superbuild *and* the original superproject. A recursive clone yields
   33 repositories and no usvfs, and configure dies with
   `The source directory ".../repos/usvfs" does not exist`.
2. **`CMakePresets.json` set `MO2_SOURCE_ROOT` as a cache variable**, overriding the auto-detection
   in `CMakeLists.txt`. On a machine that has a sibling `mo2-modern`, every build silently used
   *that* instead of the submodules — so the submodules were verified present (`git submodule
   status` listed 33) while being entirely unused.
3. **SYSTEM include directories inside the project's own source tree cannot be exported.** uibase's
   legacy include dirs are marked SYSTEM to restore mob's `/external:I` warning parity; that is
   legal when the sources sit outside the project and an error once they are submodules under
   `repos/`. Fix: wrap them in `$<BUILD_INTERFACE:>`.

**The general lesson is #2.** The submodules were confirmed to *exist* and never confirmed to be
*used*. Evidence that verifies a proposition adjacent to the one that matters is not verification.
🪤 **The usvfs stamp sees `repos\usvfs` and the toolchain, and nothing else.** Its key is the
generator, the toolset, the two triplets and the configuration, plus usvfs's `HEAD` and a hash of
its `git status --porcelain`. What usvfs is built *with* from outside that directory — the `vcpkg`
submodule commit, for one — can change without invalidating it. Delete `build\usvfs-install` after
such a change.

🪤 **usvfs's test suites load the DLL from `repos\usvfs\lib`, and a RelWithDebInfo build does not
put it there.** `usvfs_dll` and `usvfs_proxy` set their output directories for `DEBUG` and `RELEASE`
only, while the test targets set `RELWITHDEBINFO` as well. In the one configuration this project
builds, the test executables therefore land in `repos\usvfs\test\bin` and the DLLs and proxies they
need stay in the build tree. Copy them over before `ctest`
([BUILD.md](BUILD.md#the-suites-that-exist)) — and **check their timestamps**: the suites test
whatever DLL is lying in `lib\`, including the one left by the previous experiment. That happened
here; twelve green suites had tested the build before the change they were meant to check.

## IDEs

🪤 **`VS_DEBUGGER_COMMAND` only aims the Run button in ONE of the two ways this repository gets
opened.** `mo2_set_project_to_run_from_install` writes it into `organizer.vcxproj`, and it is
correct there — verified in the generated file, for all four configurations, pointing at
`install\bin\ModOrganizer.exe`. That covers opening `build\mo2.slnx`.

It does **not** cover opening the **folder**, which is what the README tells people to do. In
CMake/Open-Folder mode Visual Studio never reads the generated `.vcxproj`: it builds its
startup-item list from the CMake **file API**, whose artifact path for the `organizer` target is
`build\modorganizer\src\RelWithDebInfo\ModOrganizer.exe` — the copy with no plugins, no Qt runtime
and no usvfs beside it, which cannot start. Launching it fails with *"The application has failed to
start because the application configuration is incorrect"*, which is the side-by-side loader
reporting missing dependencies rather than anything wrong with the executable.

`.vs\launch.vs.json` overrides that, and **the way it must be written is not the obvious one**:

```json
{ "type": "default", "project": "install\\bin\\ModOrganizer.exe", "currentDir": "..." }
```

`project` points at the **executable**, not at `CMakeLists.txt`.

🔴 **Do not try to redirect a CMake target with `program`.** `program` and `currentDir` are
documented **only** for the `cppgdb` and `cppdbg` configuration types — the remote/WSL ones — where
`program` is specified as *"the **Unix** path to the application to debug."* For a local
`"type": "default"` entry the only supported properties are `projectTarget`, `env` and `args`, plus
`name` and `project`.

The failure mode is what makes this worth writing down: a config carrying `projectTarget` +
`program` **is not rejected**. Visual Studio reads `name`, so the startup item appears in the
dropdown with the label you chose and looks exactly right — then silently ignores `program` and
launches `projectTarget`'s artifact from the build tree. Two attempts were shipped in this shape
before anyone pressed Run. **A launch config that appears in the dropdown has not been verified;
only pressing Run verifies it.**

⚠️ **The startup item depends on a file that does not exist yet on a fresh clone.** Because
`project` is a path to `install\bin\ModOrganizer.exe`, the entry is only useful after the first
successful **install**. Build and install first, then look for it.

**This is the same shape as the install trap above:** a mechanism was verified to be *set
correctly* without checking that the flow the documentation recommends is the one that *reads* it.
**When something is configured per-IDE-mode, name which mode you verified.**

🔴 **The superbuild emits 144 `CMake Error` lines in an IDE and none from the command line — and
exits 0 either way.** Opening the project folder in Rider (or CLion, VS Code, Visual Studio)
produces a wall of

```
CMake Error in .../uibase/src/CMakeLists.txt:
  IMPORTED_LOCATION not set for imported target "Qt::uic" configuration "Release".
```

**Every one of 34 command-line configure logs has zero of these.** The difference is the CMake
**file-API**: an IDE writes `.cmake/api/v1/query/codemodel-v2` into the build tree, and the codemodel
evaluates every imported target in every configuration. A plain `cmake --preset` never looks.
**Proven** by creating that one query file in a clean build tree — 0 errors became 144 — and the
directory persists, so every later CLI configure in that tree errors too.

⚠️ **Not reproduced on Visual Studio 2026 (18.9), 2026-08-15.** A folder-mode configure there
finished with `CMake generation finished` and no error wall in the CMake output pane. That is one
observation from one IDE and the Error List pane was not checked, so this entry stands until
somebody confirms it either way — but **do not repeat the 144 figure as current** without looking
first. If it is gone, say which version fixed it.

**It is not CMP0111.** The message is CMake's unconditional generator error, not the policy-gated
one, so `CMAKE_POLICY_DEFAULT_CMP0111=OLD` changes nothing — tried, as a normal variable and as a
cache entry.

**Cause:** `mo2-cmake` sets `CMAKE_MAP_IMPORTED_CONFIG_*`, which leaves Qt's tool executables
(`uic`, `qmlcachegen`, `qmltyperegistrar`, `qwebengine_convert_dict`, …) and `Python::Interpreter`
with no location for the mapped configurations. **Upstream already knows**: `plugin_python`
saves, clears and restores those variables around `find_package(Python)` — and it is the one Python
repository absent from the error list. `tool_configurator`, `installer_wizard` and `basic_games`
have no such guard, and error.

**Severity: cosmetic, and verify that rather than assume it.** Generation completes, the build
succeeds and produces working binaries. The errors concern imported *tools* in configurations that
are never built — nothing linked into a shipping artifact.

## clang tooling

🔴 **`clangd --check`'s "N errors" is mostly not diagnostics.** `bsaarchive.cpp` reports *"All
checks completed, 24 errors"* with **zero** real diagnostics — every one is a line like
`tweak: ExtractFunction ==> FAIL: Cannot extract break/continue…`. `--check` probes every
*refactoring action* at every cursor position and logs each unavailable one as an error. **Count
lines matching `<basename>:<line>:<col>` instead** — that is what a user actually sees.

**`cppcoreguidelines-pro-type-member-init` emits three different messages, and only one of them
finds defects.** Counting them together inflated a tree-wide sweep by a fifth:

| message | verdict |
|---|---|
| `constructor does not initialize these fields` | **real** — this is the one |
| `constructor does not initialize these bases` | noise: the body initialises the base through a call the check cannot see, e.g. `PropVariantInit(this)` |
| `uninitialized record type: 'x'` | noise: locals fully assigned on the next line, e.g. `_ULARGE_INTEGER time; time.LowPart = …` |

**A site only clears when EVERY field it names is fixed.** Fixing two of a constructor's three
members leaves the finding reported in full, so a half-done sweep looks untouched. Judge progress by
re-scanning, not by counting edits.

🔴 **`{}` at the declaration is the right fix — except where a type is allocator-aware.**
`boost::interprocess` members (`bc::basic_string` with a `CharAllocatorT`, and the interprocess
containers) are constructed with an allocator bound to the segment manager. A `{}` default member
initialiser there builds an allocator bound to **no segment** — dead while the constructors keep
working, a corruption source in a DLL injected into every game process the moment one stops. It
compiles. `usvfs`'s `sharedparameters.h`, `directory_tree.h` and `tree_container.h` are excluded for
this reason.

**Two declarators on one line take `{}` twice.** `uint64_t m_FileSize, m_CompressedFileSize;`
appended once initialises only the second and leaves the first exactly as it was — while *looking*
like a fix in the diff.

🔴 **PCH in the `tidy/` trees makes clang-tidy report ZERO findings while analysing nothing.** The
compile database carried `/Yu` + `/Fp` pointing at an **MSVC-generated `.pch`**, which clang cannot
read — *"file doesn't start with precompiled file magic"*. **clangd survives this** (it builds its
own preamble), which is why the trees looked healthy for years, **but clang-tidy aborts every single
translation unit**: 39 of 39 in `uibase`, 0 findings, and the run still exits looking normal.

A grep for `[bugprone-` then returns 0 — **identical to a clean scan.** Fixed by adding
`-DCMAKE_DISABLE_PRECOMPILE_HEADERS=ON` to `regen-tidy.ps1` (the file lives outside the repos, so it
costs no merge surface). **Before believing any clang-tidy result, assert the denominator:**

```powershell
# TUs attempted vs TUs that died -- these must not be equal
(Select-String -Path $log -Pattern 'Error while processing').Count
```

**clangd is only partly usable on this codebase.** Some TUs fail to parse on **MSVC STL and Qt
internals** (`constexpr variable 'is_integral_v<std::_Base128>' must be initialized by a constant
expression`), which poisons the AST and cascades into dozens of bogus follow-on errors. **Those are
not real** — MSVC builds the same files clean at `/W4 /WX`. Treat a clangd diagnostic as signal only
if it survives in a TU that parsed.

**`installer_omod` and `installer_fomod_csharp` are C++/CLI**, which clang cannot parse at all.
They carry `Diagnostics: Suppress: '*'` on purpose. 2 of 33 repos are permanently outside clang
tooling.

**`python -c "…"` inside double quotes eats backslashes.** A `.replace('\\\\','/')` collapsed to
`.replace('\','/')` and died. See the silent-zero trap above — same failure, same fix.

---

## Toolchain

**Always use `-c` when the CMake version changes**, and when the generator changes. CMake 4.4.2
re-running inside a tree created by 3.31.6 leaves `CMAKE_CXX_COMPILE_FEATURES` empty and every
C++/CLI target fails at generate time with `No known features for CXX compiler "MSVC"`.
**Fingerprint:** the build tree's `CMakeFiles/` contains **two** version directories.

Note for tool-driven sessions: the Bash and PowerShell tools **share one working directory**, so a
`cd` in a Bash call silently relocates the next PowerShell invocation. Pin the directory in the same
command that does the work.

**Quote `-D` arguments to `cmake` in PowerShell.** An unquoted value containing dots is mangled
before CMake ever sees it — `-DMO2_QT_VERSION=6.99.0` arrives as **`6`**, while
`"-DMO2_QT_VERSION=6.99.0"` arrives intact. Nothing errors; the build simply configures against a
value nobody typed. Verified with a two-line probe project after an error message printed "Qt 6"
for a version that was passed as 6.99.0.

**The build and tooling both use Python 3.14, but they FIND it differently.** `cmake_common/
mo2_versions.cmake` pins `MO2_PYTHON_VERSION` to 3.14 and `plugin_python` asks for it `EXACT`, so a
machine whose only Python is 3.14 builds the tree fine — verified 2026-08-15 on a box with exactly
one registered interpreter (`HKCU\SOFTWARE\Python\PythonCore` listing `3.14` and nothing else).

**The mechanisms still differ, and that is what to remember:** CMake resolves the *build's* Python
through the **registry**, not PATH, while `aqt` and `pre-commit` are reached through the **launcher**
as `py -3.14 -m <tool>`. So a Python that is on PATH but unregistered is invisible to the build, and
one that is registered but not known to `py` is invisible to tooling.

⚠️ **The build's Python needs the development headers**, because `plugin_python` requests the
`Development` component — `include/Python.h` and `libs/python314.lib`. An embeddable or
headers-less install configures right up to `plugin_python` and then fails.

🕰 **Earlier revisions of this file and of [BUILD.md](BUILD.md) said 3.13 was the build's Python and
that the 3.13/3.14 split must not be unified.** That was true before `cmake_common` commit
`686fdeb versions: target Python 3.14` and is now wrong; [ADR-007](DECISIONS.md#adr-007) carries the
correction in its last paragraph while its opening lines still read the old way.

⚠️ **`vswhere -version 17` is a *minimum*, not an exact match**, so on a machine with both VS2022 and
VS2026 it matches both. Anything selecting a toolchain that way gets an ambiguous answer or the
wrong one — check what it resolved rather than assuming.

**VS2026 emits `.slnx`, not `.sln`**, and there is no CMake variable to choose. The superbuild
generates `build\mo2.slnx`; anything scripted against the old extension silently finds nothing.

**A fresh build tree regenerates mid-flight on the first `cmake --build`** (glob verify), so
MSBuild evaluates stale project files. **Always build twice after deleting the build tree before
believing a failure.**

**The install tree accumulates stale artifacts — `cmake --install` never deletes.** After the
Python 3.13 → 3.14 bump the tree held **262 stale `*313*` files** beside 262 fresh ones, including a
dead `python313.dll`. Any change that renames outputs leaves the old ones behind forever, which
silently invalidates any diff-against-known-good. **Wipe `install\` and re-install before trusting
that diff or before shipping.**

**Upstream's CI `qt-modules:` list is INCOMPLETE for a runnable build.** CI compiles MO2 and
never launches it, so runtime-only modules are missing. Confirmed gaps: **`qtserialport`** and
**`qtimageformats`** (without which MO2 silently builds 4 image plugins instead of 9 and cannot
render TGA/TIFF/WebP mod previews — nothing fails at build time). **Re-check the module list at
every Qt bump.**

🔴 **And our own list was incomplete in the opposite direction, for four months.** The `aqt`
command `CMakeLists.txt` prints when Qt is missing — repeated verbatim in `README.md` and
`BUILD.md` — omitted **`qtwebsockets`** and **`qtnetworkauth`**, both named by
`modorganizer/src/CMakeLists.txt`. Anyone following the project's own instructions on a clean
machine could not configure.

It survived because **every machine here already had a fuller Qt from Phase 1**, so no local build
could expose it. `docs/history/PHASE1-TOOLCHAIN.md` had the correct list all along; the live
instructions were rewritten later and lost two entries. **Frozen history stayed right while the
live document drifted** — when they disagree, the one nobody edits is often the accurate one.

**The cost shape is what makes this expensive:** `find_package(Qt6)` resolves only *after* vcpkg has
built all 112 packages, so a one-word omission fails **30 minutes in**, every time. A missing
build-time module is loud and late; a missing runtime-only module is silent forever. Neither is
caught by any local build on a machine that already has Qt.

**Nothing verified this until CI ran it.** The instructions were checked for existing, never by
following them on a machine that lacked the thing they install.

🔴 **144 `IMPORTED_LOCATION not set` errors that only appear inside an IDE — and exit code 0.**
Visual Studio writes a CMake **file API** query into `build/.cmake/api/v1/query/`. Answering
`codemodel-v2` makes CMake resolve imported-target locations for **every** configuration, and the
imported *tool* executables (`Qt::uic`, `Qt::qmlcachegen`, `Python::Interpreter`) have no location
for all four. `Debug` passes; `Release`, `MinSizeRel` and `RelWithDebInfo` each produce a wall.

**Generation still completes, build files are written, and CMake exits 0.** So the build works and
every non-IDE check is blind to it: the command line, a clean clone and CI all pass. The only thing
that sees it is the IDE, which is exactly what this project tells people to use.

**Reproduce or clear it by moving that one directory**, not by touching code. Copying only
`.cmake/api/v1/query/` into a clean build tree takes it from 0 errors to 144.

⚠️ **Four plausible explanations are wrong. Do not re-open them.** The CMake version (VS ships its
own **4.3.1** at `Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin`, while PATH has **4.4.2** —
a real difference, and not this one); a stale `Z_VCPKG_ROOT_DIR` left by a toolchain-path change;
the `vcvars` developer environment; and leftover `prebuilt`/`pylibs`. Each was tested and cleared.

**The IDE does not use the CMake on your PATH.** `env.ps1` can insist on 4.4.2 all it likes; Visual
Studio runs 4.3.1 from its own install. Any version-sensitive check must account for both.

**`dlls.manifest` is a cross-check, not a spec.** `liblz4.dll` is listed but present in neither
build, and the known-good build ran fine — the static triplet means that DLL never exists. A missing
manifest entry is not automatically a fault.

**PyPI's `aqtinstall` lags Qt's repository layout.** Install it from git, not PyPI.

🪤 **From Qt 6.12 on, `Qt6WebEngine*.dll` no longer carries Qt's version.** WebEngine and PDF are
versioned independently: beside Qt 6.12.1 they report **6.140.0**, and `aqt` lists the module as
`qtwebengine@6.140.0`. Two consequences. A pinned `aqt` older than `4c759852` does not list
`qtwebengine` for 6.12 at all, so the Qt version cannot move without `MO2_AQTINSTALL_COMMIT` moving
first. And a check that every deployed `Qt6*.dll` shares one version — a natural thing to write
after the stale-`*313*` episode above — now flags a correct install: 20 DLLs at 6.12.1 and 2 at
6.140.0 is what right looks like. Compare `Qt6Core.dll` against the pin and expect WebEngine to
differ.

🪤 **A Qt bump can start *reporting* something the application has always done.** After the move
to 6.12.1 MO2 wrote 112 `Failed to create a precise timer … downgrading to a coarse one` warnings
into `mo_interface.log` on every start; on 6.11.2 the same start wrote none. Nothing had regressed.
`QEventDispatcherWin32Private::registerTimer` is the same in both apart from one addition: 6.12.1
logs a `qWarning` where 6.11.2 fell through without a word (qtbase `c95fbe8b12`). MO2 had been asking for over a hundred precise timers
at once since long before, against a Windows limit of 16 per process, and Qt had been downgrading
them in silence. The fix belonged in `modorganizer` ([UPSTREAM.md](UPSTREAM.md) #22), not in the
Qt pin. **Diff the library's source between the two versions before concluding which side
changed** — and **read the log of a launch after a Qt bump, not just the window**: this one built
at 0 warnings and started normally.
🕰 **2026-12-03: the build's Python is 3.15**, by `cmake_common` `725f749`. The entries above that
say 3.14 describe the tree before that commit. The mechanism is the same and the file names are
not: `plugin_python` now needs `libs/python315.lib`.

🪤 **Installing a newer Python changes what `py` means.** With 3.15 installed, a bare `py` and
`py -3` start 3.15. That is harmless for the build, which reads the registry, and it is not harmless
for anything written as `py -m <tool>`: the tool lives in one interpreter's site-packages and `py`
now starts another. Always name the version.

It also reaches the Qt download, which creates its venv with `py -3`. On 2026-12-03 three of aqt's
hash-locked dependencies had no cp315 wheel (`inflate64` 1.0.4, `pybcj` 1.0.8, `pyppmd` 1.3.1), so
pip builds them from their sdists, and that needs the MSVC compiler. It worked in a scratch venv
that day. It only matters on a machine that has to download Qt.

🔴 **`windeployqt` no longer puts `d3dcompiler_47.dll` into the install, and says nothing.** It
still looks for the file, in `%WindowsSdkDir%\Redist\D3D\<arch>`, then in Qt's `bin`, then on
`PATH`. Two things changed. From Qt 6.11.1 on it skips a copy that lies in a system directory
(6.11.0 still copied it), and `--verbose 0` hides the one line that says so. And the 6.12.1 kit has
no copy in `bin`, where earlier kits had one. An install started outside a developer prompt has no
`WindowsSdkDir`, so the only hit is the one in System32, which is skipped. The install exits 0 and
MO2 starts.

It matters because `dlls.manifest` names the file. A name listed there is loaded from `bin\dlls` or
not at all: on 2026-12-03 Qt's own call, `LoadLibraryExW("D3DCompiler_47", …,
LOAD_LIBRARY_SEARCH_SYSTEM32)`, failed inside MO2 while System32 held a good copy and the same call
worked in another process. So the entry above about `liblz4.dll` has a limit: a listed name that
nothing loads may be missing, a listed name that something loads at run time may not.

Symptoms that day: one line in `mo_interface.log`, `Failed to load D3DCompiler_47/43.dll`, written
at the first use of a Direct3D-backed widget rather than at start, and a LOOT report (a
`QWebEngineView`) that stayed white instead of showing its dark page. That the missing file causes
the white page was the working assumption when this was written, not yet a measured result.

The superbuild now installs the file itself, from the Windows SDK's redistributables, and fails the
configure if it is not there (`CMakeLists.txt`, after the 7zip rule). `dxcompiler.dll` and
`dxil.dll` are also named in the manifest and also not deployed; upstream's 2.5.2.2 does not ship
them either, and nothing was seen to ask for them.

🕰 2026-12-03, later the same day: with the file installed the log line was gone and the LOOT
report painted its dark background. It still had no text, for the reason in the next entry. So the
white page is explained by the missing file as far as one before-and-after on one machine can show
it.

The session without the file also ended with a crash dump, written while MO2 was closing:
Chromium's own abort in its GL initialisation, on its GPU thread, with no GL implementation set.
The sessions after the file was installed closed without one. That the two belong together is not
shown. A dump after a normal close of a build that has the file would say they do not.

🔴 **From Qt 6.12 on, a page given to `setHtml()` without a base URL cannot load `qrc:`
resources.** WebEngine 6.140 registers `qrc` as a local scheme (qtwebengine `e7c9a5bd96`,
QTBUG-148477; its ChangeLog entry is filed under source-incompatible changes). `setHtml(html)`
loads the text as a `data:` URL, which is not local, so a `<script src="qrc:/…">` in it is refused.
Nothing fails loudly: the build is clean, `loadFinished(true)` arrives, the page paints its
background. The only trace is a JavaScript console message.

MO2's markdown page, used by the LOOT report and the update dialog, lost `qwebchannel.js` this way:
a dark, empty report, and in `mo_interface.log` the error `Uncaught ReferenceError: QWebChannel is
not defined`. **Search the log for the message instead of reading it**: MO2 logs the page's URL as
the "file name", and for a `data:` page that is the whole document, a line of some 54,000
characters with the message at its very end.

The fix is a base URL that counts as local, `setHtml(html, QUrl("qrc:/"))` (modorganizer
`e90a2662`). A file URL as base, or `load()` of the file, also work, but MO2's `MarkdownPage` lets
only `qrc` and `data` navigate. This was measured with a standalone program that loads MO2's
`markdown.html` each way against Qt 6.12.1; whoever adds a `setHtml()` call for a page that names
`qrc:` needs the base URL too. Upstream has the same two calls and meets this when it moves to
Qt 6.12.

✅ 2026-12-03: the owner ran LOOT from the build with the fix and the report showed its text. The
update dialog has the same change and was covered only by the standalone program; nobody has seen
that dialog since.

🪤 **The first web view below a window makes Qt recreate that window.** A widget window is created
on the raster surface unless something below it asks for Direct3D at that moment. When a
`QWebEngineView` or a `QQuickWidget` is parented into it later — the LOOT report, the mod info
dialog — `QWidget::setParent` destroys the native window and creates it again on the other surface,
and the whole main window is gone for a moment (QTBUG-137354, open on 2026-12-03). It happens once
per window and session, and it looks like a crash that recovered.

modorganizer `db06f585` works around it for the main window: a hidden, empty `QQuickWidget` created
in the constructor, so that the window starts on the Direct3D surface. To see which it is, start
MO2 at log level debug with `QT_LOGGING_RULES=qt.widgets.painting.debug=true`: with the workaround
the window's tree "evaluates to flushing with QRhi" at creation and no line starting "Recreating"
follows. The owner confirmed on 2026-12-03 that the window stays. The price is that Direct3D 11 is
loaded at start instead of at the first web view. The install dialog's tutorial overlay is a
`QQuickWidget` as well and does the same to that dialog; that is not handled. Take the workaround
out when Qt fixes the bug.

🪤 **`OMODFramework` 3.x is not a newer 2.2.2, and `installer_omod` cannot use it.** NuGet lists
3.0.1 as the latest version of `OMODFramework` and `OMODFramework.Scripting`, two releases ahead of
the 2.2.2 that `installer_omod` references. It is a different package under the same name:

- 3.0.1 ships assemblies for .NET 5, .NET Core 3.1 and .NET Standard 2.1 only. The plugin is C++/CLI
  on .NET Framework, which implements .NET Standard up to 2.0. A restore for a .NET Framework 4.8.1
  project stops with `NU1202: Package OMODFramework 3.0.1 is not compatible with net481`.
- Upstream's own note on 3.0.0 calls it "a complete overhaul and basically an entirely new package".
  The types the plugin's wrapper is written against (`Framework`, `ScriptRunner`, `IScriptFunctions`,
  `ICodeProgress`, `ILogger` and the settings classes) are gone or renamed.
- `erri120/OMODFramework` is archived; its last release is 3.0.1 of 2021-03-25.

Using 3.x would mean compiling the plugin for modern .NET (`/clr:netcore`, and a .NET desktop
runtime on every user's machine) and rewriting the wrapper, with no OMOD archive at hand to test the
result. Decided against on 2026-12-03: 2.2.2 is the newest version that runs on .NET Framework, and
it stays. `RtfPipe` in the same reference list is a different case: its 2.0 kept the one call the
plugin makes and was taken.

🪤 **Installing a newer Windows SDK does not move the build to it, except for one file, and what
vcpkg builds follows a different rule.** Measured on 2026-12-03 on a Windows 10.0.26100 machine
after SDK 10.0.28000 was installed next to 10.0.26100:

- **The projects stay on 26100.** For a project whose `cmake_minimum_required` is below 3.27 — the
  superbuild asks for 3.25, usvfs for 3.16 — the Visual Studio generator takes the SDK whose version
  equals the host's Windows version when that SDK is installed, and the newest one only otherwise
  (policy CMP0149). CMake 4.3.1 and 4.5.1 behave the same. So two machines with the same two SDKs
  installed build against different ones when their Windows versions differ. The generated projects
  say which: `WindowsTargetPlatformVersion` in any `.vcxproj`.
- **vcpkg takes the newest.** It builds its ports in the compiler's own environment, which picks
  the newest SDK, and its package hash does not contain the SDK. A port built from now on is
  compiled against 28000, while everything already in the binary cache keeps the SDK it was built
  with, under the same hash.
- **`d3dcompiler_47.dll` changed at once.** The superbuild ships the copy from
  `Windows Kits\10\Redist\D3D\x64`, a folder that has no version in its path. Installing 28000
  replaced that copy, and the next `cmake --install` put version 10.0.28000.2957 into `bin\dlls`,
  with the projects still on 26100.
- **To select an SDK,** set `CMAKE_SYSTEM_VERSION` to it (`10.0.28000.0`). The `WindowsSDKVersion`
  environment variable has no effect under the old policy. The nested usvfs builds receive only the
  generator, the architecture, the toolset and the toolchain file from the superbuild, so a
  selection that must reach them has to be in the toolchain file or in usvfs itself. For a test, a
  toolchain file outside the repository that sets the variable and then includes vcpkg's
  `scripts/buildsystems/vcpkg.cmake` does it.

**A selection of 28000 is not committed, because CI could not configure with it.** The readme of
the runner image `windows-2025-vs2026`, image version 20261123.321.1, lists one installed Windows
SDK, 10.0.26100.0. Check that readme (`actions/runner-images`) again before pinning a newer SDK
in a preset, and move `Windows11SDK.26100` in `.vsconfig` with it.

✅ The tree was tested against 28000 once, that way, on the same day: built from nothing in a tree
of its own with every vcpkg port rebuilt from source into a cache of its own, 0 errors and no
warning that the 26100 build does not have; start run clean; usvfs's suites 12 of 12 on x64 and
x86 with the same 78 gtest cases; the generated hook and injection code byte-identical in 55 of 55
cases of the dump harness ([ADR-029](DECISIONS.md#adr-029)). No game was started through that
build.

🪤 **pip cannot lift a version bound that a dependency declares, and a requirement pinned to a git
commit is built on the machine that installs it.** `installer_wizard` installs
`bain-wizard-interpreter`, whose 1.0.4 requires `chardet` below 6.

- A requirements file that names `bain-wizard-interpreter==1.0.4` and `chardet==7.7.0` stops with
  `ResolutionImpossible`. `--no-deps` is not accepted as a line in a requirements file, a
  constraints file can only narrow, and pip has no override. The bound has to change in the
  package's own metadata, which is why the organisation carries a fork of it
  ([UPSTREAM.md](UPSTREAM.md#python-dependencies)).
- The requirement is `bain-wizard-interpreter @ git+https://…@<commit>`. pip clones the
  repository and builds the wheel itself, so the build now needs `git` on `PATH` and fetches
  `poetry-core` for that step.
- The fork's version is still 1.0.4, so the installed `bain_wizard_interpreter-1.0.4.dist-info`
  has the same name as the release's. `direct_url.json` inside it names the repository and the
  commit; that file is how to tell which one is installed.
- The files come from a git checkout and carry its line endings, CRLF on a Windows machine with
  git's default settings. Compared with the release's files after normalising line endings, all 33
  are identical (2026-12-03).
- To move the pin: commit on the fork's `modern`, then change the commit in
  `plugin-requirements.txt`. A branch name instead of a commit would make two builds of the same
  revision differ.

---

## Verification

🔴 **A green build proves nothing about `usvfs`.** It is a DLL-injection and hooking library
(`asmjit` + `libudis86`). **Opening a mod list is not enough either** — usvfs only injects when you
launch a program **through** MO2.

**Proof lives in the instance's `logs\usvfs-*.log`.** Lines reading `type overwrite` or
`type chained patch` mean trampolines were really built — that is the libudis86 code path. Their
absence means the DLL loaded but hooked nothing, which is **not** a verification.

**Some changes emit nothing to any log and must be clicked by hand.** The mod-list filtering and
"Group by" paths, the categories editor, and Change Categories were all exercised deliberately for
exactly this reason.

**Check username masking on every run — in the INSTANCE log, not the install tree.** MO2 writes
two logs: a pre-instance-selection one to `build\install\bin\logs\mo_interface.log`, and the real one
to `%LOCALAPPDATA%\ModOrganizer\<instance>\logs\mo_interface.log`. Only the second contains
`data path: C:/Users/USERNAME/AppData/...`, which is the line the check is about.

🪤 **A portable instance cannot verify masking at all**, and fails in the shape this file is about: it
lives outside the user profile — on whatever drive you put it on — so its log holds **no**
`C:/Users/…` path at all, and a grep returns 0 masked *and*
0 leaked — indistinguishable from a clean pass. **Assert the denominator** (user-profile paths
present at all) before concluding anything. Verified 2026-08-10 on a global instance: 1 of 1 masked,
0 leaks.

**`[[nodiscard]]` warnings are worth reading individually, never batch-silencing.** Running tally
across this project: **C4834 produced 6 real bugs and 0 false alarms.** Every one was the same
shape — an unchecked `QFile::open` whose failure path still looks like success downstream.

**…but a warning class tells you where to look, never what you'll find.** C4701 came out **1 real
/ 3 false**: three "potentially uninitialized" reports in `installer_omod` were compiler
conservatism about a short-circuited `||`. Do not treat a scary class as guilty by default.
🔴 **A copy of `install\bin` with an empty `ModOrganizer.ini` is not a portable instance on a
machine where MO2 is in use — it opens the real one.** `InstanceManager::currentInstance()` takes
the instance named in the registry (`HKCU\Software\Mod Organizer Team\Mod Organizer`, value
`CurrentInstance`) and falls back to the INI beside the executable only when that value is empty.
So the recipe works on a machine with no instance selected and fails exactly on the machine of
someone who uses MO2. On 2026-12-03 a test start made this way opened the owner's real instance. It
ran 150 seconds without reaching the expected end state, and in that time it rewrote the instance's
`ModOrganizer.ini` (migrating it to the test build's version), overwrote its `mo_interface.log`,
rewrote the active profile's `modlist.txt` and `settings.ini`, and put the test copy's executable
first in `%LOCALAPPDATA%\ModOrganizer\downloadhandler.ini` as the handler for `nxm` and `modl`
links. It did not touch the registry value, the `nxm://` protocol registration, or the mods
themselves.

**`portable.txt` beside the executable is what forces the portable instance**
(`AppConfig::portableLockFileName()`, checked by `allowedToChangeInstance()`; a file with any other
name is ignored). With it, three test starts on the same machine left the real instance's INI, its
log, its profile files, `downloadhandler.ini`, the registry value and the `nxm` registration
untouched.

**What a forced-portable start still does outside its copy.** It creates
`C:\ProgramData\USVFS\__shm_sink_usvfs`, which stays behind when the process is killed; that was
observed on every run. Two more follow from the source and were not put to the test: while it runs
it holds MO2's single-instance key, so a second MO2 started meanwhile, or a clicked `nxm` link,
would be refused or handed to the test copy; and its usvfs initialisation recreates named
shared-memory objects that an MO2 already running uses too. **Do not start one while another MO2 is
open**, and tell whoever uses the machine.
The safe recipe is in [BUILD.md](BUILD.md#a-start-test-that-cannot-reach-a-real-instance).

**Read `data path:` in the first lines of `mo_interface.log` before anything else.** It names the
instance the process opened, within its first second. If that is not the copy, kill it then.

🕰 **2026-12-03, later: a forced-portable start that opens a real instance does rewrite
`downloadhandler.ini`.** The three starts above ended at "no game selected", before that point. A
copy that carried a configured instance reached the main window, ran `nxmhandler.exe reg` on the
way (`Settings::registerAsMODLHandler`, `NexusSettings::registerAsNXMHandler`), and put its own
executable first in `%LOCALAPPDATA%\ModOrganizer\downloadhandler.ini` for `nxm` and `modl`. The
protocol registration in the registry did not point at the copy afterwards. Keep the file's bytes
before such a start and put them back after it, or the first handler in the list is an executable
in a folder that has been deleted.

🪤 **An archive with both a FOMOD and a BAIN wizard opens the FOMOD dialog, and the wizard
installer seems to be missing.** `installer_wizard` declines an archive that has
`fomod/ModuleConfig.xml` while the FOMOD installer is enabled and its own setting `prefer_fomod`
is true, the default. To run the wizard on such an archive set `prefer_fomod` to false in the
plugin's settings; it is read at every install. `installer_omod` has the same shape: it is active
only when the managed game is named "Oblivion" (the game plugin of `game_bethesda`, not "Oblivion
Remastered"), and in any other instance an `.omod` goes to the manual installer without a word.

✅ **The owner ran both installers in the program on 2026-12-03**, in the build that first carried
the moved `chardet`, `RtfPipe` and .NET Framework target:

- **BAIN wizard**, Skyrim SE test instance, Farmhouse Chimneys 3.0.2 from Nexus (22 sub-packages,
  a `Wizard.txt` and a FOMOD). With `prefer_fomod` off the wizard dialog opened and the install
  went through; the mod folder holds exactly the files of the two sub-packages chosen.
- **OMOD**, a second portable copy managing Oblivion, "DarNified UI 132 OMOD" from Nexus. The RTF
  readme was shown formatted (headings, links, bold, a monospace block), then the name dialog,
  the script's menus and "Activate mod?". Two installs with different choices; each logs
  `Compilation finished with 0 Warnings and 0 Errors`, the script's five INI edits are in the
  profile's `oblivion.ini`, and both mods are enabled. The archive has no plugin and no shader,
  so "Activate plugin?" and the shader paths of [UPSTREAM.md](UPSTREAM.md) #14 and #15 did not
  run.

No crash dump and no error from either plugin. Three lines in `mo_interface.log` from these runs
read like faults and are not:

- `[E] SelectOne statement should have a single default, using the first one.` is the wizard
  interpreter's remark about the script, logged at error level.
- `[W] Plugin not found: <name>.esp` is the game plugin reading a `plugins.txt` that names a
  plugin no enabled mod provides at that moment; here the mod was installed again over itself.
- `[W] The extension of this file did not match the expected extensions for this format.`
  precedes every `Loading OMOD from …`: an `.omod` is a zip archive under another name.
