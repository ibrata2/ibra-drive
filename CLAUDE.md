# IBRA DRIVE

One game. "أساطير الطرق" (Legends of the Road, the decorated-truck mode) lives inside it in `truck/` and is entered from the main menu button. It used to be a separate repo (ibrata2/ibra-truck); that repo is merged here and no longer released. Edit `truck/` directly.

- `truck/scripts/*.gd` — the truck mode. Its autoload is `TGame` (not `Game`, which is DRIVE's). Input actions use the `tr_` prefix via `TGame.act()`.
- Money is shared: legends amounts are dinars internally, 1000 dinars = 1 DRIVE coin (`TGame.COIN`). `TGame.pull_money()` on entering, every `TGame.save_game()` writes coins back to `Game.data.coins`. Text shows amounts with `TGame.money_str()`.
- Models: shared ones live in `models/`; `truck/models/` holds only the truck-only ones. `Models.prop()` and `Models.try_glb()` fall back to `models/<name>.glb`, so don't copy a model into both.
- Decorations: `tools/make_deco.py` (Blender bpy) builds `truck/models/deco/*.glb`. Murals: `tools/make_murals.py`.
- Tests: `godot --headless --fixed-fps 60 --path . -- --legends-test` (expects `TESTS DONE: 25 passed`).
- Release: bump `installer/VERSION`, `project.godot` config/version, `export_presets.cfg` (version/code +1, names), the version in `scripts/menu.gd`, and `installer/release_notes.md`; push to main and CI publishes Windows/Android/iPhone.
- Every app/game has an About with "برمجة وتطوير ابراهيم الخزرجي", https://ibraprogram.netlify.app/, https://t.me/ibraprogram, TikTok ibraprogram.
