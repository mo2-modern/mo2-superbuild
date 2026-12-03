# Upstream contributions

Fixes found in this project that belong to upstream `ModOrganizer2/*` rather than to our
modernization. Each is already implemented and verified on our `modern` branches.

> 🔴 **Status: do NOT open PRs against `ModOrganizer2/*`.** The [ADR-015](DECISIONS.md#adr-015)
> gate — real use of a build made from the `mo2-modern` repos — was met on 2026-08-15, but
> submission is held behind [ADR-026](DECISIONS.md#adr-026): the project is shown in the MO2 Discord
> first, and the owner decides afterwards.
>
> The technical precondition is satisfied; the hold is a judgement call and it is the owner's. This
> file stays bookkeeping until they say otherwise.
>
> **When that reverses, upstreaming means cutting a fresh branch from `master` and applying the
> single change — never merging `modern`**, which carries our toolchain and fork-identity commits.
>
> ⚠️ **One PR per fix, and describe the evidence honestly.** Ordinary use covered the download,
> mod-install, LOOT and UI paths; it did not cover the Fallout 76 save readers (#6, #7), the
> Oblivion OMOD shader paths (#14, #15) or the Starfield blueprint regex (#9), and #17 and #20 are
> not runtime-observable at all. Submit those on their static evidence and say so.

## The count

**36 fixes: 24 source bugs, 4 mob fixes, 8 toolchain fixes.** The tables below are the source of
this number. Count the rows, do not copy the total into another file.

None was found by reading code speculatively. 15 came from the warnings-as-errors campaign, 3 from
clang-tidy, the rest from the build and superbuild work — three from the Qt 6.12 move, two from the
dependency moves of 2026-12-03, three from the first session with the build those moves produced,
the same day, and one from the dependency updates that followed it. The narrative is in
[`history/PHASE3-WARNINGS.md`](history/PHASE3-WARNINGS.md).

---

## Real bugs

Ordered roughly by severity.

| # | Bug | Repo | Our commit |
|---|---|---|---|
| 1 | Release DLL links the **debug** libudis86 — `find_library` is config-agnostic, dragging `MSVCRTD` into a DLL injected into every game process | `usvfs` | `6beaf55` |
| 2 | `TextEditor::save()` reports success and clears the modified flag after a **failed open** — silent data loss | `modorganizer` | `127cd417` |
| 3 | Profile mod-list rename logs `"Renamed N"` having written nothing | `modorganizer` | `127cd417` |
| 4 | `setItem(blankItem.get())` **double-delete** in the category importer, leaving a dangling pointer in the table | `modorganizer` | `d479fc76` |
| 5 | `unregisterGameFeatures()` returns a **negative** count — `size_t` subtraction underflows, narrows to `int`, and goes straight to the plugin API | `modorganizer` | `935e8293` |
| 6 | Every Fallout 76 save dated from an **uninitialised** `FILETIME` — out-param never written | `game_bethesda` | `034bd61` |
| 7 | Fallout 76 save fields taken **by value**, so name/level/location/number never reach the caller | `game_bethesda` | `b98c17d` |
| 8 | `DummyBSA::write` silently writes nothing — BSA invalidation switched on with no BSA on disk | `game_bethesda` | `034bd61` |
| 9 | Blueprint-plugin regex `"\.es(m\|p\|l)$"` — `\.` is an unrecognised escape and collapses to `.`, matching any character | `game_bethesda` | `034bd61` |
| 10 | `readImageBGRA` iterates rows by **`width`** instead of `height` | `game_bethesda` | `5506c90` |
| 11 | `writeBString` length byte **wraps to 0** at 255 chars — a 256-byte record announced as empty | `bsatk` | `d1adc5c` |
| 12 | `calculateBSAHash` passes a possibly-negative `char` to `tolower` — UB | `bsatk` | `d1adc5c` |
| 13 | `GetFile` `fflush`/`fclose` an **uninitialised** `FILE*` on every failure path | `lootcli` | `d8b325b` |
| 14 | A failed shader open becomes a **zero-length shader** in the generated SDP, still mapped over the game's own | `installer_omod` | `879d4fe` |
| 15 | A failed `QTemporaryFile` still registers a virtual SDP, mapping the shader package onto nothing | `installer_omod` | `879d4fe` |
| 16 | Chrome fix reports "applied" after a failed write open — and the usual cause of that failure is **exactly the condition the dialog had just warned about** | `nxmhandler` | `5ac6c25` |
| 17 | `DLLEXPORT` macro collision between two **installed public headers** — whichever is included second wins | `archive` | `764f2d3` |
| 18 | `Guard`'s move constructor never initialises `m_call`, so a moved RAII guard runs its action — or leaks the resource — on indeterminate stack memory. It is used to `::CloseHandle`. Move assignment has the mirror defect | `uibase` | `02ef8be` |
| 19 | `nexusExpires` / `nexusDownloadUser` uninitialised in **both** `ModRepositoryFileInfo` constructors and not copied by the copy constructor, while `nexusinterface.cpp` reads both to decide whether a cached Nexus download URL is still authorised | `uibase` | `822a657` |
| 20 | `ModDataChecker::fix()` takes `fileTree` and never uses it — C4100 in a **public** header, so every third-party plugin at `/W4` eats it. **Not yet fixed**, see below | `uibase` | — |
| 21 | **~120 members left indeterminate by their constructors, across 13 repos** — save-game fields shown in the UI, download bookkeeping, FOMOD condition types, raw `IOrganizer`/tree/hook pointers, semaphore state. Whole family below | 13 repos | see below |
| 22 | The game-feature "debounce" does not debounce: every plugin event queues its **own** `QTimer::singleShot(100ms)`, so a start runs the full feature refilter — and emits `modDataCheckerUpdated` / `modDataContentUpdated` — over a hundred times in its first second instead of once per interval. Each is a precise timer and Windows allows a process 16, so the rest are downgraded; Qt 6.12.1 logs every one of them (112 warnings per start). Found from that log, on the Qt 6.12 move | `modorganizer` | `4ffb7002` |
| 23 | `cid::Page` has virtual functions and no virtual destructor, and the create-instance dialog deletes its pages through `unique_ptr<cid::Page>`. The Nexus page's members are therefore never destroyed: its `NexusConnectionUI` stays connected to `NXMAccessManager` after the dialog is gone, and the next Nexus state update writes to a deleted `QListWidget` — an access violation a moment after an instance was created with a Nexus login | `modorganizer` | `9cd8a0e1` |
| 24 | `MarkdownPage`, the page behind the LOOT report and the update dialog's release notes, refuses every navigation that is not `qrc` or `data` and handed the URL to `shell::Open()`, which is `ShellExecute` on any scheme. The page shows text MO2 did not write, so a link to `file:///…exe` or to any registered protocol, in a masterlist message or in release notes, was run by the shell when clicked. Now only `http`, `https` and `mailto` reach the shell. Found while replacing the page's embedded marked; what is left open is in [TRAPS.md](TRAPS.md#editing-source) | `modorganizer` | `4fd3de30` |

### Notes on the strongest candidates

**#23 was found by its crash**, on 2026-12-03, in the first instance created with this build, and
read back from the dump. With the fix the owner created an instance and logged in to Nexus without
it; that is one run. One thing in the same code was read and not tried: with no instance at all and
no `portable.txt`, the create-instance dialog opens before `NexusInterface` exists
(`moapplication.cpp`), and the Nexus page's constructor asks for that object.

**#21 is the tree-wide sweep of that same check**, 2026-08-11, and it is **finished outside usvfs**:
310 findings → 108, of which **every single one is either a false positive (32) or one of the 76
usvfs findings deliberately refused** (below). No real, unaddressed finding remains in the other
23 repositories. `modorganizer` alone went 158 → 11, all 11 false positives.

Commits are one per repository:
`archive 3a3036f`, `esptk d21e9ae`, `bsatk cee9b6b`, `lootcli eb0c48e`, `nxmhandler 76f4607`,
`installer_bain df9a86e`, `installer_bundle 3644032`, `installer_manual 9d5e705`, `uibase deccda5`,
`game_bethesda c86472b`, `installer_fomod 49b4e8f`, `modorganizer 1f6771ae`, `usvfs 200c316`
(usvfs was committed but held back unpushed, because it is the hooking layer and was not
runtime-verified. **That blocker is now addressable**: `repos/usvfs` is at `8f049b9`, which carries
this change, so a build from these repos that has launched games through MO2 has exercised it.
Confirm the build you used was on that commit, then pushing is a decision rather than a block.)

The fix is `{}` at the declaration rather than entries in initialiser lists: type-agnostic, covers
every constructor at once, and cannot reorder a list into C5038.

🔴 **The mechanical fix is wrong in two places, and both would have compiled.**

1. **`usvfs` shared memory.** `sharedparameters.h`, `directory_tree.h` and `tree_container.h` hold
   `boost::interprocess` types — `StringT` is `bc::basic_string` with a `CharAllocatorT`, and the
   lists and maps are allocator-aware. Every constructor already initialises them with an allocator
   bound to the segment manager. A `{}` there builds an allocator bound to **no segment**: dead
   while the constructors keep working, a corruption source in a DLL injected into every game
   process the moment one stops. Reverted; clang-tidy cannot see the difference.
2. **Two-declarator lines.** `uint64_t m_FileSize, m_CompressedFileSize;` — appending `{}` once
   initialises only the second and leaves the first exactly as it was, which *looks* like a fix in
   the diff. Caught by reading the diff, not by the build.

⚠️ **Two of the three message shapes this check emits are noise here**, and counting them as defects
would have inflated the sweep by a fifth: *"does not initialize these bases"* ×1 is
`PropertyVariant`, whose body calls `PropVariantInit(this)`; *"uninitialized record type"* ×25 are
locals fully assigned on the next line (`_ULARGE_INTEGER time; time.LowPart = …`). Only
*"does not initialize these fields"* found real defects.

**#18 and #19 came from clang-tidy**, on its first correctly-configured run — one check,
`cppcoreguidelines-pro-type-member-init`, against `uibase` alone. Neither is visible to MSVC at
`/W4 /WX`, and neither would fail a test. That is the argument for the check family, and the reason
the tree-wide scan is worth its runtime.

**#20 is not fixed and is deliberately still open.** `moddatachecker.h:59` is a genuine unused
parameter in a public header, but MO2's own builds structurally cannot see it: under mob,
`mo2::uibase` is an IMPORTED target, so CMake passes its headers as `/external:I` and
`ExternalWarningLevel=TurnOffAllWarnings` silences them. It only surfaced because the superbuild
consumes uibase as an ordinary in-tree target — 84 instances, which broke `modorganizer`'s `/WX`.

That reframes the project's headline number: **"0 warnings tree-wide" has always meant "0 warnings
in each repository's own sources".** Warnings a public header inflicts on its *consumers* were
invisible by construction, and third-party plugin authors have been seeing them all along. The
superbuild restores parity with `SYSTEM` rather than editing upstream to satisfy a build-system
artifact — but the defect is real, one line, and worth submitting.

**#1 — usvfs / libudis86** is the highest-severity item and the cleanest good-faith PR. A bare
`find_library` under a multi-config generator always resolves to vcpkg's **debug** copy, because
`CMAKE_BUILD_TYPE` is undefined for every Visual Studio build. The release `usvfs_dll` therefore
shipped debug-built disassembly *and* two CRTs in one address space — two heaps, two `errno`/locale
states — inside a DLL injected into every game MO2 launches. **Almost certainly long-standing
upstream, not introduced by us**: a config-agnostic `find_library` has nothing to do with VS2026 or
v145. We are simply the first to see it, because usvfs had never actually been recompiled in this
project until mob's clean bug was fixed.

**#17 — `DLLEXPORT`** is latent today (both headers resolve to `dllimport` in a normal build) but
live under `MO2_ARCHIVE_BUILD_STATIC`, where `archive` defines the macro *empty* and following usvfs
declarations silently lose their import attribute. Two more warts sit in the same six lines:
`_declspec` (single underscore, an MSVC-only legacy spelling clang-cl rejects) and
`#endif DLLEXPORT` (stray tokens after `#endif`). **Affects third-party plugins too** — these are
shipped headers. Fix by guarding `archive`'s define with `#ifndef`, or better, giving each library
its own prefixed macro.

**#2, #3, #8, #14, #15, #16** are one pattern repeated: **an unchecked `QFile::open` whose failure
path still looks like success downstream.** Qt marks `open()` `[[nodiscard]]` for exactly this
reason. Running tally for that warning class across the tree: **6 real bugs, 0 false alarms.**

---

## Build-tool fixes (`mob`)

| Fix | Status |
|---|---|
| **`msbuild::do_clean()` runs a BUILD when no targets are set** (`tools/msbuild.cpp:192`) — it maps `targets_` to `t + ":Clean"`, but with `targets_` empty the guard emits no `-target` argument at all, so msbuild runs its default target. `flags_ \|= allow_failure` hides the consequence. **`usvfs` is the only affected task**, which is why `mob build -b usvfs` compiled nothing and reported success. One-line fix. | **Fixed** (`fb0b12b`), ready to PR |
| **`mob build -c` does not clean preset-defined binary dirs** (`tools/cmake.cpp:273`) — the clean deletes directories named after mob's *own* generators. 32 repos match by luck; `usvfs` uses `vsbuild32`/`vsbuild64` and is never cleaned. Fatal on a generator change. | **Open** — delete by hand |
| **`mob --dry` always reports download failure** (`net.cpp:108-112`) — sets `ok_ = false`, then returns early on `dry()` without ever setting it true. Every download task fails in dry mode *by construction*, so `--dry` can never validate tasks sequenced after the first downloader. Two-line fix. | Open |
| **`bootstrap.ps1` continues after a failed configure** — it only checks `$?` after the *build* step, so a failed `cmake --preset` produces a stale `mob.exe` instead of an error. | Open |

---

## Toolchain fixes that are also PR candidates

| Fix | Repo | Why upstream wants it |
|---|---|---|
| `set(CMAKE_VS_GLOBALS "ResolveNuGetPackages=false")` — one hunk that makes the repo build under CMake 4.x | `installer_omod` | CMake 4.4.2 emits `<target>_autogen` helper projects that inherit the globally-set `<TargetFrameworkVersion>`, so MSBuild runs `Microsoft.NuGet.targets` on a project with no lock file. **Ordering is load-bearing** — the `set()` must come after `dummy_cs_project` is created and before `installer_omod`. Upstream will hit this the moment they move off CMake 3.x. See [`history/PHASE1-TOOLCHAIN.md`](history/PHASE1-TOOLCHAIN.md). |
| Prefer `.slnx`, fall back to `.sln` | `mob` | The VS2026 generator emits the XML solution format and there is no CMake variable to choose. Only usvfs is affected, because it is the one task mob drives through msbuild directly. |
| A `MO2_QT_VERSION_MINOR EQUAL 12` branch: PyQt 6.12.1 / SIP 6.17.3 (`46f4063`) | `cmake_common` | `mo2_versions.cmake` maps each Qt minor to a PyQt and SIP pin and falls through to **PyQt 6.7.1** for one it does not know, with no message. Upstream needs the same three lines the day it moves to 6.12. |
| Register `Qt::NavigationMode` only below Qt 6.12 (`18eef1a`) | `plugin_python` | Qt 6.12 deprecates the enumeration, so the caster table in `pybind11_qt_enums.h` raises C4996 in every translation unit that includes it. A warning upstream, an error under `/WX`. |
| Opt each type out of pybind11 3's built-in `shared_ptr` holder support (`09bbf3b`) | `plugin_python` | pybind11 3 has `smart_holder` built in, so its `std::shared_ptr<T>` caster no longer has the `holder` member that `shared_cpp_owner_caster` replaces, and `shared_cpp_owner.h` stops compiling. `MO2_PYBIND11_SHARED_CPP_HOLDER` now opts each type and each `const` type out through pybind11's own trait, and the caster for `shared_ptr<const T>` is instantiated with `const T`. Upstream needs it the day it leaves pybind11 2.x. |
| Port `thooklib` and `tinjectlib` to the current asmjit API (`72ef1e9`) | `usvfs` | The registry's asmjit is a 2016 commit behind a 906-line patch. Any move to a maintained asmjit needs this port, and it was accepted on byte-identical generated code ([ADR-029](DECISIONS.md#adr-029)). The game-launch check it waited for was done on 2026-12-03, on x64. |
| Give the markdown page a `qrc:/` base URL (`e90a2662`) | `modorganizer` | Qt 6.12 makes `qrc` a local scheme, and a page loaded with `setHtml()` and no base URL is a `data:` page, which may no longer load `qrc:/qtwebchannel/qwebchannel.js`. The LOOT report and the update dialog come up empty, with one JavaScript error in the log ([TRAPS.md](TRAPS.md#toolchain)). Upstream needs it the day it moves to Qt 6.12. |
| A hidden, empty `QQuickWidget` in the main window (`db06f585`) | `modorganizer` | The first `QWebEngineView` or `QQuickWidget` below a window makes Qt destroy and recreate its native window, so the main window vanishes for a moment when the LOOT report or the mod info dialog first opens (QTBUG-137354, open; [TRAPS.md](TRAPS.md#toolchain)). A workaround, to be taken out when Qt fixes the bug. Upstream's 2.5.2.2 ships Qt 6.11.1; whether it shows there was not tried. |

⚠️ **The `toolchain-vs2026` tag is the clean cut point** for a toolchain-only PR branch — see
[ARCHITECTURE.md](ARCHITECTURE.md#the-toolchain-vs2026-tag). One mob commit in that tag (`cdd5779`,
fork identity) must **not** be included.
---

## Registry ports

Findings that belong to `vcpkg-registry` rather than to a source repository. Each of these ports
reached our registry from upstream's with no commit of ours on it, so the defects are upstream's
too. **Not counted above.** The fixes are in our registry since 2026-12-03 (`6b34becc`) and were
overlay ports in this repository before that ([ADR-030](DECISIONS.md#adr-030)).

| Port | Defect | Where the fix is |
|---|---|---|
| `mo2-dds-header` | The portfile downloads `DDS.h` under that bare name and installs whatever file vcpkg hands back. vcpkg keeps one downloads folder for every version, so on a machine that already cached another `DDS.h` the new one is saved as `DDS-<hash8>.h`, installed under that name, and every consumer fails with `C1083`. It bites exactly when the header is bumped, on exactly the machines that built the previous one ([TRAPS.md](TRAPS.md#vcpkg)) | `ports/mo2-dds-header` in our registry: a version-specific download name, installed with `RENAME DDS.h` |
| `mo2-dds-header` | No copyright file is installed, and vcpkg says so on every install | the same port: DirectXTex's `LICENSE` |
| `asmjit` | Pinned to a 2016 commit and kept building by a 906-line patch | replaced rather than fixed: `ports/asmjit` in our registry builds upstream unpatched ([ADR-029](DECISIONS.md#adr-029)) |

### An upstream gap in usvfs's test layout (not counted above — nothing is fixed)

`usvfs_dll` and `usvfs_proxy` set their output directories for `DEBUG` and `RELEASE`, into `lib/`
and `bin/` of the source tree. `test/CMakeLists.txt` sets `DEBUG`, `RELEASE` **and**
`RELWITHDEBINFO` for the test executables, and the tests look for the DLL relative to their own
directory, in `../../lib`. So a RelWithDebInfo build — the only configuration this project builds —
produces test executables that look for the DLL where the build did not put it. All three files are
identical to upstream `master`.

A line per target would close it. It is not done here: it is merge surface in three files for
suites the superbuild never builds, and the workaround is a copy
([BUILD.md](BUILD.md#the-suites-that-exist)).

---

## Python dependencies

A finding that belongs to a Python package a plugin installs, not to a repository this build
compiles. **Not counted above.**

| Package | Defect | Where the fix is |
|---|---|---|
| `bain-wizard-interpreter` 1.0.4 (`Holt59/bain-wizard-interpreter`) | Requires `chardet` `>=5.2.0,<6.0.0`. Nothing needs the upper bound: the package makes one call, `chardet.detect()`, its 26 tests pass with 5.2.0 and with 7.7.0, and of 91 wizard scripts in its test data the two that the versions decode differently are UTF-8, which 7.7.0 says and 5.2.0 does not. pip cannot override a dependency's bound ([TRAPS.md](TRAPS.md#toolchain)), so the bound alone held `installer_wizard` on chardet 5.2.0 | `mo2-modern/bain-wizard-interpreter`, a fork: `main` mirrors upstream, `modern` carries one commit that lifts the bound. `installer_wizard`'s `plugin-requirements.txt` pins that commit. Upstream taking the change would end the fork; nothing was sent |

---

## Missing forks, and what they actually block
Two upstream action repos are **not** forked into the org. Measured 2026-08-11; this had been
recorded as one ten-minute task blocking Phase 4 entirely, and the two halves are not alike.

| Action | Repos referencing it | What forking buys |
|---|---|---|
| `ModOrganizer2/build-with-mob-action@master` | 18 | **Correctness.** It builds against *upstream's* mob, not our fork on `modern`, so per-repo CI cannot verify this tree |
| `ModOrganizer2/check-formatting-action@master` | 20 | **A pinned SHA.** Nothing else — see below |

The formatting action pins clang-format **22** internally and exposes no version input; its only
inputs are `check-path`, `exclude-regex`, `fallback-style` and `include-regex`. Our repos pin three
versions in `.pre-commit-config.yaml`, not the four long recorded: **`22.1.5` ×19, `19.1.5` ×5,
`22.1.2` ×2**. Only three of the five 19.1.5 repos run the action, and all three are clean under
*both* formatters — checked with the actual pinned binaries from the pre-commit cache. They agree by
being 4, 11 and 6 files, not because the versions match.

**Neither fork blocks CI any longer.** The superbuild needs no action at all, and its workflow lives
in this repository at `.github/workflows/build.yml`.

### An upstream gap this turned up (not counted above — nothing is fixed)

**Three C++ repositories ship no `.clang-format`**, and there is none anywhere up the parent tree,
so clang-format falls back to LLVM style in them:

| Repo | C++ files | Runs the formatting action |
|---|---|---|
| `bsapacker` | 123 | no |
| `installer_omod` | 27 | no |
| `bsa_extractor` | 2 | **yes** — passes, because two files happen to satisfy LLVM style |

Nothing is red today, and that is luck rather than design: under their own pinned formatter
`bsapacker` and `installer_omod` produce roughly **3200 and 800** complaints. This is upstream's
configuration, not ours.

⚠️ **The trap is in the remedy.** Rolling a lint workflow out uniformly turns both repos red at
once, and the obvious response — run the formatter over them — is the mass-reformat anti-pattern:
a semantic, tree-wide diff against repositories we have to keep merging from upstream, which turns
every sync into a conflict-resolution session. Add a `.clang-format` matching the sibling repos
first, or leave these three out of the rollout.
