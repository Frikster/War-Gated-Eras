# War-Gated Eras

A Civilization V mod that gates era progression through witnessing warfare.

## Overview

Progress through eras is gated by witnessing era-appropriate warfare. Each age must be earned through conflict. Gates must be unlocked sequentially - you cannot skip eras.

## Gate Requirements

| Era | Requirement |
|-----|-------------|
| **Classical** | War declaration |
| **Medieval** | Courthouse construction (requires Mathematics technology) |
| **Renaissance** | Religious warfare (war between civilizations with different religions) |
| **Industrial** | Ocean-going naval combat (ships without ocean restrictions) |
| **Modern** | Industrial era warfare (combat with Industrial-era units) |
| **Atomic** | Armored or air combat (tanks, fighters, bombers, helicopters) |
| **Information** | Nuclear weapon detonation (global event) |

## Features

- **Sequential Progression:** Cannot skip eras - must unlock them in order
- **Witnessing System:** Any civilization that has met either participant in a war witnesses the event
- **Era Leap Mechanic:** When meeting a more advanced civilization, immediately unlock all their gates
- **Multiplayer Compatible:** Works in single-player, multiplayer, and hot-seat modes
- **Mac Compatible:** Fully functional on macOS

## Installation

### From Steam Workshop

Subscribe to the mod on Steam Workshop: [War-Gated Eras](https://steamcommunity.com/sharedfiles/filedetails/?id=3602436404)

### Manual Installation

1. Download or clone this repository
2. Copy the entire folder to:
   - **Windows:** `Documents\My Games\Sid Meier's Civilization 5\MODS\`
   - **Mac:** `~/Library/Application Support/Sid Meier's Civilization 5/MODS/`
   - **Linux:** `~/.local/share/Sid Meier's Civilization 5/MODS/`
3. Launch Civilization V
4. Go to Mods menu
5. Enable "War-Gated Eras"

## Requirements

- Civilization V
- Gods & Kings DLC
- Brave New World DLC

## Technical Details

### Files

- **War-Gated Eras.modinfo** - Mod configuration and metadata
- **Core/WarGatedEras.xml** - Technology definitions for gate technologies
- **Core/WarGatedEras.lua** - Main game logic for detecting warfare and unlocking gates

### How It Works

The mod creates 7 "Gateway" technologies (one for each era from Classical to Information). These technologies:

- Are automatically granted when witnessing requirements are met
- Act as prerequisites for all normal technologies in their respective eras
- Cannot be researched normally - only unlocked through gameplay

Each gateway technology has specific warfare requirements that must be witnessed before the gate unlocks.

## Development

### Project Structure

```
War-Gated Eras (v 1)/
├── Core/
│   ├── WarGatedEras.xml    # Technology definitions
│   └── WarGatedEras.lua    # Game logic
└── War-Gated Eras.modinfo  # Mod configuration
```

### Building for Workshop

The mod can be packaged for Steam Workshop upload using p7zip:

```bash
7z a -t7z "War-Gated Eras.civ5mod" "War-Gated Eras (v 1)/"
```

## Known Issues

- None currently reported

## Version History

### 1.0 (Initial Release)
- Classical gate: War declaration
- Medieval gate: Courthouse construction
- Renaissance gate: Religious warfare
- Industrial gate: Ocean-going naval combat
- Modern gate: Industrial era warfare
- Atomic gate: Armored/air combat
- Information gate: Nuclear detonation
- Sequential gate unlocking (no chain unlocking)
- Era leap mechanic when meeting advanced civilizations

## License

This mod is provided as-is for the Civilization V community.

## Credits

- Created by: corn
- Special thanks to: Civilization 5 Modding Community

## Support

For bug reports or feature requests, please open an issue on GitHub.
