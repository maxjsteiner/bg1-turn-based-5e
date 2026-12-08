# Turn-Based 5e for Baldur's Gate: Enhanced Edition

A mod that adds turn-based combat using the 2024 fifth edition rules (SRD 5.2.1).

**Status: Phase 0 skeleton. Nothing here has been run against a real game install yet.**

## Requirements

- Baldur's Gate: Enhanced Edition on Windows, v2.6.6.0 or v2.7.3.0
- [EEex](https://github.com/Bubb13/EEex/releases), installed first
- WeiDU

## Install (development)

1. Back up your game folder.
2. Install EEex.
3. Copy the `bg5etb` folder into the game folder.
4. Copy WeiDU's `weidu.exe` into the game folder as `setup-bg5etb.exe` and run it.
5. Start the game through EEex, load a save, open the debug console and run `BG5E.hello()`.

## Scope decisions

- The turn engine and the 5e rules are built together.
- Random spawns and wilderness packs with no quest link are removed. Named enemies, quest fights and dungeon set pieces are kept.
- Single-player only.

## Licence and attribution

This work includes material from the System Reference Document 5.2.1 ("SRD 5.2.1") by Wizards of the Coast LLC, available at https://www.dndbeyond.com/srd. The SRD 5.2.1 is licensed under the Creative Commons Attribution 4.0 International License, available at https://creativecommons.org/licenses/by/4.0/legalcode.

This mod is unofficial and is not affiliated with or endorsed by Wizards of the Coast or Beamdog.
