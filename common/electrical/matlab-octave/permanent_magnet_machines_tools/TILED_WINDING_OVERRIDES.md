# Tiled winding overrides for radial-slotted machines

Use one armature tile per slot and one named coil label per winding layer.
For a completed legacy design, build the XFEMM `tiled-magnetic` v1 records with

```matlab
overrides = tiledwindingoverrides_RADIAL_SLOTTED(design);
```

The default tile name is `stator`. Labels are `coil1`, `coil2`, … in layer
order, and circuits are `'1'`, `'2'`, … in phase order. Set each prototype
label's signed turns to `design.CoilTurns * sign(design.WindingLayout.Phases(1,layer))`.
The circuit comes from the absolute phase number. Each `turnScale` is relative
to that layer's prototype, so its first entry is always +1, even for a
negative first phase.

## Unpopulated slots

The layout must have one row per slot and one column per layer. Every entry
must be a signed integer with magnitude from 1 to the phase count. A canonical
`Winding` can represent an empty slot layer with `NaN`, but these overrides
require a circuit for every instance of the prototype label. Both `NaN` and
zero are rejected. Model an empty region explicitly in the geometry or use
an explicit machine drawing. Dropping rows would shift subsequent assignments.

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
