# 🦆 Duck Evolution (DuckFarm)

> Build your lake, collect ducks, fuse them into rarer and rarer ducks and rebirth your way up to the **Galaxy Duck**.

An idle / tycoon progression game for **Roblox**, written in **Luau** and managed with **Rojo** + **VS Code**.
Studio: **GigaHawkyGames**.

> 🤖 **Vibe coded:** this project was built with AI-assisted programming ([Claude](https://claude.com/claude-code)), from descriptions and iterations rather than hand-written line-by-line code. The automated tests (`src/server/Tests/DuckTests.luau`) act as the safety net.

---

## 🎮 How to play

The core loop, as explained by the in-game *How to Play* screen:

| Step | What you do |
|---|---|
| 🌊 **The Lake** | Your ducks (and the central **Big Duck**) lay eggs. Grab them from the egg box. |
| 📥 **Deposit** | Stand on **DEPOSIT** to send your eggs to the tower. |
| 💰 **Collect** | The tower turns eggs into coins. Stand on **COLLECT**. |
| 🥚 **Incubator** | Put a crate in the incubator to hatch a new duck. |

### Main systems

- **Duck evolution** – 43 ducks, from the *Original Duck* to the *Galaxy Duck* (Rubber, Mud, Bee, Ninja, Wizard, Dragon, Angel…). Fuse **3 identical ducks** to level up.
- **Big Duck** – the central duck (larger, with bigger eggs) transforms as it evolves and is the only source of *crates*.
- **Mystery Crates** – each crate has a duck tier and gives that tier or one of the 3 below it, with weighted odds and a *pity timer*.
- **Rebirth** – up to **27 rebirths**; resets coins and ducks in exchange for **Golden Feathers** and permanent bonuses. From rebirth 16 you unlock the **Sky Pond** (a second lake).
- **Permanent upgrades** – Egg Storage, Production Speed, Egg Value, Golden Luck, Crate Drops, Incubator Speed, Processor Boost, Bulk Buy, Offline Earnings, Walk Speed, Crate Backpack, Rebirth Head Start, Feather Multiplier…
- **Offline earnings** – keep earning coins while you are away (up to 2 hours).
- **Daily rewards, lucky wheel, codes, duck index and playtime rewards.**
- **Leaderboards** – boards on the central island (OrderedDataStore, shared across servers).
- **Robux shop** – Game Passes (x2 Coins, x2 Eggs, Auto Collect, Auto Coins, Auto Transform, Buy Max), coin packs, boosts and spins.
- **Day/night cycle** with local lighting, sound effects and a UI built entirely in code.

---

## 🗂️ Project structure

```
DuckFarm/
├── default.project.json      # Rojo → Roblox mapping
├── exe/
│   └── DuckFarm.rbxl         # full copy of the game (map, models, UI) – backup
└── src/
    ├── server/               # → ServerScriptService
    │   ├── GameServer.server.luau     # main logic, data, economy, purchases
    │   ├── DayNight.server.luau       # day/night cycle
    │   ├── Leaderboards.server.luau   # leaderboards
    │   ├── ShopDoors.server.luau
    │   └── Tests/DuckTests.luau       # automated balance/rules tests
    ├── client/               # → StarterPlayer.StarterPlayerScripts
    │   ├── MainUI, GameClient, CrateMenu, CrateBackpack, CrateFX
    │   ├── GuideArrows, TransformArrow, IndexReveal, DiscoveryToast
    │   └── LocalDayNight, SoundFX, PadEffects, BigDuckFX, EggMultSign, TestPanel
    ├── shared/               # → ReplicatedStorage.Shared
    │   ├── DuckConfig.luau    # ⚙️ balance: prices, upgrades, rebirth, shop
    │   ├── CrateConfig.luau   # crate odds
    │   ├── DuckOutfits / EggModels / DuckFX / Sounds / HowToPlay
    └── tools/                # → ServerStorage.Tools (scene builders and tools)
```

> The **map, models, UI and assets** (Workspace, `ReplicatedStorage.Assets`, `HowToModels`, etc.) stay in Roblox Studio. Rojo only manages the **code**; everything else is backed up in `exe/DuckFarm.rbxl`.

### 💾 Game backup

After changing the map, models or UI: in Studio choose **File → Download a Copy**, replace `exe/DuckFarm.rbxl` and commit. To recover the game, open that file in Studio.

---

## 🛠️ Development

### Requirements

- [Roblox Studio](https://create.roblox.com/)
- [VS Code](https://code.visualstudio.com/) with the **Rojo** (`evaera.vscode-rojo`) and **Luau Language Server** (`JohnnyMorganz.luau-lsp`) extensions
- [Rojo 7.x](https://rojo.space/) and the Rojo plugin for Studio

### Getting started

```powershell
git clone git@github.com:GigaHawkyGames/Roblox_DuckFarm.git
cd Roblox_DuckFarm
rojo serve
```

1. Open the game in Roblox Studio (open `exe/DuckFarm.rbxl` to get the full map and assets).
2. In the plugins bar, click **Rojo → Connect**.
3. Edit the files in `src/` in VS Code. Changes show up in Studio in real time.

### Build a place file

```powershell
rojo build -o DuckFarm.rbxl
```

> `rojo build` only produces the code, without the map. Use `exe/DuckFarm.rbxl` as the starting point.

### Balancing

Almost every number in the game (prices, upgrade costs, odds, rebirths, shop) lives in
[`src/shared/DuckConfig.luau`](src/shared/DuckConfig.luau) and [`src/shared/CrateConfig.luau`](src/shared/CrateConfig.luau).

---

## ⚠️ Important notes

- The game saves with `DataStoreService` (`DuckEvolution_v<SAVE_VERSION>`). **Changing `Config.SAVE_VERSION` makes every player start over.**
- Studio also holds many *backup* scripts (`*_backup`) in `ServerStorage`. They were deliberately left **out** of this repository.
- The `ProcessorUpgrade/*.rbxm` models in `src/tools/` are binaries exported by Rojo.
- Rojo syncs files to Studio in one direction only: deleting a file here does **not** delete the script in Studio, and edits made to scripts inside Studio do **not** come back. Edit code in VS Code only.

---

## ✅ Tests

The game has automated tests (423 checks: economy, rebirth, crates, saves, shop…). In Studio, in Play mode, on the server:

```lua
local hook = game.ServerStorage.TestHook
hook:Invoke("start", "all")
print(hook:Invoke("result")) -- repeat until it ends with "DONE"
```

---

## 📄 License

Private project of **GigaHawkyGames**. All rights reserved.
