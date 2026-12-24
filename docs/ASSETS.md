# Assets (LOOK2)

Every third-party asset in `godot/look2/assets/`, its source and licence. All are CC0 (public domain). Everything else in the LOOK2 scene is procedural geometry and shaders written for this repo (`godot/look2/`).

| File(s) | What | Source | Author | Licence |
|---|---|---|---|---|
| `dikhololo_night_1k.hdr` | Night sky HDRI | https://polyhaven.com/a/dikhololo_night | Poly Haven (Greg Zaal / Dimitrios Savva) | CC0 |
| `tex/concrete_floor_02_*` | Hall floor (diffuse, normal, roughness) | https://polyhaven.com/a/concrete_floor_02 | Poly Haven | CC0 |
| `tex/concrete_floor_worn_02_*` | Floor variation | https://polyhaven.com/a/concrete_floor_worn_02 | Poly Haven | CC0 |
| `tex/concrete_slab_wall_*` | Hall walls | https://polyhaven.com/a/concrete_slab_wall | Poly Haven | CC0 |
| `tex/corrugated_iron_*` | Roof cladding, outside sheds | https://polyhaven.com/a/corrugated_iron | Poly Haven | CC0 |
| `tex/metal_plate_*` | Gantry deck, plinths | https://polyhaven.com/a/metal_plate | Poly Haven | CC0 |
| `tex/painted_metal_shutter_*` | Painted steel (compressor skid, frames) | https://polyhaven.com/a/painted_metal_shutter | Poly Haven | CC0 |
| `tex/rusty_metal_02_*` | Weathered steel outside | https://polyhaven.com/a/rusty_metal_02 | Poly Haven | CC0 |
| `godot/ui/fonts/Archivo-Variable.ttf` | UI type (already in the repo) | Google Fonts | Omnibus-Type | OFL 1.1 |
| `hall_glass.jpg` | The build hall seen through the holo-table lab's glass walls | A render of this game's own build hall (L28, wide camera), cropped and darkened; no third-party pixels (its textures are the CC0 sets above) | this repo | same as the game |
| `hall_backdrop.jpg` | The build hall out of focus beyond the drafting office's glass (hall look attempt 3; unused since round 4, when `hall_glass.jpg` came back behind the table) | A render of this game's own build hall (L01, expert plant, "close" camera), cropped, blurred 9 px and darkened; no third-party pixels (its textures are the CC0 sets above) | this repo | same as the game |

## Sound (phase C, 0.11.0)
- **Source and licence:** none to license. Every sound is synthesised at run time by `godot/audio/eq_audio.gd`; there are no audio files.
- **New in 0.11.0, the new-look worlds drive the shell's plant bed from live engine state:**
  - **L00:** the loop compressor while the loop runs; the converter's fire by its heat; cooling-water hiss that stops when the CW pump trips; the flare roar on a trip.
  - **Chapter 1 and chapter 3 halls:** a compressor drone when the plant has a compressor; the furnace roar from the hottest burner or bed; pipe hiss while running; a vent rumble.
  - **L14:** one-shots for the RUN lever (key), the argon valve (valve), the clamp (lock) and each wheel step (knob tick).
- **Not done:** positional (3D) audio. The bed is a stereo mix, not placed at each vessel.
- **Listening:** no human has listened to this mix. The levels and balance are untested by ear; only `look2_flow` checks that the bed is driven.

## CC0 kit pass (11-29): models, scanned materials, HDRIs
Licences checked on the sites: Poly Haven https://polyhaven.com/license (every asset CC0); ambientCG https://docs.ambientcg.com/license/ (every asset CC0 1.0). Models are the 1k glTF downloads, unmodified, in `godot/look2/assets/models/<slug>/`; `godot/look2/kit.gd` places and scales them.

