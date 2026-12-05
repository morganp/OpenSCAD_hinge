// hinge_library.scad
// Parametric hinge library, plain OpenSCAD, no external includes.
// Loadable standalone in OpenSCAD and by OpenSCAD-gui (../OpenSCAD-gui).
//
// Hinge axis convention: barrel/knuckle axis runs along Y at x=0, z=knuckle
// radius, so the whole hinge sits flat on the Z=0 plane (printable as-is).
// Leaf 1 occupies X<0, leaf 2 occupies X>=0; each leaf is a separate solid
// so it can be positioned/unioned onto its own mating part, and the barrel
// clearances leave the joint free to rotate.

// ---------------------------------------------------------------------------
// Shared: gluable pin end cap. Disc flange sized to the knuckle face plus a
// pin-diameter stub that glues into the end knuckle bore, capping and
// retaining a cut-to-length metal rod (or printed) pin. The pinned hinge
// modules emit a pair of these via parts="caps"; they print flange-down.
// ---------------------------------------------------------------------------
module hinge_pin_cap(knuckle_od, pin_d, cap_thickness, plug_depth, fn) {
    cylinder(h=cap_thickness, d=knuckle_od, $fn=fn);
    translate([0, 0, cap_thickness])
        cylinder(h=plug_depth, d=pin_d, $fn=fn);
}

