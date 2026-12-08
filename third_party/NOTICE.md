# Third-party notices

- `scripts/humanoid_rig.gd` is a GDScript port of the ideas and bone-name tables in
  `templates/game-kits/vendor/HumanoidRigController.js` from **nexu-io/opengame**
  (https://github.com/nexu-io/opengame), licensed under the **Apache License 2.0**.
  Full license text: `third_party/LICENSE-opengame-Apache-2.0.txt`.
  Changes: rewritten for Godot 4 (Skeleton3D / AnimationPlayer / BoneAttachment3D),
  rotation-only clip transfer between same-family rigs, game-specific clip aliases.
- Visual polish follows the OpenMotion game references (game-feel-craft, game-stylization,
  game-textures, game-3d-animation, review-rubric) from the same repository.
- `textures/*.png` are procedurally generated for this game (seamless fBm + Sobel normals).
- Physics uses **Jolt Physics** (https://github.com/jrouwe/JoltPhysics) by Jorrit Rouwe,
  MIT License, as built into Godot Engine 4.4 (https://godotengine.org, MIT License).