| File(s) | What | Source | Author | Licence | Used for |
|---|---|---|---|---|---|
| `models/barrel_03/` | Steel drum (blue, unmarked) | https://polyhaven.com/a/barrel_03 | Poly Haven | CC0 | hall store, lab bench ends |
| `models/chemistry_set/` | Glassware stand | https://polyhaven.com/a/chemistry_set | Poly Haven | CC0 | lab benches, hall store bench |
| `models/industrial_microscope/` | Microscope | https://polyhaven.com/a/industrial_microscope | Poly Haven | CC0 | lab benches, hall store bench |
| `models/korean_fire_extinguisher_01/` | Fire extinguisher | https://polyhaven.com/a/korean_fire_extinguisher_01 | Poly Haven | CC0 | crane columns, lab bench ends |
| `models/mounted_fluorescent_lights/` | Strip light | https://polyhaven.com/a/mounted_fluorescent_lights | Poly Haven | CC0 | hall front wall |
| `models/power_box_01/` | Switch box | https://polyhaven.com/a/power_box_01 | Poly Haven | CC0 | crane columns |
| `models/propane_tank/` | Gas bottle | https://polyhaven.com/a/propane_tank | Poly Haven | CC0 | hall store shelves, lab |
| `models/steel_frame_shelves_01/` | Steel shelving | https://polyhaven.com/a/steel_frame_shelves_01 | Poly Haven | CC0 | hall store along the glass wall |
| `models/tool_cart/` | Tool cart | https://polyhaven.com/a/tool_cart | Poly Haven | CC0 | hall store, lab |
| `industrial_sunset_02_2k.hdr` | Dusk sky over an industrial site | https://polyhaven.com/a/industrial_sunset_02 | Poly Haven | CC0 | the build hall's sky (the glass wall) and its light |
| `industrial_pipe_and_valve_01_1k.hdr` | Interior HDRI | https://polyhaven.com/a/industrial_pipe_and_valve_01 | Poly Haven | CC0 | reserved for the lab's reflections |
| `tex/metal009_*` | Brushed metal (colour, normal GL, roughness) | https://ambientcg.com/a/Metal009 | ambientCG | CC0 1.0 | stainless vessels in the hall |
| `tex/paintedmetal006_*` | Painted metal (colour, normal GL, roughness) | https://ambientcg.com/a/PaintedMetal006 | ambientCG | CC0 1.0 | painted steel |

## 11-29 (Sigrid pass): L22 hall dressing and the lab title
All Poly Haven, CC0 (https://polyhaven.com/license); 1k glTF downloads, unmodified, in `godot/look2/assets/models/<slug>/`.

| File(s) | What | Source | Author | Licence | Used for |
|---|---|---|---|---|---|
| `models/cardboard_box_01/` | Cardboard box | https://polyhaven.com/a/cardboard_box_01 | Poly Haven | CC0 | stacked on pallets, L22 floor |
| `models/hand_truck/` | Hand truck | https://polyhaven.com/a/hand_truck | Poly Haven | CC0 | L22 floor |
| `models/plastic_crate_01/`, `plastic_crate_03/` | Plastic crates | https://polyhaven.com/a/plastic_crate_01 , https://polyhaven.com/a/plastic_crate_03 | Poly Haven | CC0 | stacked crates, L22 floor |
| `models/WetFloorSign_01/` | Wet-floor sign | https://polyhaven.com/a/WetFloorSign_01 | Poly Haven | CC0 | L22 floor |
| `tex/metal009_*` (already listed) | Brushed metal | https://ambientcg.com/a/Metal009 | ambientCG | CC0 1.0 | also the control panel, the T knob, the lever grip and the back tanks in the lab title |
| `tex/concrete_floor_worn_02_*` (already listed) | Concrete | https://polyhaven.com/a/concrete_floor_worn_02 | Poly Haven | CC0 | the reactor plinth |

Not CC0 files, made in code for this repo: the pallets, IBC totes, pallet jack, bollards, trench grates, oil-stain decal (L22), the hologram outline (L22 open view), the chalkboard picture, the monitor pictures, the cork board and the cable bundles (lab title). The chalkboard text is plain equations; there are no brand names.

## 11-29 (Sigrid round 2)
No new files. Made in code for this repo, not CC0 downloads: the L22 open-view ghost is now a drafting-table drawing (an ink outline shader, centre lines and dimension lines; it replaces the hologram outline named above); the L22 port lamp (caged bulb, junction box, cable); roof ducts with flashing collars for hall vents and stacks; T-posts under long pipe runs; the lab chalkboard picture is drawn glyph by glyph with the Archivo font (OFL, already in `ui/fonts/`) jittered like a hand, so no handwriting font is added.

## The plant kit (12-24, 3D pass)
`godot/look2/assets/kit/*.glb` (flange, gate valve, control valve, pump, compressor, gas cylinder and its rack, transmitter, dial gauge, manway, pipe shoe) were modelled for EQUILIBRIUM in Blender by `tools/forge/plant_kit.py` (`pip install bpy`). Nothing was downloaded. `Kit.part()` in `godot/look2/kit.gd` places them.