// ---------------------------------------------------------------------------
// 1. knuckle_hinge, print-in-place barrel hinge for box lids.
//    Interleaved knuckles on two leaves. By default the pin is integral to
//    leaf 1 (its knuckles are solid with the pin) and leaf 2's knuckles are
//    bored with radial clearance, so the printed part articulates with no
//    assembly. Set integral_pin=false for a bored-both-sides hinge with an
//    optional separately printed pin (print_pin=true).
// ---------------------------------------------------------------------------
module knuckle_hinge(
    leaf_length    = 40,   // length along Y (hinge axis)
    leaf_width     = 15,   // depth along X, per leaf, excluding barrel
    leaf_thickness = 3,
    knuckle_od     = 6,
    knuckle_count  = 5,    // total knuckles across both leaves (odd = pin captive at both ends)
    pin_d          = 0,    // pin diameter; 0 = auto (knuckle_od / 2)
    pin_clearance  = 0.25, // radial clearance between pin and knuckle bore
    knuckle_gap    = 0.3,  // axial clearance between adjacent knuckles, and leaf-to-barrel gap
    integral_pin   = true, // pin fused to leaf 1's knuckles (print-in-place, parts="both" only)
    print_pin      = false,// integral_pin=false only: emit loose pin beside the hinge
    cap_thickness  = 1.5,  // parts="caps": end cap flange thickness
    cap_plug_depth = 0,    // parts="caps": stub depth into the bore; 0 = auto (half an end knuckle)
    parts          = "both", // "both" | "leaf1" | "leaf2" | "pin" | "caps": emit one component
                             // only, so a caller can fuse each leaf onto a different part (lid vs
                             // box) and print the loose pin, or a pair of gluable pin end caps
                             // (for metal rod pins), as its own piece
    fn             = 48
) {
    knuckle_r = knuckle_od / 2;
    axis_z    = knuckle_r;               // barrel rests on the Z=0 plane
    seg       = leaf_length / knuckle_count;
    pin_r     = (pin_d > 0 ? pin_d : knuckle_od / 2) / 2;
    bore_r    = pin_r + pin_clearance;
    edge      = knuckle_r + knuckle_gap; // leaf plate inner edge, clears the barrel

    module barrel_seg(i) {
        translate([0, -leaf_length/2 + i*seg + knuckle_gap/2, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=seg - knuckle_gap, r=knuckle_r, $fn=fn);
    }

    // bridges the plate-to-barrel gap, only across this leaf's own knuckles
    module neck(sign, i) {
        translate([sign > 0 ? 0 : -(edge + 0.5),
                   -leaf_length/2 + i*seg + knuckle_gap/2, 0])
            cube([edge + 0.5, seg - knuckle_gap, leaf_thickness]);
    }

    module plate(sign) {
        translate([sign > 0 ? edge : -(edge + leaf_width), -leaf_length/2, 0])
            cube([leaf_width, leaf_length, leaf_thickness]);
    }

    // sign=-1 owns even-index knuckles (both ends when count is odd)
    module leaf(sign) {
        plate(sign);
        for (i = [0:knuckle_count-1])
            if ((i % 2 == 0) == (sign < 0)) {
                barrel_seg(i);
                neck(sign, i);
            }
    }

    module bore() {
        translate([0, -leaf_length/2 - 1, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length + 2, r=bore_r, $fn=fn);
    }

    // leaf 1 (X<0); a lone leaf is always bored, an integral pin can only
    // articulate when both leaves print in place around it
    if (parts == "both" && integral_pin) {
        leaf(-1);
        translate([0, -leaf_length/2, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length, r=pin_r, $fn=fn);
    } else if (parts == "both" || parts == "leaf1") {
        difference() { leaf(-1); bore(); }
    }

    // leaf 2 (X>=0), always bored
    if (parts == "both" || parts == "leaf2")
        difference() { leaf(1); bore(); }

    // loose pin: its own print (parts="pin", on the bed at the origin) or
    // emitted beside a bored-both-sides pair
    if (parts == "pin")
        translate([0, 0, pin_r])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length - knuckle_gap, r=pin_r, center=true, $fn=fn);
    else if (parts == "both" && !integral_pin && print_pin)
        translate([-(edge + leaf_width + knuckle_od), 0, pin_r])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length - knuckle_gap, r=pin_r, center=true, $fn=fn);

    // pair of gluable end caps for a rod pin, flange-down on the bed
    if (parts == "caps")
        for (s = [-1, 1])
            translate([s * knuckle_od, 0, 0])
                hinge_pin_cap(knuckle_od, pin_r * 2, cap_thickness,
                              cap_plug_depth > 0 ? cap_plug_depth : seg / 2, fn);
}

// ---------------------------------------------------------------------------
// 2. piano_hinge, continuous knuckle hinge, cut to any length.
//    Same geometry as knuckle_hinge but knuckle_count is derived from length
//    and a fixed pitch, for long lids that need even load distribution.
// ---------------------------------------------------------------------------
module piano_hinge(
    length         = 100,
    leaf_width     = 12,
    leaf_thickness = 2,
    knuckle_od     = 5,
    knuckle_pitch  = 8,   // approx spacing between knuckle centers
    pin_d          = 0,
    pin_clearance  = 0.25,
    knuckle_gap    = 0.3,
    integral_pin   = true,
    print_pin      = false,
    cap_thickness  = 1.5,
    cap_plug_depth = 0,
    parts          = "both",
    fn             = 32
) {
    // force an odd count so the pin is captive at both ends
    raw = max(3, round(length / knuckle_pitch));
    n   = raw % 2 == 0 ? raw + 1 : raw;
    knuckle_hinge(
        leaf_length    = length,
        leaf_width     = leaf_width,
        leaf_thickness = leaf_thickness,
        knuckle_od     = knuckle_od,
        knuckle_count  = n,
        pin_d          = pin_d,
        pin_clearance  = pin_clearance,
        knuckle_gap    = knuckle_gap,
        integral_pin   = integral_pin,
        print_pin      = print_pin,
        cap_thickness  = cap_thickness,
        cap_plug_depth = cap_plug_depth,
        parts          = parts,
        fn             = fn
    );
}

// ---------------------------------------------------------------------------
// 3. living_hinge, flexible groove-cut strip hinge for thin-wall,
//    print-in-place lids. Relief grooves alternate top/bottom faces, each
//    leaving a web of web_thickness, so the strip flexes without tearing.
// ---------------------------------------------------------------------------
module living_hinge(
    width         = 40,  // along Y
    length        = 10,  // fold direction, along X
    thickness     = 2,   // parent wall thickness either side of the hinge
    web_thickness = 0.6, // flexible web left behind each groove cut
    groove_count  = 3,   // number of parallel relief grooves
    groove_width  = 1.2
) {
    cut_h   = thickness - web_thickness + 0.05; // overcut past the face
    spacing = length / (groove_count + 1);
    difference() {
        cube([length, width, thickness], center=true);
        for (i = [1:groove_count]) {
            x    = -length/2 + i*spacing;
            side = (i % 2 == 1) ? 1 : -1; // alternate: cut from top, then bottom
            translate([x, 0, side * (thickness/2 + 0.05 - cut_h/2)])
                cube([groove_width, width + 1, cut_h], center=true);
        }
    }
}

// ---------------------------------------------------------------------------
// 4. door_butt_hinge, traditional mortise-plate butt hinge, e.g. brass/steel
//    hardware pattern, for wooden doors/cabinets. Two flat leaves + knuckle
//    barrel + countersunk screw holes down each leaf centerline. Both sides
//    are bored; the loose pin prints beside the hinge (print_pin).
// ---------------------------------------------------------------------------
module door_butt_hinge(
    leaf_length     = 76,   // e.g. 3" hinge
    leaf_width      = 28,
    leaf_thickness  = 2.5,
    knuckle_od      = 8,
    knuckle_count   = 5,
    screw_hole_d    = 3.5,
    screw_csk_d     = 6.5,
    screw_csk_depth = 1.5,
    screws_per_leaf = 4,
    pin_d           = 0,
    pin_clearance   = 0.3,
    knuckle_gap     = 0.3,
    print_pin       = true,
    fn              = 48
) {
    knuckle_r = knuckle_od / 2;
    edge      = knuckle_r + knuckle_gap;
    hole_x    = edge + leaf_width / 2;   // leaf centerline
    pitch     = leaf_length / (screws_per_leaf + 1);

    module screw_hole() {
        cylinder(h=leaf_thickness*3, r=screw_hole_d/2, center=true, $fn=fn);
        // countersink opens on the top face (z = leaf_thickness)
        translate([0, 0, leaf_thickness - screw_csk_depth])
            cylinder(h=screw_csk_depth + 0.05, r1=screw_hole_d/2, r2=screw_csk_d/2, $fn=fn);
    }

    difference() {
        knuckle_hinge(
            leaf_length    = leaf_length,
            leaf_width     = leaf_width,
            leaf_thickness = leaf_thickness,
            knuckle_od     = knuckle_od,
            knuckle_count  = knuckle_count,
            pin_d          = pin_d,
            pin_clearance  = pin_clearance,
            knuckle_gap    = knuckle_gap,
            integral_pin   = false,
            print_pin      = print_pin,
            fn             = fn
        );
        for (i = [1:screws_per_leaf], s = [-1, 1])
            translate([s * hole_x, -leaf_length/2 + i*pitch, 0])
                screw_hole();
    }
}

// ---------------------------------------------------------------------------
// 5. snap_lid_hinge, pin-less flex hinge for box lids: a thin web flush with
//    the top surface (so the lid folds up and over) plus an over-center
//    detent bump under the web that gives a snap feel. No assembly required.
// ---------------------------------------------------------------------------
module snap_lid_hinge(
    width          = 30,  // along Y
    box_leaf_len   = 8,   // leaf glued/printed into the box wall
    lid_leaf_len   = 8,   // leaf glued/printed into the lid wall
    leaf_thickness = 3,
    web_length     = 3,   // flex web length between leaves, along X
    web_thickness  = 0.8,
    bump_r         = 0.6  // over-center detent bump radius
) {
    total_len = box_leaf_len + web_length + lid_leaf_len;
    x0        = -total_len / 2;
    web_x     = x0 + box_leaf_len + web_length/2;
    web_top   = leaf_thickness / 2; // web flush with top surface = fold line

    // box-side leaf
    translate([x0 + box_leaf_len/2, 0, 0])
        cube([box_leaf_len, width, leaf_thickness], center=true);

    // flex web, flush with the top surface
    translate([web_x, 0, web_top - web_thickness/2])
        cube([web_length, width, web_thickness], center=true);

    // over-center detent bump on the underside of the web, axis along Y
    translate([web_x, 0, web_top - web_thickness])
        rotate([90, 0, 0])
            cylinder(h=width * 0.6, r=bump_r, center=true, $fn=24);

    // lid-side leaf
    translate([x0 + box_leaf_len + web_length + lid_leaf_len/2, 0, 0])
        cube([lid_leaf_len, width, leaf_thickness], center=true);
}

// ---------------------------------------------------------------------------
// 6. removable_hinge, lift-off (loose-joint) hinge, two fully separable
//    leaves, e.g. for printer/enclosure doors that must come off without
//    tools. Leaf 1 (X<0) carries the lower barrel half with an integral pin
//    sticking up along +Y; leaf 2 (X>=0) carries the upper barrel half with
//    a blind bore open at its lower end, so the door drops on and lifts off.
//    Countersunk screw holes down each leaf centerline. Print each leaf
//    separately, barrel axis vertical, no supports needed on the socket if
//    the bore chamfer is bridged, or flat with supports under the barrel.
// ---------------------------------------------------------------------------
module removable_hinge(
    leaf_length     = 40,   // along Y; each leaf's barrel half takes ~half
    leaf_width      = 16,
    leaf_thickness  = 3,
    knuckle_od      = 9,
    pin_d           = 0,    // 0 = auto (knuckle_od / 2)
    pin_clearance   = 0.3,  // radial clearance between pin and socket bore
    knuckle_gap     = 0.4,  // axial gap between barrel halves + leaf-to-barrel gap
    pin_engagement  = 0,    // pin depth inside the socket; 0 = auto (blind bore, full depth)
    screw_hole_d    = 3.5,
    screw_csk_d     = 6.5,
    screw_csk_depth = 1.5,
    screws_per_leaf = 2,
    fn              = 48
) {
    knuckle_r  = knuckle_od / 2;
    axis_z     = knuckle_r;                 // barrel rests on the Z=0 plane
    edge       = knuckle_r + knuckle_gap;
    half       = leaf_length / 2;
    pin_r      = (pin_d > 0 ? pin_d : knuckle_od / 2) / 2;
    bore_r     = pin_r + pin_clearance;
    barrel_len = half - knuckle_gap / 2;    // each barrel half's axial length
    engage     = pin_engagement > 0 ? pin_engagement
                                    : barrel_len - knuckle_gap; // leave a blind top wall

    module plate(sign) {
        translate([sign > 0 ? edge : -(edge + leaf_width), -half, 0])
            cube([leaf_width, leaf_length, leaf_thickness]);
    }

    // bridges the plate-to-barrel gap, only across this leaf's own barrel half
    module neck(sign, y0) {
        translate([sign > 0 ? 0 : -(edge + 0.5), y0, 0])
            cube([edge + 0.5, barrel_len, leaf_thickness]);
    }

    module barrel(y0) {
        translate([0, y0, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=barrel_len, r=knuckle_r, $fn=fn);
    }

    module screw_holes(sign) {
        pitch = leaf_length / (screws_per_leaf + 1);
        for (i = [1:screws_per_leaf])
            translate([sign * (edge + leaf_width/2), -half + i*pitch, 0]) {
                cylinder(h=leaf_thickness*3, r=screw_hole_d/2, center=true, $fn=fn);
                translate([0, 0, leaf_thickness - screw_csk_depth])
                    cylinder(h=screw_csk_depth + 0.05,
                             r1=screw_hole_d/2, r2=screw_csk_d/2, $fn=fn);
            }
    }

    // leaf 1 (X<0): lower barrel half, pin integral, pointing up along +Y
    difference() {
        union() {
            plate(-1);
            barrel(-half);
            neck(-1, -half);
            translate([0, -half, axis_z])
                rotate([-90, 0, 0])
                    cylinder(h=barrel_len + knuckle_gap + engage, r=pin_r, $fn=fn);
        }
        screw_holes(-1);
    }

    // leaf 2 (X>=0): upper barrel half, blind bore open at its lower end
    difference() {
        union() {
            plate(1);
            barrel(knuckle_gap/2);
            neck(1, knuckle_gap/2);
        }
        translate([0, knuckle_gap/2 - 0.05, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=engage + 0.05, r=bore_r, $fn=fn);
        screw_holes(1);
    }
}

// ---------------------------------------------------------------------------
// 7. crate_hinge, rugged-box / sci-fi crate external lug hinge. The barrel
//    is raised above the mounting straps on trapezoidal lug ribs, so a lid
//    can swing past 180 degrees and the hardware reads as chunky external
//    detail. Leaf 1 owns the outer knuckles, leaf 2 the middle one(s); both
//    sides are bored for a loose pin (metal rod, screw, or the printed pin
//    emitted beside the hinge). Cap-head counterbored screw holes sit on the
//    outer strip of each strap, clear of the lug ribs.
// ---------------------------------------------------------------------------
module crate_hinge(
    leaf_length     = 36,   // along Y (hinge axis)
    strap_width     = 16,   // mounting strap depth along X, per leaf
    strap_thickness = 3.5,
    knuckle_od      = 9,
    knuckle_count   = 3,    // odd = pin captive lugs at both ends on leaf 1
    axis_height     = 0,    // hinge axis height above Z=0; 0 = auto (knuckle_od)
    pin_d           = 4,    // e.g. 4mm rod; 0 = auto (knuckle_od / 2)
    pin_clearance   = 0.25,
    knuckle_gap     = 0.4,  // axial clearance between adjacent lugs
    screw_hole_d    = 3.2,
    screw_cb_d      = 6.2,  // cap-head counterbore diameter
    screw_cb_depth  = 1.5,
    screws_per_leaf = 2,
    print_pin       = true, // parts="both" only: emit a loose printed pin beside the hinge
    cap_thickness   = 1.5,  // parts="caps": end cap flange thickness
    cap_plug_depth  = 0,    // parts="caps": stub depth into the bore; 0 = auto (half an end knuckle)
    parts           = "both", // "both" | "leaf1" | "leaf2" | "pin" | "caps": emit one component
                              // only, so a caller can fuse each leaf onto a different part (lid vs
                              // box) and print the loose pin, or a pair of gluable pin end caps
                              // (for metal rod pins), as its own piece
    fn              = 48
) {
    knuckle_r = knuckle_od / 2;
    axis_z    = axis_height > 0 ? axis_height : knuckle_od;
    edge      = knuckle_r + knuckle_gap;
    seg       = leaf_length / knuckle_count;
    pin_r     = (pin_d > 0 ? pin_d : knuckle_od / 2) / 2;
    bore_r    = pin_r + pin_clearance;
    lug_base  = knuckle_od; // lug rib footprint depth on the strap

    module strap(sign) {
        translate([sign > 0 ? edge : -(edge + strap_width), -leaf_length/2, 0])
            cube([strap_width, leaf_length, strap_thickness]);
    }

    // trapezoidal rib from the strap up to the raised barrel knuckle
    module lug(sign, i) {
        y0 = -leaf_length/2 + i*seg + knuckle_gap/2;
        hull() {
            translate([0, y0, axis_z])
                rotate([-90, 0, 0])
                    cylinder(h=seg - knuckle_gap, r=knuckle_r, $fn=fn);
            translate([sign > 0 ? edge : -(edge + lug_base), y0, 0])
                cube([lug_base, seg - knuckle_gap, strap_thickness]);
        }
    }

    // sign=-1 owns even-index knuckles (both ends when count is odd)
    module leaf(sign) {
        strap(sign);
        for (i = [0:knuckle_count-1])
            if ((i % 2 == 0) == (sign < 0))
                lug(sign, i);
    }

    module bore() {
        translate([0, -leaf_length/2 - 1, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length + 2, r=bore_r, $fn=fn);
    }

    // screw holes on the outer strip of the strap, clear of the lug ribs
    module screw_holes(sign) {
        pitch  = leaf_length / (screws_per_leaf + 1);
        hole_x = edge + lug_base + (strap_width - lug_base) / 2;
        if (screws_per_leaf > 0)
            for (i = [1:screws_per_leaf])
                translate([sign * hole_x, -leaf_length/2 + i*pitch, 0]) {
                    cylinder(h=strap_thickness*3, r=screw_hole_d/2, center=true, $fn=fn);
                    translate([0, 0, strap_thickness - screw_cb_depth])
                        cylinder(h=screw_cb_depth + 0.05, r=screw_cb_d/2, $fn=fn);
                }
    }

    for (s = (parts == "leaf1" ? [-1] : parts == "leaf2" ? [1] : parts == "both" ? [-1, 1] : []))
        difference() {
            leaf(s);
            bore();
            screw_holes(s);
        }

    // loose pin: its own print (parts="pin", on the bed at the origin) or
    // emitted beside the full hinge
    if (parts == "pin")
        translate([0, 0, pin_r])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length - knuckle_gap, r=pin_r, center=true, $fn=fn);
    else if (parts == "both" && print_pin)
        translate([-(edge + strap_width + knuckle_od), 0, pin_r])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length - knuckle_gap, r=pin_r, center=true, $fn=fn);

    // pair of gluable end caps for a rod pin, flange-down on the bed
    if (parts == "caps")
        for (s = [-1, 1])
            translate([s * knuckle_od, 0, 0])
                hinge_pin_cap(knuckle_od, pin_r * 2, cap_thickness,
                              cap_plug_depth > 0 ? cap_plug_depth : seg / 2, fn);
}

// ---------------------------------------------------------------------------
// 8. flush_knuckle_hinge, knuckle hinge with full-thickness leaves: each leaf
//    plate is as thick as the knuckle barrel and runs right up to the hinge
//    axis, with a cylindrical scallop cut along its inner edge so the other
//    leaf's knuckles nest into the plate with close radial tolerance. No thin
//    plate-to-barrel neck (stronger than knuckle_hinge) and the barrel sits
//    flush inside the leaf edges. The scallop radius is exactly what the
//    geometry needs for a full 0-180 degree swing: closes flat, folds flat.
// ---------------------------------------------------------------------------
module flush_knuckle_hinge(
    leaf_length       = 40,   // length along Y (hinge axis)
    leaf_width        = 15,   // depth along X, per leaf, axis to outer edge
    knuckle_od        = 6,    // barrel OD; also the leaf plate thickness
    knuckle_count     = 5,    // total knuckles across both leaves (odd = pin captive at both ends)
    pin_d             = 0,    // pin diameter; 0 = auto (knuckle_od / 2)
    pin_clearance     = 0.25, // radial clearance between pin and knuckle bore
    knuckle_gap       = 0.3,  // axial clearance between adjacent knuckles
    scallop_clearance = 0.3,  // radial clearance between a knuckle and the opposing leaf's scallop
    back_relief       = 0,    // depth of a narrow notch cut into each leaf's scallop lip beside
                              // every opposing-knuckle segment, where that knuckle's bottom
                              // edge lands; cut into the leaf's own material only, and relieves
                              // the bind that stops the printed swing before 90 degrees
    back_relief_width = 0,    // width of that notch running outward from the seam lip;
                              // 0 = auto, spans the knuckle's full overlap over the lip
    integral_pin      = true, // pin fused to leaf 1's knuckles (print-in-place, parts="both" only)
    print_pin         = false,// integral_pin=false only: emit loose pin beside the hinge
    cap_thickness     = 1.5,  // parts="caps": end cap flange thickness
    cap_plug_depth    = 0,    // parts="caps": stub depth into the bore; 0 = auto (half an end knuckle)
    parts             = "both", // "both" | "leaf1" | "leaf2" | "pin" | "caps": emit one component
                                // only, so a caller can fuse each leaf onto a different part (lid
                                // vs box) and print the loose pin, or a pair of gluable pin end
                                // caps (for metal rod pins), as its own piece
    fn                = 48
) {
    knuckle_r = knuckle_od / 2;
    axis_z    = knuckle_r;               // barrel rests on the Z=0 plane
    seg       = leaf_length / knuckle_count;
    pin_r     = (pin_d > 0 ? pin_d : knuckle_od / 2) / 2;
    bore_r    = pin_r + pin_clearance;
    scallop_r = knuckle_r + scallop_clearance;

    // full-thickness plate, inner face on the axis plane x=0
    module plate(sign) {
        translate([sign > 0 ? 0 : -leaf_width, -leaf_length/2, 0])
            cube([leaf_width, leaf_length, knuckle_od]);
    }

    // scallop channel along the whole inner edge, clears the opposing knuckles
    module channel() {
        translate([0, -leaf_length/2 - 1, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length + 2, r=scallop_r, $fn=fn);
    }

    module barrel_seg(i) {
        translate([0, -leaf_length/2 + i*seg + knuckle_gap/2, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=seg - knuckle_gap, r=knuckle_r, $fn=fn);
    }

    // refills the scallop across this leaf's own knuckles, fusing them to the plate
    module fill(sign, i) {
        translate([sign > 0 ? 0 : -(scallop_r + 0.5),
                   -leaf_length/2 + i*seg + knuckle_gap/2, 0])
            cube([scallop_r + 0.5, seg - knuckle_gap, knuckle_od]);
    }

    // narrow top-face notch in the scallop lip beside each opposing-knuckle
    // segment, starting where the lip meets the top face (the visible bottom
    // edge of that knuckle) and running outward, so the knuckle swings past
    // without dragging. Cut per leaf into its own lip only, never into the
    // opposing knuckles, so the notches alternate sides section by section
    module relief(sign) {
        // margin scallop_clearance both sides: printed knuckles bulge past
        // nominal knuckle_r and the printed lip crest bulges inward, so an
        // edge-to-edge notch still leaves drag strips at both walls
        x0 = sqrt(scallop_r*scallop_r - knuckle_r*knuckle_r) - scallop_clearance;
        w  = back_relief_width > 0 ? back_relief_width
                                   : knuckle_r + scallop_clearance - x0;
        // along the axis the notch runs scallop_clearance past each segment
        // end (into the neighbouring fill plateau): printed knuckles also run
        // longer than nominal, and the bare knuckle_gap/2 overhang left end
        // walls the knuckle ends dragged on
        for (i = [0:knuckle_count-1])
            if ((i % 2 == 0) != (sign < 0))
                translate([sign > 0 ? x0 : -(x0 + w),
                           -leaf_length/2 + i*seg - scallop_clearance,
                           knuckle_od - back_relief])
                    cube([w, seg + 2*scallop_clearance, back_relief + 1]);
    }

    // sign=-1 owns even-index knuckles (both ends when count is odd)
    module leaf(sign) {
        difference() {
            union() {
                difference() { plate(sign); channel(); }
                for (i = [0:knuckle_count-1])
                    if ((i % 2 == 0) == (sign < 0)) {
                        barrel_seg(i);
                        fill(sign, i);
                    }
            }
            if (back_relief > 0) relief(sign);
        }
    }

    module bore() {
        translate([0, -leaf_length/2 - 1, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length + 2, r=bore_r, $fn=fn);
    }

    // leaf 1 (X<0); a lone leaf is always bored, an integral pin can only
    // articulate when both leaves print in place around it
    if (parts == "both" && integral_pin) {
        leaf(-1);
        translate([0, -leaf_length/2, axis_z])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length, r=pin_r, $fn=fn);
    } else if (parts == "both" || parts == "leaf1") {
        difference() { leaf(-1); bore(); }
    }

    // leaf 2 (X>=0), always bored
    if (parts == "both" || parts == "leaf2")
        difference() { leaf(1); bore(); }

    // loose pin: its own print (parts="pin", on the bed at the origin) or
    // emitted beside a bored-both-sides pair
    if (parts == "pin")
        translate([0, 0, pin_r])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length - knuckle_gap, r=pin_r, center=true, $fn=fn);
    else if (parts == "both" && !integral_pin && print_pin)
        translate([-(leaf_width + knuckle_od), 0, pin_r])
            rotate([-90, 0, 0])
                cylinder(h=leaf_length - knuckle_gap, r=pin_r, center=true, $fn=fn);

    // pair of gluable end caps for a rod pin, flange-down on the bed
    if (parts == "caps")
        for (s = [-1, 1])
            translate([s * knuckle_od, 0, 0])
                hinge_pin_cap(knuckle_od, pin_r * 2, cap_thickness,
                              cap_plug_depth > 0 ? cap_plug_depth : seg / 2, fn);
}

// ---------------------------------------------------------------------------
// 9. spine_comb_hinge, three-piece fine-pitch comb hinge with a separate
//    spine bar. Two axes rather than one: each leaf carries a comb on its own
//    axis and a flat spine bar pins to both, so the two leaves are IDENTICAL
//    (mirror images) instead of having to interleave with each other, and the
//    pair folds a full 180 degrees flat.
//
//    Every piece is flat and full-thickness, and every barrel sits on the Z=0
//    plane, so all three print lying down with no support and no overhang.
//    The spine is a plain bar: full width in its own slots, where its rounded
//    ends ARE the two barrels, and necked to a continuous strip through the
//    slots the leaves occupy, so it threads between their barrels.
//
//    After the Infinite Notebook by Gazzaladra (thangs.com), generalised.
//    Drawn open flat; closed, the two leaves fold up either side of the spine.
// ---------------------------------------------------------------------------
module spine_comb_hinge(
    leaf_length       = 60,   // length along Y (hinge axis)
    leaf_width        = 15,   // depth along X, per leaf, from its own axis outward
    knuckle_od        = 4,    // barrel OD; also the leaf and spine thickness (flush)
    knuckle_pitch     = 6.4,  // approx knuckle spacing along the hinge
    axis_separation   = 8,    // distance between the two hinge axes; the spine spans it
    pin_d             = 0,    // pin diameter; 0 = auto (knuckle_od / 5, min 0.8)
    pin_clearance     = 0.15, // radial clearance between pin and knuckle bore
    knuckle_gap       = 0.4,  // axial clearance between adjacent knuckles
    scallop_clearance = 0.3,  // radial clearance, leaf scallop to spine barrel
    strip_clearance   = 0.5,  // clearance, spine strip to a leaf's barrel
    print_pins        = false,// emit the two loose pins beside the hinge
    parts             = "both", // "both" | "leaf1" | "leaf2" | "spine" | "pins":
                                // emit one component only, so a caller can fuse
                                // each leaf onto a different part and print the
                                // spine and pins separately
    fn                = 32
) {
    knuckle_r = knuckle_od / 2;
    axis_z    = knuckle_r;                    // barrels rest on the Z=0 plane
    ax1       = -axis_separation / 2;         // leaf1 axis
    ax2       =  axis_separation / 2;         // leaf2 axis

    // Odd count, so both ends of the comb belong to the leaves and the spine
    // is captive between them.
    raw = max(3, round(leaf_length / knuckle_pitch));
    n   = raw % 2 == 0 ? raw + 1 : raw;
    seg = leaf_length / n;

    pin_r   = (pin_d > 0 ? pin_d : max(0.8, knuckle_od / 5)) / 2;
    bore_r  = pin_r + pin_clearance;
    scal_r  = knuckle_r + scallop_clearance;
    strip_w = axis_separation - knuckle_od - 2 * strip_clearance;

    assert(strip_w > 0.8,
           "spine_comb_hinge: axis_separation too small for a spine strip; raise it or lower knuckle_od.");
    assert(leaf_width > knuckle_r,
           "spine_comb_hinge: leaf_width must exceed the barrel radius.");

    // One knuckle segment on an axis, at slot i.
    module barrel(ax, i) {
        translate([ax, -leaf_length/2 + i*seg + knuckle_gap/2, axis_z])
            rotate([-90, 0, 0])
                cylinder(h = seg - knuckle_gap, r = knuckle_r, $fn = fn);
    }

    // Refills the cove across this leaf's own slots, fusing its barrels to the
    // plate. Without it the barrels sit loose in the cove - it shares their
    // axis and is larger than they are, so it clears the plate away from
    // exactly the material they would otherwise weld to.
    module fill(ax, dir, i) {
        translate([dir > 0 ? ax : ax - (scal_r + 0.5),
                   -leaf_length/2 + i*seg + knuckle_gap/2, 0])
            cube([scal_r + 0.5, seg - knuckle_gap, knuckle_od]);
    }

    // Bore down an axis, full length.
    module bore(ax) {
        translate([ax, -leaf_length/2 - 1, axis_z])
            rotate([-90, 0, 0])
                cylinder(h = leaf_length + 2, r = bore_r, $fn = fn);
    }

    // A leaf: full-thickness plate running out from its own axis, scalloped
    // along the inner edge to clear the spine's barrels, plus its own
    // barrels in the even slots.
    module leaf(ax, dir) {
        difference() {
            union() {
                // Cove the plate's inner edge first, then put this leaf's own
                // barrels back. The cove runs the full length, so cutting it
                // after the barrels would simply delete them - it is larger
                // than they are, sharing their axis.
                difference() {
                    translate([dir > 0 ? ax : ax - leaf_width, -leaf_length/2, 0])
                        cube([leaf_width, leaf_length, knuckle_od]);
                    translate([ax, -leaf_length/2 - 1, axis_z])
                        rotate([-90, 0, 0])
                            cylinder(h = leaf_length + 2, r = scal_r, $fn = fn);
                }
                for (i = [0 : n-1]) if (i % 2 == 0) {
                    barrel(ax, i);
                    fill(ax, dir, i);
                }
            }
            bore(ax);
        }
    }

    // The spine: continuous strip between the axes, widening to the full span
    // in the odd slots where its own barrels live.
    module spine() {
        difference() {
            union() {
                translate([-strip_w/2, -leaf_length/2, 0])
                    cube([strip_w, leaf_length, knuckle_od]);
                for (i = [0 : n-1]) if (i % 2 == 1)
                    hull() { barrel(ax1, i); barrel(ax2, i); }
            }
            bore(ax1);
            bore(ax2);
        }
    }

    module pins() {
        for (ax = [ax1, ax2])
            translate([ax, -leaf_length/2, axis_z])
                rotate([-90, 0, 0])
                    cylinder(h = leaf_length, r = pin_r, $fn = fn);
    }

    if (parts == "both" || parts == "leaf1") leaf(ax1, -1);
    if (parts == "both" || parts == "leaf2") leaf(ax2,  1);
    if (parts == "both" || parts == "spine") spine();
    if (parts == "pins") pins();
    if (parts == "both" && print_pins)
        translate([0, 0, -knuckle_od]) pins();
}
