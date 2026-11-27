# EmeraldRecomp (FR) — Pokémon Version Émeraude, Recompiled

> **Unofficial French (BPEF) adaptation** of
> [mstan/EmeraldRecomp](https://github.com/mstan/EmeraldRecomp), built on the
> [`gbarecomp`](https://github.com/mstan/gbarecomp) framework.
> It targets the **French ROM** (SHA-1 `ca666651374d89ca439007bed54d839eb7bd14d0`)
> and **no longer builds for the USA ROM**.
>
> Function addresses were **remapped heuristically** from the USA symbols, not
> byte-aligned: expect rough edges. Not affiliated with Nintendo, Game Freak or
> The Pokémon Company, nor with the upstream author.

Static recompilation of **Pokémon Version Émeraude** (Game Boy Advance, France)
to native PC. This repository contains only original recompiler/runtime code
and symbol metadata. **No ROM, no BIOS and no ROM-derived generated code is
included**: you supply your own legally-obtained dumps and generate the game
code locally.

> ### Status — playable bring-up (FR v0.1.0)
>
> The game boots through the BIOS intro to the title screen and into gameplay.
> It is **early**: not every code path is statically recompiled, and the FR
> adaptation has not been exhaustively tested (saves, battles, contests, link
> features). The upstream USA port is the reference; this fork may lag behind it.
>
> Any code path the static recompiler hasn't covered runs through a built-in
> interpreter the first time it is hit, is then JIT-compiled to native and
> remembered on disk (see [How it self-improves](#how-it-self-improves)). With
> the heuristic FR remap this happens more often than upstream.

---

## What is different from upstream

| Area | This fork |
|------|-----------|
| ROM | French (BPEF) only. SHA-1/CRC32 are built into the executable. |
| Symbols | `variants/emerald/symbols/BPEF_*.toml` plus remapped `*.tsv`, see [`BPEF_mapping_report.md`](variants/emerald/symbols/BPEF_mapping_report.md). 52 functions (27 ambiguous, 25 unresolved) were omitted, and ROM data symbols are missing (only RAM/IO symbols are kept). |
| Mods | Manifests retargeted to `pokemon-emerald-fr`. **Widescreen and Absolute RTC patch the game with USA addresses and are untested on FR**: disable them if you see glitches. |
| Netplay | Uses a French-only build identity: both peers need this fork's build and the FR ROM. It cannot link with USA builds. Untested on FR. |
| Android / Linux | Not adapted and not tested in this fork. |
| Releases | Windows packaging script: [`tools/make_release_fr.ps1`](tools/make_release_fr.ps1). No prebuilt binaries are provided here; build from source. |

## What "static recompilation" means here

The ROM's **ARM7TDMI machine code is statically translated to native C** — every
function the game runs becomes a real generated C function. **The GBA BIOS is
recompiled and executed too** (not HLE'd or stubbed), so the boot sequence and
interrupt/SWI handlers run as real recompiled code. The rest of the console —
PPU, APU + M4A sound engine, DMA, timers, the flash save chip + RTC, and
hardware I/O — is modeled by the `gbarecomp` runtime.

Only **symbol metadata** (function names, addresses, sizes) derived from the
[`pret/pokeemerald`](https://github.com/pret/pokeemerald) decompilation enters
this repo — never its C source, build output, or toolchain.

## ROM and BIOS

| Item | Game | Region | SHA-1 | CRC32 |
|------|------|--------|-------|-------|
| ROM  | Pokémon Version Émeraude | France (BPEF) | `ca666651374d89ca439007bed54d839eb7bd14d0` | `A3FDCCB1` |
| BIOS | GBA system ROM (16 KB) | any | `300c20df6731a33952ded8c436f7f186d25d3492` | — |

Debug port: `19892`. The runtime **refuses to launch on an unrecognized ROM or
BIOS**: the SHA-1 must match.

## Quick start

1. Build from source (below).
2. Run `build\EmeraldRecomp.exe` from the `build` folder (it needs its
   `assets` and `mods` folders next to it).
3. Pick your own French ROM and your own GBA BIOS when prompted. The paths are
   cached next to the exe.
4. Play. You may briefly see the interpreter warm up new code paths; once
   warmed (and cached), they run native.

## Building from source

**Prerequisites (Windows):** [MSYS2](https://www.msys2.org/) with the mingw64
toolchain (`gcc`/`g++`), CMake, Ninja and SDL2:

```
pacman -S --needed mingw-w64-x86_64-toolchain mingw-w64-x86_64-cmake mingw-w64-x86_64-ninja mingw-w64-x86_64-SDL2
```

The commands below use `cmd.exe` syntax (`^` continues a line) with
`C:\msys64\mingw64\bin` on `PATH`.

**1. Clone with submodules**

```
git clone --recurse-submodules
https://github.com/Luminais73/EmeraldRecomp-FR.git
```

**2. Supply your files** (both are gitignored and never committed):

- ROM: `variants\emerald\roms\emerald_fra.gba`
- BIOS: `gbarecomp\bios\gba_bios.bin`

**3. Build the recompiler**

```
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --target gba_recompile
```

**4. Generate the game code from your ROM** (the output is ROM-derived: it is
gitignored and must never be published):

```
build\gbarecomp_build\gba_recompile.exe ^
  --rom variants\emerald\roms\emerald_fra.gba ^
  --config variants\emerald\game.toml ^
  --config variants\emerald\symbols\BPEF_symbols.toml ^
  --config variants\emerald\symbols\BPEF_reviewed_seeds.toml ^
  --symbols variants\emerald\symbols\imported_symbols.tsv ^
  --data-symbols variants\emerald\symbols\imported_data_symbols.tsv ^
  --out variants\emerald\generated
```

`game.toml` must be the first `--config`: it is the base, the other two are
overlays. The output is `recompiled_000.cpp`…`recompiled_063.cpp`,
`dispatch_table.cpp` and `recompiled.h`.

**5. Generate the recompiled BIOS** (derived from your BIOS dump, never
published either):

```
build\gbarecomp_build\gba_recompile.exe ^
  --bios gbarecomp\bios\gba_bios.bin ^
  --config gbarecomp\bios\gba_bios.toml ^
  --out gbarecomp\src\runtime\generated_bios
```

**6. Build the game**

```
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release
cmake --build build --target EmeraldRecomp
```

The recompiled code is split in 64 translation units: expect a long compile
(use `-j 4` if you are short on RAM). The executable is `build\EmeraldRecomp.exe`.

**Troubleshooting**

- `undefined reference to kDispatchTable` or `gf_ReadFlash…`: step 4 was not
  run, or `variants\emerald\generated\` is empty.
- `control-flow entries into [[data_range]]`: a `data_range` in
  `BPEF_symbols.toml` overlaps real code. Check the reported addresses against
  the ROM.
- *ROM not recognized*: the SHA-1/CRC32 passed to `add_gba_variant` in
  `CMakeLists.txt` and in `recomplauncher.json` must match your ROM.

## Controls

| GBA button | Keyboard      |
|------------|---------------|
| D-Pad      | Arrow keys    |
| A          | Z             |
| B          | X             |
| Start      | Enter         |
| Select     | Backspace     |

Save states: **Shift+F1–F9** save to a slot, **F1–F9** load it.

## Mods

The bundled mod catalog is in `mods/preloaded`. **Gameplay Diagnostics** records
a bounded local troubleshooting log and can be turned off in the launcher. The
[overworld widescreen experiment](docs/WIDESCREEN_EXPERIMENT.md) and
**Absolute RTC** were written for the USA ROM; their hardcoded addresses have
not been remapped, so treat them as experimental on this ROM.

## Multiplayer

Upstream supports two-player Link Cable / Wireless Adapter netplay through
`recomp-net` (see [`docs/NETPLAY.md`](docs/NETPLAY.md) and the engine's
[wireless validation and limits](https://github.com/mstan/gbarecomp/blob/main/docs/WIRELESS.md)).
In this fork it is **untested** with the French ROM, and both players must run
the same build of this fork.

## How it self-improves

`gbarecomp`'s coverage is honest: a path that wasn't statically recompiled is
**bridged through the interpreter** the first time, loudly, then healed:

- **First hit:** the interpreter runs the missed function (correct, just not
  native) and the runtime records it (a `[gbarecomp:dispatch] MISS` line, and
  `dispatch_misses.log` next to the exe).
- **Heal:** the function is JIT-compiled to native in-process via a
  toolchain-less backend (sljit).
- **Persist:** the healed path is written to a per-ROM cache
  (`recomp_cache/<rom-sha1>/`), so the next launch compiles it up front.

A handful of instruction patterns the JIT can't lower yet stay on the
interpreter. Self-improvement is on by default; set
`GBARECOMP_SELFHEAL_RECOMPILE=0` for a pure-interpreter run.

If the game crashes or freezes at a specific place, please open an issue with
where it happens and the `MISS` addresses from the console: they point to the
symbol or `data_range` entries that need fixing in `BPEF_*.toml`.

## RecompLauncher manifest

`recomplauncher.json` describes the French ROM (CRC32 `a3fdccb1`) and starts the
executable with `--rom`. Choose your own GBA BIOS in the game setup on first
launch.

## Credits

- [mstan](https://github.com/mstan): [EmeraldRecomp](https://github.com/mstan/EmeraldRecomp)
  and the [gbarecomp](https://github.com/mstan/gbarecomp) framework this fork is
  built on. Please also read the upstream README for the original project's
  scope and status.
- [pret/pokeemerald](https://github.com/pret/pokeemerald): the decompilation
  whose symbol metadata (names, addresses, sizes) the USA/FR symbol tables are
  derived from.

## License

This project's code is covered by the
[PolyForm Noncommercial License 1.0.0](LICENSE). [PERMISSIONS.md](PERMISSIONS.md)
grants standing permission for voluntary donations, sponsorships and
advertising revenue; payment must not buy access to the software, games built
with it, or their updates, features or content, including early access.
Third-party components retain their own licenses. Keep `LICENSE` and
`PERMISSIONS.md` with any redistribution.

## Legal

This project contains **no copyrighted ROM data, no Nintendo BIOS, and no
decomp source** — only original recompiler/runtime code and symbol metadata.
**You must supply your own legally-dumped ROM and BIOS.** Code generated from
them (`variants/emerald/generated/`, `gbarecomp/src/runtime/generated_bios/`)
is derived from copyrighted material and must not be redistributed. Pokémon
and Émeraude are trademarks of Nintendo / Game Freak / The Pokémon Company;
this project is an unaffiliated, non-commercial preservation and research
effort.
