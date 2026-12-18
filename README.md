# 🦆 Duck Evolution (DuckFarm)

> Cria o teu lago, junta patos, funde-os em patos cada vez mais raros e faz *rebirth* até chegares ao **Galaxy Duck**.

Jogo de progressão (*idle / tycoon*) para **Roblox**, desenvolvido em **Luau** e gerido com **Rojo** + **VS Code**.
Estúdio: **GigaHawkyGames**.

> 🤖 **Vibe coded:** este projeto foi desenvolvido com programação assistida por IA ([Claude](https://claude.com/claude-code)), a partir de descrições e iterações em vez de código escrito linha a linha. Os testes automáticos (`src/server/Tests/DuckTests.luau`) servem de rede de segurança.

---

## 🎮 Como se joga

O ciclo principal do jogo, tal como é explicado no ecrã *How to Play*:

| Passo | O que fazes |
|---|---|
| 🌊 **O Lago** | Os teus patos (e o **Pato Gigante** central) põem ovos. Apanha-os na caixa de ovos. |
| 📥 **Deposit** | Fica em cima do **DEPOSIT** para enviar os ovos para a torre. |
| 💰 **Collect** | A torre transforma ovos em moedas. Fica em cima do **COLLECT**. |
| 🥚 **Incubator** | Põe uma *crate* na incubadora para chocar um pato novo. |

### Sistemas principais

- **Evolução de patos** – 43 patos, do *Original Duck* ao *Galaxy Duck* (Rubber, Mud, Bee, Ninja, Wizard, Dragon, Angel…). Funde **3 patos iguais** para subir de nível.
- **Pato Gigante** – o pato central (maior e com ovos maiores) transforma-se ao evoluir e é a única fonte de *crates*.
- **Mystery Crates** – cada *crate* tem o tier de um pato e dá o pato desse tier ou um dos 3 abaixo, com probabilidades ponderadas e *pity timer*.
- **Rebirth** – até **27 rebirths**; reinicia moedas e patos em troca de **Golden Feathers** e bónus permanentes. A partir do rebirth 16 desbloqueia o **Sky Pond** (um segundo lago).
- **Upgrades permanentes** – Egg Storage, Production Speed, Egg Value, Golden Luck, Crate Drops, Incubator Speed, Processor Boost, Bulk Buy, Offline Earnings, Walk Speed, Crate Backpack, Rebirth Head Start, Feather Multiplier…
- **Ganhos offline** – continuas a ganhar moedas enquanto estás fora (até 2 horas).
- **Recompensas diárias, roda da sorte, códigos, índice de patos e tempo de jogo.**
- **Leaderboards** – quadros no ilhéu central (OrderedDataStore, partilhados entre servidores).
- **Loja Robux** – Game Passes (x2 Coins, x2 Eggs, Auto Collect, Auto Coins, Auto Transform, Buy Max), pacotes de moedas, *boosts* e *spins*.
- **Dia e noite** com iluminação local, efeitos sonoros e UI feita em código.

---

## 🗂️ Estrutura do projeto

```
DuckFarm/
├── default.project.json      # mapeamento Rojo → Roblox
├── exe/
│   └── DuckFarm.rbxl         # cópia completa do jogo (mapa, modelos, UI) – cópia de segurança
└── src/
    ├── server/               # → ServerScriptService
    │   ├── GameServer.server.luau     # lógica principal, dados, economia, compras
    │   ├── DayNight.server.luau       # ciclo dia/noite
    │   ├── Leaderboards.server.luau   # quadros de classificação
    │   ├── ShopDoors.server.luau
    │   └── Tests/DuckTests.luau       # testes automáticos de balanceamento/regras
    ├── client/               # → StarterPlayer.StarterPlayerScripts
    │   ├── MainUI, GameClient, CrateMenu, CrateBackpack, CrateFX
    │   ├── GuideArrows, TransformArrow, IndexReveal, DiscoveryToast
    │   └── LocalDayNight, SoundFX, PadEffects, BigDuckFX, EggMultSign, TestPanel
    ├── shared/               # → ReplicatedStorage.Shared
    │   ├── DuckConfig.luau    # ⚙️ balanceamento: preços, upgrades, rebirth, loja
    │   ├── CrateConfig.luau   # probabilidades das crates
    │   ├── DuckOutfits / EggModels / DuckFX / Sounds / HowToPlay
    └── tools/                # → ServerStorage.Tools (construtores de cenário e ferramentas)
```

> O **mapa, modelos, UI e assets** (Workspace, `ReplicatedStorage.Assets`, `HowToModels`, etc.) continuam no Roblox Studio. O Rojo gere apenas o **código**; o resto está guardado em `exe/DuckFarm.rbxl`.

### 💾 Cópia de segurança do jogo

Depois de alterações no mapa, modelos ou UI: no Studio faz **File → Download a Copy**, substitui `exe/DuckFarm.rbxl` e faz commit. Para recuperar o jogo, abre esse ficheiro no Studio.

---

## 🛠️ Desenvolvimento

### Requisitos

- [Roblox Studio](https://create.roblox.com/)
- [VS Code](https://code.visualstudio.com/) com as extensões **Rojo** (`evaera.vscode-rojo`) e **Luau Language Server** (`JohnnyMorganz.luau-lsp`)
- [Rojo 7.x](https://rojo.space/) e o plugin Rojo no Studio

### Arrancar

```powershell
git clone git@github.com:GigaHawkyGames/Roblox_DuckFarm.git
cd Roblox_DuckFarm
rojo serve
```

1. Abre o jogo no Roblox Studio.
2. Na barra de plugins, clica em **Rojo → Connect**.
3. Edita os ficheiros em `src/` no VS Code. As alterações aparecem no Studio em tempo real.

### Gerar um ficheiro de place

```powershell
rojo build -o DuckFarm.rbxl
```

### Balanceamento

Quase todos os números do jogo (preços, custos de upgrades, probabilidades, rebirths, loja) estão em
[`src/shared/DuckConfig.luau`](src/shared/DuckConfig.luau) e [`src/shared/CrateConfig.luau`](src/shared/CrateConfig.luau).

---

## ⚠️ Notas importantes

- O jogo grava com `DataStoreService` (`DuckEvolution_v<SAVE_VERSION>`). **Mudar `Config.SAVE_VERSION` faz todos os jogadores recomeçarem.**
- O Studio guarda ainda muitos scripts de *backup* (`*_backup`) em `ServerStorage`. Foram deixados **fora** deste repositório de propósito.
- Os modelos `ProcessorUpgrade/*.rbxm` em `src/tools/` são binários exportados pelo Rojo.

---

## ✅ Testes

O jogo tem testes automáticos (423 verificações: economia, rebirth, crates, saves, loja…). No Studio, em Play, no servidor:

```lua
local hook = game.ServerStorage.TestHook
hook:Invoke("start", "all")
print(hook:Invoke("result")) -- repetir até terminar com "DONE"
```

---

## 📄 Licença

Projeto privado de **GigaHawkyGames**. Todos os direitos reservados.
