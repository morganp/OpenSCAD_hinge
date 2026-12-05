# OpenSCAD_hinge

Parametric hinge library in plain OpenSCAD (no external libraries — must load in
[OpenSCAD-gui](../OpenSCAD-gui), a custom JS-based OpenSCAD engine that does **not** support
BOSL2 or other `use`/`include` third-party libs beyond its drag-drop `.scad` file provider).

## Constraint: no BOSL2

Unlike other OpenSCAD projects in this workspace, do **not** `include <BOSL2/std.scad>` here.
OpenSCAD-gui resolves `include`/`use` only against files dropped into its own file provider,
keyed by lowercased basename — it has no bundled library set. Every module in this repo must be
self-contained vanilla OpenSCAD so it renders identically in real OpenSCAD and in OpenSCAD-gui.

## Layout

- `hinge_library.scad` — main library, one module per hinge type, all vanilla OpenSCAD.
- `examples/` — one demo file per hinge type, `include`s the library and instantiates it with
  sane defaults for preview.
- `renders/` — PNG preview per hinge type, regenerate with:
  `openscad -o renders/<name>.png --imgsize=800,600 examples/<name>_demo.scad`

## Hinge types

| Module | Use case |
|--------|----------|
| `knuckle_hinge()` | print-in-place barrel hinge for box lids, interleaved knuckles + pin |
| `piano_hinge()` | continuous knuckle hinge, cut to any length, for long lids |
| `living_hinge()` | flexible groove-cut strip hinge, thin-wall print-in-place lids |
| `door_butt_hinge()` | traditional mortise-plate butt hinge w/ countersunk screw holes, for wooden doors/cabinets |
| `snap_lid_hinge()` | pin-less snap-fit hinge for box lids, no assembly |
| `removable_hinge()` | lift-off hinge, pin leaf + socket leaf, door removes without tools |
| `crate_hinge()` | rugged-box / sci-fi crate external lug hinge, raised axis for 180°+ opening |
| `flush_knuckle_hinge()` | knuckle hinge with full-thickness leaves, scalloped edges wrap opposing knuckles at close tolerance |
| `spine_comb_hinge()` | three-piece two-axis comb hinge, identical leaves + separate flat spine bar, folds 180 flat |

## Conventions

- All modules parameterised: leaf/plate dimensions, knuckle diameter/count, pin clearance,
  screw hole size/count, `$fn` passed through, no hardcoded constants.
- Origin/orientation: hinge sits along the X axis, hinge axis (barrel) parallel to Y, closed
  flat in the XY plane at Z=0, so two leaves can be booleaned onto two mating parts directly.
- Units: mm.
- Every example file starts with `// @github: morganp/OpenSCAD_hinge` directly above its
  `include` line. OpenSCAD-gui scans that tag to auto-fetch the library when the file is
  opened outside a full-repo deep link (and re-emits it in generated code), so copied
  snippets stay self-resolving. Real OpenSCAD ignores it as a comment.

## Workflow

Add new hinge type — full checklist:

1. New module in `hinge_library.scad` (numbered comment banner matching the existing ones).
2. Matching `examples/<name>_demo.scad`, starting with the `// @github:` tag line, then
   `include <../hinge_library.scad>` and one instantiation with explicit named defaults.
3. Rendered PNG: `openscad -o renders/<name>.png --imgsize=800,600 --autocenter --viewall
   examples/<name>_demo.scad`.
4. Schematic: hand-authored dimension-callout SVG in `schematics/<name>_schematic.svg`
   (same style as existing ones: white background, Menlo 13px, yellow `#f4d35e` parts,
   red `#c0392b` dimension arrows, blue `#1a5276` labels), rasterized with
   `rsvg-convert -o schematics/<name>_schematic.png schematics/<name>_schematic.svg`.
5. Row in the hinge types table above.
6. README section, matching the existing section template exactly:
   - `## <module_name> — <short tagline>` heading + one descriptive paragraph
   - render image, then schematic image
   - SCAD Studio deep link line:
     `**[▶ Open in SCAD Studio](https://lizard-spock.co.uk/openscad-gui/?github=morganp/OpenSCAD_hinge/examples/<name>_demo.scad)** — view this demo in the browser, no install.`
   - `| Parameter | Default | Meaning |` table covering every module parameter

Test load path: this repo must also open standalone in real OpenSCAD (`openscad
examples/<name>_demo.scad`) as a regression check against the OpenSCAD-gui engine; exporting
the demo to STL (`openscad -o /tmp/<name>.stl examples/<name>_demo.scad`) additionally
verifies the geometry is manifold.
