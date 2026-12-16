# Single spatial cable on 234 baseline

Restore exact build 234 source tree before modifications.
Remove the isolated scalar torsion experiment from 248.
Retain the 234 XPBD position/length solver, ALE sampling and slack budget.
Guide crossings are now movable particles in the same spatial solve, with
circular aperture constraints; rotor movement acts only at the physical
source boundary and propagates by adjacent tensile constraints. No
decorative motion or new renderer. The rigid centre of each guide no longer
pins the cable's lateral motion. Source and tackle remain boundary nodes.
Provisional radii and ideal frictionless contacts; no full twist-bend
constitutive law, guide thickness or self-contact. Real fishing line need not
orbit synchronously downstream of a ring. Device testing is required.
