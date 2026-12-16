# Fishing body animation
Extends the existing 19-bone technical rig without changing the line
solver. Casting drives pelvis translation and torso rotation from the
fixed-step swing; leg IK retains standing foot targets. Retrieval drives
bounded body compliance from measured assembly reaction and winding.
The left IK target follows the actual original crank knob tube centre,
using the same rotor ratio and transform as its mesh. Reach is limited
by limb lengths; diagnostics record any remaining wrist/knob gap.
No skinned model, finger grip, motion capture, muscle force calibration,
or new fish fighting mechanics. Existing casting and retrieval tests
remain mandatory, including frame-rate independence.