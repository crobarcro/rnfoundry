# Tiled winding overrides for radial-slotted machines

Each instance of the armature tile represents one slot. Give the prototype
one named coil label per winding layer.
For a canonical `SlottedPMMachine`, build the XFEMM `tiled-magnetic` v1 records
directly from `machine.Armature.Winding`.

```matlab
[overrides, prototypeTurns] = rnfoundry.em.rotary.radial.tiledWindingOverrides(machine);
```

For each prototype label, set its turns to `prototypeTurns(layer)` and its
circuit to `overrides{layer}.circuit{1}`. Pass `overrides` as the third argument
to `tiledmodel_mfemm(tiles, couplings, overrides)`. Preparing these values
leaves the machine unchanged and requires no solver. For automatic model
construction, use the [tiled magnetic sweep](TILED_MAGNETIC_SWEEP.md).

For a completed legacy design, call the original helper.

```matlab
overrides = tiledwindingoverrides_RADIAL_SLOTTED(design);
```

The default tile name is `stator`. Labels are `coil1`, `coil2`, … in layer
order, and circuits are `'1'`, `'2'`, … in phase order. Both functions accept
optional tile, label and circuit names in that order. For example, for two
layers and three phases, append `'slots', {'top','bottom'}, {'A','B','C'}`
to the argument list. The names must match the model. In legacy code set
each prototype label's signed turns to
`design.CoilTurns * sign(design.WindingLayout.Phases(1,layer))`.
The circuit comes from the absolute phase number. Each `turnScale` is relative
to that layer's prototype, so its first entry is always +1, even for a
negative first phase.

## Unpopulated slots

The layout must have one row per slot and one column per layer. Every entry
must be a signed integer with magnitude from 1 to the phase count. A canonical
`Winding` can represent an empty slot layer with `NaN`, but these overrides
require a circuit for every instance of the prototype label. Both `NaN` and
zero are rejected. The machine export reports the first empty slot and layer
with `rnfoundry:em:UnpopulatedSlotLayer`. Model the empty region explicitly
in the geometry. Dropping rows would shift subsequent assignments.

## Reduced sectors

The helper always returns the full winding in slot order. XFEMM requires
each `circuit` and `turnScale` vector to have exactly the tile's repeat count.
For example, a 36-slot machine modelled over 60 degrees uses six single-slot
instances. The full 36-entry vectors cannot be passed to this sector.

Before selecting a sector, verify that **every layer** has the required
circuit sequence and turn signs around the full machine. Periodic copies must
repeat the signed pattern. Antiperiodic copies must reproduce the appropriate
sign reversal. Check the field, excitation and seam boundary conditions too.
Slot count alone does not establish symmetry.

Only after these checks, select the modelled slots in tile order from **both**
vectors. Keep the original signed prototype turns, or recompute the relative
scales if the prototype changes. If symmetry is uncertain, use the full
machine. The helper neither selects a sector nor changes boundary conditions.

For the concentric, zero-current radial machine, the tiled sweep checks
periodic symmetry automatically. It makes no antiperiodic assumption. To inspect the selected sector and the reduced records
before drawing, call

```matlab
[sector, overrides, prototypeTurns] = rnfoundry.em.rotary.radial.resolveTiledSector(machine);
```

The optional second argument is the [domain reduction policy](TILED_MAGNETIC_SWEEP.md).
Omitting it selects `'Auto'`. Use `'FullMachine'` to retain every override
or `'PeriodicSector'` to require a smaller repeating sector.
