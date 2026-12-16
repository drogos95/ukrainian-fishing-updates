# 234 + torsional physics

Baseline exact source tree: dd61cc63beeb4cb502e83152f23a65a26c28d8f9 (build 234).
Only angular state, reel angular boundary and torsion tests are added.
The previous axial, bending, reel, cast, water and rendering equations
are unchanged. Torsion is a scalar material-frame degree of freedom on
the existing continuous cable, integrated with an implicit angular
momentum solve through every guide. Circular isotropic strand, free
terminal torque, ideal guide spin, provisional no-slip effective reel
coupling. This does not cause an arbitrary orbital centreline animation.
A round, untextured strand rendered as a line strip does not visibly show
axial twist; its physical phase is stored for future material-frame mesh
rendering. Coupled twist/bend, actual swivel/roller friction, and terminal
rotational inertia are not implemented in this isolated change.
