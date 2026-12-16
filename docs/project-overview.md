# Project overview

A study summary of this workspace, written before going into the course
material in `training/`.
`README.md` is the how-to (install, verify, daily use); this file explains what
is here, why it is arranged this way, and where things stand.

State as of 2026-11-29: every tool resolves under `tools/root`, all shared
libraries resolve, and the `gf180mcuC` PDK is present (`./check.sh`).

---

## 1. What the project is

A personal workspace for the TMEC/NSTDA course
*Analog IC Design using Open-Source Tools* (instructor: Wittawat Yamwong).
It holds three different kinds of things:

| part | tracked in git? | what it is |
|---|---|---|
| `tools/`, `bin/`, `check.sh` | yes | how the EDA toolchain is built, configured and launched |
| `designs/` | no (only `.gitkeep`) | **your project files**: schematics, testbenches, layouts (section 7) |
| `training/` | no | course handouts, recordings, the instructor's distribution |

The guiding rule is **nothing is installed into the OS**.
The instructor's distribution untars into `/usr/local` on WSL Ubuntu 26.04,
    which does not fit this Ubuntu 24.04 machine.
So every tool is built from source into `tools/root`, and `PATH` order makes
    those copies win over any apt-installed ones.

---

## 2. Directory map

```
.
├── README.md            install -> verify -> daily use -> wiring -> troubleshooting
├── check.sh             proves the local toolchain is the one in use
├── bin/
│   ├── xschem.sh        launcher: source env.sh, cd designs/, xschem --rcfile=bin/xschemrc
│   ├── xschemrc         Tcl: source the PDK's xschemrc via $env(PDK_ROOT)/$env(PDK)
│   ├── magic.sh         launcher: same pattern, magic -rcfile bin/magicrc
│   └── magicrc          Tcl: source the PDK's <PDK>.magicrc
├── tools/
│   ├── env.sh           the single source of truth (EDA_ROOT, PDK_ROOT, PDK, VENV, CAD_ROOT)
│   ├── build.sh         builds xschem, ngspice, magic, netgen, gaw; unpacks klayout .deb
│   ├── venv_install.sh  creates $VENV and installs requirements.txt (ciel 2.6.1)
│   ├── ciel_install_pdks.sh   pins and enables the sky130 and gf180mcu PDK families
│   ├── download_klayout.sh    optional manual fetch of the klayout .deb
│   ├── xschem-sim.spiceinit   ngspice init file, copied to ~/.xschem/simulations/.spiceinit
│   ├── src/             (ignored) cloned sources + the klayout .deb
│   └── root/usr/        (ignored) the installed toolchain
├── designs/             (ignored) your project files; launchers start here
├── training/            (ignored) course material, see section 8
├── docs/                this overview
└── venv/                (ignored) python env holding ciel
```

---

## 3. The toolchain

| tool | version | role in the flow | how it gets here |
|---|---|---|---|
| xschem  | 3.4.8RC | schematic capture, netlisting, built-in waveform graphs | git clone + `./configure --prefix` |
| ngspice | 47+     | SPICE simulation (with XSPICE, CIDER, OpenMP, OSDI) | git clone + autogen + configure |
| magic   | 8.3.683 | layout, DRC, parasitic extraction | git clone + configure |
| netgen  | 1.5.323 | LVS: layout netlist vs. schematic netlist | git clone + configure |
| gaw     | git     | stand-alone analog waveform viewer | git clone + autogen + configure |
| klayout | 0.30.12 | GDS viewer/editor, also DRC/LVS decks for gf180 | official Ubuntu-24 `.deb`, `dpkg-deb -x` |

Design decisions worth remembering:

