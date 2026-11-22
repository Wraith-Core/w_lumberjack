# w_lumberjack

Open-source **Lumberjack, Forest Woodcutting & Sawmills** resource for **Wraith Framework RedM**, built 100% with **`w_lib`** interfaces and world helpers.

## Features

- **Chop Wild Trees Across RDR2 Forests** — Dynamically detects **130+ RDR2 forest tree models** (birch, cedar, fir, pine, maple, oak, redwood, bald cypress, hickory, and dead trees) anywhere outside restricted towns and shows a unified walk-up prompt (`w.prompt.at` on **`J`**).
- **Authentic Woodcutting Animation & Skill Check** — Attaches `p_axe02x` to `PH_R_Hand`, plays RDR2's tree-chopping animation (`amb_work@world_human_tree_chop_new@working@pre_swing@male_a@trans`), runs an optional `lib.skillCheck` for bonus timber yield, and completes with `lib.progressBar`.
- **Rich Forest Drops** — Awards `wood_log`, `wood` (firewood), plus chance drops for `bark` and `wood_sap` directly into `w_inventory`.
- **4 Sawmills & Logging Yards** — Appleseed Timber Co., Strawberry Sawmill, Lemoyne Timber Yard (Rhodes), and Annesburg Logging Camp (`w.blip` + `w.prompt.at` on **`J`**):
  - **Mill Logs into Planks** (`1x wood_log` -> `3x wood_plank`) via `lib.inputDialog` + `lib.progressBar`
  - **Split Logs into Firewood** (`1x wood_log` -> `4x wood`)
  - **Sell Timber, Planks, Firewood, Bark & Sap** (single quantity picker or one-click Sell All with `lib.alertDialog` confirmation)
  - **Buy Felling Axe** right from the Sawmill Foreman
- **Server-Authoritative & Bilingual** — Chopping session validation, per-tree coordinate cooldowns, axe wear, atomic rollback on full bag, full English (`en`) and Arabic (`ar`) localization.

## Dependencies

- [`w_lib`](https://github.com/Wraith-Core/w_lib)
- [`w_core`](https://github.com/Wraith-Core/w_core)
- [`w_inventory`](https://github.com/Wraith-Core/w_inventory)

## Installation

1. Place `w_lumberjack` inside `resources/[wraith]/w_lumberjack`.
2. Add to `server.cfg` after `w_inventory`:
   ```cfg
   ensure w_lumberjack
   ```
3. Customize tree models, yields, sawmill locations, or prices in `config.lua`.

## License

Licensed under the **GNU General Public License v3.0 (GPL-3.0)** — see [LICENSE](LICENSE) and [CREDITS.md](CREDITS.md).
