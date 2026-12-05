// @github: morganp/OpenSCAD_hinge
include <../hinge_library.scad>

spine_comb_hinge(
    leaf_length     = 60,
    leaf_width      = 15,
    knuckle_od      = 4,
    knuckle_pitch   = 6.4,
    axis_separation = 8,
    pin_d           = 0.8,  // 0.8 mm steel rod; MIG welding wire is a cheap spool of it
    knuckle_gap     = 0.4,
    parts           = "both"
);