- **Absolute `--prefix`, no `DESTDIR`.**
  The binaries compile their own data paths in (xschem's sharedir, magic's
      `CAD_ROOT`, ngspice's `spinit`).
  Installing to the real prefix keeps those paths true.
  Consequence: the tree is not relocatable; moving the project means rebuilding.
- **KLayout is not compiled.**
  A Qt build takes hours; the `.deb` unpacks without root.
  Its binaries hardcode `RUNPATH=/usr/lib/klayout`, so `build.sh` moves each
      one to `lib/klayout/<name>.bin` and installs a shell wrapper that sets
      `LD_LIBRARY_PATH`.
  That is why `tools/root/usr/bin/klayout` and the `strm*` tools are scripts.
- **0.30.x is required** — the recent gf180mcu PDK's klayout scripts need it
      (last commit, `724fa6f`).

---

## 4. How the pieces are wired

`tools/env.sh` defines each setting once; everything else reads it back.

```
                    tools/env.sh
     EDA_ROOT   PATH   CAD_ROOT   PDK_ROOT   PDK   VENV
        │                  │          │       │      │
        │                  │          └───┬───┘      │
  build.sh (--prefix)      │              │      venv_install.sh
  check.sh                 │              │
                       magic         bin/xschemrc  ─► $PDK_ROOT/$PDK/libs.tech/xschem/xschemrc
                                     bin/magicrc   ─► $PDK_ROOT/$PDK/libs.tech/magic/$PDK.magicrc
```

- `build.sh` and `venv_install.sh` read `env.sh` **inside a subshell**,
      so only the one value they need escapes; `PATH` and the venv do not leak
      into a build.
- The rc files are **Tcl**: they must say `$env(PDK_ROOT)`.
  A shell-style `$PDK_ROOT` fails silently and every device shows
      `IS MISSING` — the bug that was fixed on 2026-09-03.
- xschem and magic only look for an rc file in the current directory,
      and `designs/` holds sources only.
  So the launchers `cd designs/` and pass the rc file from `bin/` explicitly.
  Starting a tool without its launcher means no PDK.
- ngspice needs `set ngbehavior=hsa` (read HSPICE-style model files) and
      `set ng_nomodcheck` in a `.spiceinit` in the simulation directory,
      which xschem puts at `~/.xschem/simulations/`.
  That copy is in place on this machine.

---

## 5. The PDKs

`PDK_ROOT` is set in `tools/env.sh`; here it points to a separate volume.
`ciel` (in `venv/`) installed two families at pinned commits:

| family | commit | variants present |
|---|---|---|
| gf180mcu | `1689ac3f…` | `gf180mcuA` `B` `C` `D` |
| sky130   | `026824c7…` | `sky130A` `sky130B` |

The course uses **`gf180mcuC`** (`PDK` in `env.sh`); `sky130A` is the alternative.
Switching is one line in `env.sh`.
Schematics are tied to the PDK they were drawn in — their symbols live in
    that PDK's library.

If the volume is not mounted, `env.sh` warns and the tools start with no
    libraries rather than failing.

---

## 6. The design flow these tools form

```
 xschem ──netlist──► ngspice ──raw──► xschem graph / gaw        (front end)
   │
   └──schematic netlist───────────────────────┐
                                              ▼
 magic ──DRC──► magic extract ──layout netlist──► netgen LVS     (back end)
   │
   └──GDS──► klayout (view, gf180 DRC decks, hand-off)
```

The end-to-end flow was verified once on 2026-09-03 with **sky130**.
Under **gf180mcuC** the front end is now confirmed (2026-11-29): the day-3
    schematics in `designs/` netlist with no missing symbols and simulate.
The back end (magic DRC/extract, netgen LVS, klayout) has not yet been re-run
    under gf180.

---

## 7. `designs/` — your project files

Everything here is yours and git-ignored, so it never lands in this repo.
`bin/xschem.sh` and `bin/magic.sh` start in this directory, so xschem's
    file dialog and magic's cell search begin here.
Contents as of 2026-11-29, all from day 3, all drawn for **gf180mcuC**:

| file | what it is | status |
|---|---|---|
| `day3_idvd.sch` | NMOS `nfet_03v3` (W/L = 0.22/0.28 µm) output curves: `dc vd 0 3.3 0.01 vg 0 3.3 0.3`, i.e. I<sub>D</sub>–V<sub>DS</sub> for V<sub>GS</sub> stepped 0…3.3 V | netlists, simulates, writes `day3_idvd.raw` |
| `day3_idvg.sch` | same bench, transfer curve: `dc vg 0 3.3 0.01` at V<sub>DS</sub> = 1 V | netlists, simulates, writes `day3_idvg.raw` |
| `day3_opamp.sch` | two-stage Miller op-amp, being drawn | netlists; does not simulate yet |

**The two I-V benches** are the same file with a different `.control` block
    un-commented.
They start from the PDK's own test bench (title block: "GlobalFoundries PDK
    Authors").
Each has:
- a `MODELS` block that pulls in `design.ngspice` and the `typical` corner
      of `sm141064.ngspice` through `$::180MCU_MODELS`, a Tcl variable set by
      the PDK's xschemrc;
- four DC sources (VG, VD, VS, VB), one for each MOSFET terminal;
- an embedded graph, plus a launcher (Ctrl+click) that loads the `.raw` into it.

**The op-amp** has a recognisable topology:
- M1/M2: PMOS input pair, with MB11 as the tail current source;
- M3/M4: NMOS current-mirror load;
- M5: common-source second stage, with MB12 as its PMOS current source;
- C1 = 1 pF: Miller compensation;
- MP1/MP2, R1 = 1 kΩ, I0 = 1 mA: bias network.

What is missing before it can simulate:
- no VDD source (only a `vdd` label), no input sources, and no analysis
      or `.control` block;
- the input gates (`net3`, `net4`) carry no labels;
- MP2's source and body and MP1's drain are floating (`net6`, `net11`,
      `net10`);
- every device is still at the symbol default W/L = 0.22/0.28 µm, so
      nothing is sized yet;
- it uses `symbols/pfet_03v3.sym` while the I-V benches use
      `gf180mcu_fd_pr/nfet_03v3.sym`.
  Both resolve and produce the same `pfet_03v3`/`nfet_03v3` models.

---

## 8. `training/` at a glance

Git-ignored; listed here only so the next step has a map.

| item | contents |
|---|---|
| `README.md` | links: course LMS, assignment page, analogstudio.vercel.app, gf180mcu PDK docs |
| `day-1` | course orientation (PDF + recording) |
| `day-2` | MOSFET I-V characteristics (PDF, two figures, notes, recording) |
| `day-3`, `day-4` | slides + recording |
| `day-5` | two recordings, no slides |
| `day-6` | slides, `day6_tb_ac.zip` (AC testbench), the instructor's `config.magicrc`, recording |
| `day-7` | `day7_utils.sch`, recording |
| `tutorial/` | xschem tutorial recording |
| `wittawat/` | the instructor's distribution: `bootstrap.sh`, `eda.tar.xz`, and its unpacked tree |
| `Analysis and Design of Elementary MOS Amplifier Stages.pdf` | Murmann's textbook on MOS stages |

The instructor's `bootstrap.sh` does the same job as this project's setup, but
    system-wide: apt packages, `~/.spiceinit`, `~/venv` with ciel, both PDKs
    into `~/pdk`, a `~/design/xschemrc`, and `eda.tar.xz` into `/usr/local`.
Its pinned PDK commits match `tools/ciel_install_pdks.sh` exactly.

---

## 9. Loose ends found while reading

None of these break anything today; they are recorded so they can be fixed
    deliberately.

- `bin/xschem.sh` and `bin/magic.sh` comments still say "sky130", though the
      default PDK is now `gf180mcuC` and the scripts themselves are PDK-neutral.
- `tools/venv_install.sh` ends by suggesting `ciel enable <sky130 commit>`,
      without `--pdk-family` and without gf180.
  `tools/ciel_install_pdks.sh` is the correct command.
- `.gitignore` still lists `/wityam-aicoss/`; the instructor's material now
      lives in `training/wittawat/`, already covered by `/training/`.
- The klayout `.deb` exists twice: `tools/` (from `download_klayout.sh`) and
      `tools/src/` (where `build.sh` downloads and looks for it).
  `download_klayout.sh` is therefore optional.
- The instructor's `training/day-6/config.magicrc` may differ from
      `bin/magicrc`; compare it when reaching day 6.
