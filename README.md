# Turn-Based 5e for Baldur's Gate: Enhanced Edition

A mod that adds turn-based combat using the 2024 fifth edition rules (SRD 5.2.1).

**Status: Phase 0 skeleton. The installer has been run on BG:EE v2.7.3.0 (Steam) with EEex v1.3.1. The in-game check has not been run yet.**

## Requirements

- Baldur's Gate: Enhanced Edition on Windows, v2.6.6.0 or v2.7.3.0
- [EEex](https://github.com/Bubb13/EEex/releases), installed first
- WeiDU

## Install (development)

1. Back up your game folder.
2. On Steam or GOG, if Siege of Dragonspear is installed, merge it first with [DLC Merger](https://github.com/Argent77/A7-DlcMerger). This must happen before any other mod.
3. Install EEex (the "EEex" component, not only "Quick Menu Core").
4. Copy the `bg5etb` folder into the game folder.
5. Copy `setup-EEex.exe` (a WeiDU binary) to `setup-bg5etb.exe` in the game folder and run it.
6. Start the game with `InfinityLoader.exe`, not the Steam Play button or `Baldur.exe`. Load a save, open the debug console and run `BG5E.hello()`.

## Scope decisions

- The turn engine and the 5e rules are built together.
- Random spawns and wilderness packs with no quest link are removed. Named enemies, quest fights and dungeon set pieces are kept.
- Single-player only.

## Licence and attribution

This work includes material from the System Reference Document 5.2.1 ("SRD 5.2.1") by Wizards of the Coast LLC, available at https://www.dndbeyond.com/srd. The SRD 5.2.1 is licensed under the Creative Commons Attribution 4.0 International License, available at https://creativecommons.org/licenses/by/4.0/legalcode.

This mod is unofficial and is not affiliated with or endorsed by Wizards of the Coast or Beamdog.
