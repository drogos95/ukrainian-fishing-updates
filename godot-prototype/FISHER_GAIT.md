# Procedural fisher gait

19-bone technical rig; locomotion is driven by actual travelled metres.
The two feet alternate stance and swing. World-space support anchors,
terrain-height ankle targets, fixed-length thigh/shin IK, pelvis sway
and counter-rotation of chest feed the existing arm IK. The carried rod
remains attached to the right wrist. On stopping, the stance settles.
Only walk mode changes body pose; casting/retrieval and cable remain
unchanged. No visible skinned character, collision dynamics, or motion
capture; gait parameters are provisional. Test on device via rod movement.
