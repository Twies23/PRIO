# Enhancement Shaman (263): stub

`Spec_Enhancement.lua` (about 160 lines). Added Aug 21 from the Icy Veins page and
**never verified or tuned**. No tests.

- All-inclusive ST / AoE lists covering both hero trees: Stormbringer (Tempest /
  Primordial Storm cycling) and Totemic (Surging Totem window), filtered by `IsKnown`.
  `cleaveAt = 2`, `aoeAt = 3`.
- **Maelstrom Weapon** is a stacking buff (0-10). Its count is **secret**, so spenders gate
  on the buff being **present** and sit below the melee builders. That approximates the
  APL rather than following stack thresholds.
- IDs are best guesses: Maelstrom Weapon 344179, Hot Hand 215785, Doom Winds 335903,
  Ascendance 114051, Crash Lightning buff 187878, Flame Shock 188389. **Elemental's
  Flame Shock turned out to be 470411**, so verify all of these with `/prio spells` and
  `/prio tracked` before relying on them.
- To bring it up to standard, follow the [spec workflow](../spec-authoring.md#workflow-the-user-follows-for-a-new-spec).
  The user hasn't asked for this.
