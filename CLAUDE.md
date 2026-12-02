# Emergency Dortmund (Roblox) – handover for new Claude sessions

German roleplay game on Roblox. Owner talks German, but **reply in English** (they asked).

## IDs
- Universe 9590202839 · Place 82852214034070 · Group 35947661
- Owner UserId 10396317047 · Co-Owner samder_nervt 3559943151
- Game Admins / roles: `src/ReplicatedStorage/Shared/Config.lua` (CoOwners, SecondCoOwners, GameAdmins, AAExtra, LockdownIds)

## Where things are
- Everything is Luau in `dortmund-rp/src`, built into a place file by `dortmund-rp/build.py` → `build/DortmundRP.rbxlx`.
- Server services: `src/ServerScriptService/Server/*Service.lua`, started from `Main.server.lua`
  (LockdownService first). Client: `src/StarterPlayer/StarterPlayerScripts/Client` (phone apps in `Phone/Apps`,
  controllers in `Controllers`, loaded by `Main.client.lua`).
- Shared rules/data: `src/ReplicatedStorage/Shared` (Config, Locale = all texts de/en, Items, Houses, Advent, Snow, PhoneOS, ...).
- Map data is generated from OpenStreetMap (`tools/osm_*.py`); the XL map (`*XL` modules) is the live one.

## Workflow (always)
1. Edit, then from `dortmund-rp/`:
   - `~/.cargo/bin/stylua src tests`
   - tests: `~/.cargo/bin/lune run tests/run.luau` (all must pass; currently 60)
   - `python3 build.py`
2. Publish (the API key is injected by the proxy; never ask for keys, passwords or cookies):
   `curl -sS -m 300 -X POST "https://apis.roblox.com/universes/v1/9590202839/places/82852214034070/versions?versionType=Published" -H "x-api-key: proxy-injected" -H "Content-Type: application/xml" --data-binary @build/DortmundRP.rbxlx`
   (retry a few times on network errors). Running servers only get it after "Restart servers" in the Creator Dashboard.
3. Commit and push to branch `ccr-1c029273-g35q0j`. No pull requests unless asked.

## Rules from the owner
- **Testing server first**: every new feature behind a switch `Config.X = "test"`, checked with `Config.On(Config.X)`.
  The testing server is a reserved server (Sandbox): DataStore/Messaging writes stay local there
  (only contacts are kept, in their own store). **Never switch a feature to `true` (release) without the owner's explicit OK.**
- Parody brand names only (Samsong, Appel, Volkswerk, BMV, REWO, ...). No real brands or logos.
- Money/XP giving is for Game Admins only. Avoid the word "Abuse" in the game.
- Lockdown (Admin app, owner + Sam only): blocks the world, the phone keeps working.

## Released (V1.1 Christmas Update, version 145, 1 Dec 2026)
Santa flight with presents (released 2 Dec). Advent (calendar, Christmas market behind the Parlament with parking, outfit, flat Christmas tree, surprise gift cars
on 24/25 Dec for tree owners – keep it a surprise, don't mention them in the game), Codes tab (codes only in
`CodeService.lua` on the server: HOHOHOO26 house, MERRYCHRISTMASV1.2026, CHRISTMAS.MUSIC2026, IMBLINDEDBYSNOW),
snow on the map + Streudienst trucks + Streusalz + stuck above 30 cm + black ice, parody phone OS (Two UI 9, youOS,
SuperOS, Androyd, Something OS, /u/OS), several houses per player (switch at the Immobilienmakler).

## Removed on purpose
Driving licence, loans, NPC traffic/pedestrians (the Streudienst trucks are the only NPCs), Ben's announcement emoji.
