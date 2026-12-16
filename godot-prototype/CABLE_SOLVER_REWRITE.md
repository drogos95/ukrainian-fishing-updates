# Cable solver rewrite — experimental

Baseline: green build 245, commit d0b0f097a657b346f9c9bec4844a3c326716f4c2.

Sources consulted (independent GDScript implementation, no third-party code copied):
- https://obi.virtualmethodstudio.com/manual/7.1/ropecursor.html — dynamic material length at reel boundary.
- https://mslab.es/projects/RobustEOLRods/ — independent spatial and material coordinates at sliding contacts.
- https://researchportal.ip-paris.fr/en/publications/discrete-elastic-rods/ — elastic bending, twisting and quasistatic stiff modes.

The new solver replaces the old short/long XPBD split with a single implicit
tensile energy minimization for the whole routed curve. In the globally taut
frictionless limit, rest length is eliminated analytically to yield common
strain; with slack, local material reservoirs retain their rest lengths and
can slide through guide contacts. All phases use the same spatial energy solve
with a nonnegative tensile field. The same bend constraint, guide apertures,
massive endpoint, water/air forces, and public rig API are retained. The former
extra velocity damping pass is removed. The prior strict physical tests are
retained; the removed filter's implementation-specific test is replaced with
energy descent and tensile-only checks.

Limitations: this is a reduced cable model, not full DER or EoL. Fixed mesh
resolution and approximate sliding, provisional guide geometry and reel
resistance remain. Real material twist, self-contact, dynamically inserted
particles, measured friction and free ballistic coupling remain future work.
The experimental build must pass tests and device verification before adoption.
