# Magidom

For game development tasks, start with the [router](.agents/skills/router/SKILL.md)
and use the skills it recommends for this Godot 4 project.
Follow the [unit spawning convention](CLAUDE.md#unit-spawning-convention) when working on units.

## Model and animation review

Whenever you create or change a model, rig, skin, attachment, or animation,
inspect the result in Godot before reporting it complete.

- Watch the affected units at gameplay zoom and close up from the front,
  side, back, and above. Check the rest pose, every affected clip, loop
  boundaries, transitions, and extreme poses. Include alternate forms,
  mounted riders, and units that share the changed asset.
- Check facing and anatomy. Follow the head, neck, limbs, wings, clothing,
  weapons, and rider through the motion. Look for twisting, detached parts,
  unrelated bones pulling vertices, stretching, clipping, foot sliding,
  drifting grips, and abrupt snaps. Verify hits line up with contact.
- Check timing, anticipation, weight transfer, arcs, follow-through, and
  recovery at gameplay speed. Scrub suspect frames and inspect bone weights.
  If you find a defect, check similar assets for it, fix it, and replay the
  affected sequences. Add a regression check where practical.
- Run relevant gameplay tests as well. Record what you viewed and tested.
  If visual review is blocked, explicitly mark it unfinished.

## Faction visual design

Apply these directions to units, structures, equipment, and effects.
Show active magic and powered technology with animated shaders and effects.
Anchor light, particles, and trails to their source and make charging, release,
and recovery readable at gameplay zoom. Preserve the physical housing and
keep silhouettes, team markers, and targeting cues clear.
Reserve ambient effects for visible sources of magic or powered equipment.
Leave ordinary creatures, physical weapons and the Martyr free of ambient
particles. Keep gameplay feedback for attacks, abilities and status changes.

- **Spiritualists** combine recognizable medieval silhouettes and craftsmanship
  with advanced magical technology. Integrate luminous energy, sacred geometry,
  and powered mechanisms into armor, weapons, and architecture.
- **Fae** draw from nature and faerie folklore. Favor organic forms, living
  materials, and woodland magic.
- **Elementalists** use futuristic high technology. Favor engineered forms,
  advanced materials, and visible power systems that channel the elements.
- **Warlocks** practice arcane and unholy magic. Favor occult symbols,
  ritual objects, cursed materials, and unsettling supernatural forms.
