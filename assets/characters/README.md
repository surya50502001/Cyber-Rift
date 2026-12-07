# Rigged GLB Character Assets (`res://assets/characters/`)

Drop rigged `.glb` (or `.gltf`) humanoid models exported from **Blender**, **Meshy**, or **Mixamo** into this directory to replace the dev-mannequin proxy automatically via `RiggedCharacterLoader.gd`:

## Expected File Names
- `hero_surya.glb` — Main playable hero runner (white spiky hair, orange tech jacket)
- `rival_voltx.glb` — Rival runner VoltX (cyan visor / cobalt suit)
- `rival_neorun.glb` — Rival runner NeoRun (gold visor / yellow-black tech jacket)
- `rival_07.glb` — Rival runner Rival_07 (hot-pink twin-tails / pink-black suit)
- `runner_base.glb` — Optional shared fallback rigged humanoid for any additional rivals

## Recognized Humanoid Bone Names (Auto-Socketed)
- **Right Hand (Weapon / Plasma Beam Muzzle):** `mixamorig:RightHand`, `RightHand`, `hand.R`, `Hand_R`
- **Chest (Shield Dome & Thruster VFX):** `mixamorig:Spine2`, `mixamorig:Spine1`, `Chest`, `UpperChest`, `spine_02`
- **Head (Overhead Nameplate & HP Bar):** `mixamorig:Head`, `Head`, `head`

## Recognized Animation Clip Substrings
- Locomotion: `Idle`, `Sprint` / `Run`, `Jump`, `Slide`
- Combat: `Slash` / `Attack`, `BeamCast` / `Shoot`, `HitReact` / `Stagger`

