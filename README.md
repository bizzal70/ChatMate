# ChatMate

Chat helpers for World of Warcraft: Forever (client 1.60.x): copy chat as plain text, clickable web links, shorter channel names, timestamps, and chat that is still there after a `/reload` or logging in again. Made for PCs and handhelds alike (Legion Go, Steam Deck, ROG Ally).

## What it does

- **Copy chat:** opens the chat tab you're looking at (its last 200 lines) as plain text in a window. Select what you want and press Ctrl+C, or press **Select all** first. Colors and icons are taken out; links show as their names (`[Linen Cloth]`), web links as the address. **Next tab** shows another chat tab.
- **Clickable web links:** web addresses in chat (`http://`, `https://`, `www.`) turn blue and clickable. The game can't open a web browser, so a click opens a small box with the address selected: press Ctrl+C and paste it into your browser. Shift+click puts the address in your chat box.
- **Shorter channel names:** `[1. General - Elwynn Forest]` becomes `[1. General]`.
- **Timestamps:** a row that sets the game's own chat timestamps (the same setting as Options > Social): Off, 12-hour or 24-hour.
- **Chat kept across /reload and logging in:** the last 100 lines of each chat tab are kept for each character and shown grayed at the top next time, above a line that says `--- earlier chat above (up to 14:32) ---`. Whispers with other characters are kept too (you can turn that off); Battle.net whispers never are.

Lines the game keeps hidden from addons (in some fights and instances) are never changed, copied or kept: ChatMate leaves them exactly as the game shows them.

## Options

New here? **How to use**, at the top of the options (or `/chatmate how`), is one short page with the few things to know. It shows by itself the first time a new player opens the options.

Type `/chatmate` (or `/cm`, if no other addon has it) to open the options, use the addon's entry in the minimap's addon list, find it in the game's **Options > AddOns**, or set keys for it in Key Bindings (Copy chat, Open options).

| Setting | What it does | Default |
|---|---|---|
| Copy button by the chat window | A small "Copy" button just above the chat window's top right corner opens the copy window | On |
| Clickable web links | Web addresses in new chat lines become clickable | On |
| Channel names | Short (`[1. General]`) or Off (the game's own names) | Short |
| Timestamps | The game's own chat timestamps: Off, 12-hour or 24-hour | The game's setting |
| Keep chat after /reload and logging in | The last 100 lines of each chat tab, for this character | On |
| Keep whispers too | Whispers with other characters are kept along with the rest | On |

The options also say how much chat was kept last time. Hover a row, or move the controller's cursor onto it, for a one-line explanation.

| Command | What it does |
|---|---|
| `/chatmate` | Open the options |
| `/chatmate copy` (`/cm copy`) | This chat tab as text you can copy |
| `/chatmate help` | The commands |
| `/chatmate errors` | Lua errors ChatMate noted, for a bug report |

## Controller

With the game's controller menus on, a line under the window says what each button does right now, with pictures that match your controller (Xbox, PlayStation or Nintendo). This page uses the Xbox names: on a PlayStation controller A is Cross, B is Circle, X is Square and Y is Triangle, and on a Nintendo one A and B, and X and Y, are the other way around.

With a game controller, the **B** button closes ChatMate's windows, like their X and Escape do, and the D-pad moves between their buttons. **Y** presses **Select all** in the copy window. When a fight starts, B and Y go straight back to their usual jobs.

With a controller, tooltips keep off the window: beside it where there is room. Where there isn't, the button hints say **X Details**; X shows the tooltip under or over the row you're on, and X again puts it away.

## Known limits

- Web links and shorter channel names apply to new lines, not to chat that was already there.
- A channel's name is only shortened when the game can still tell which channel the line belongs to; otherwise the game's own name stays.
- Kept chat is read from the chat window when you log out or `/reload`. If the game closes unexpectedly (a crash), that session's chat isn't kept.

## Found a bug?

If something goes wrong, ChatMate notes the Lua error and says so in chat once. Type `/chatmate errors` to see what it noted, or `/chatmate errors copy` to open it ready to copy (Ctrl+C), then paste it into a comment on the addon's CurseForge page or an [issue on GitHub](https://github.com/bizzal70/ChatMate/issues). Read it first: it can name items or characters. `/chatmate errors clear` empties the log.

## More from this author

Other small addons for World of Warcraft: Forever, all free:

- **[Bizzal's Forever Toolkit](https://www.curseforge.com/wow/addons/bizzals-forever-toolkit)** installs all of these at once with the CurseForge app, and shows in one window which you have, what each adds to the others, and when one needs updating.
- **[MailMate Forever](https://www.curseforge.com/wow/addons/mailmate-forever)** gives you a clean mail window: take everything in a press, and send to your own characters in a press.
- **[BagMate](https://www.curseforge.com/wow/addons/bagmate)** gives you a clean bank window and clean bags: move things in a press, put materials in all at once, and see what each of your characters keeps. Gear your SecondOpinion plan wants gets its own group.
- **[GatherLog](https://www.curseforge.com/wow/addons/gatherlog)** remembers ore, herbs, fishing pools, skinning spots, chests and rares across all your characters, and guides you back to the best spots.
- **[MouseTip](https://www.curseforge.com/wow/addons/mousetip)** shows tooltips at your mouse cursor, or in a corner of the screen when you use a controller.
- **[JunkMate](https://www.curseforge.com/wow/addons/junkmate)** sells junk and repairs at vendors, makes room for loot when your bags are full, and tidies your bank.
- **[AltGlance](https://www.curseforge.com/wow/addons/altglance)** shows all your characters at a glance: level, gold, rested and where you left them, with a profession planner that says what to send to whom.
- **[SwiftQuest](https://www.curseforge.com/wow/addons/swiftquest)** accepts quests and hands them in as soon as you talk to the quest giver, without ever choosing a reward for you, and points out which reward is an upgrade.
- **[SessionRecap](https://www.curseforge.com/wow/addons/sessionrecap)** keeps a running tally of your play session: gold, experience per hour, quests, gathering and loot.
- **[MacroKit](https://www.curseforge.com/wow/addons/macrokit)** adds ready-made macros for your class and spec, for all nine classes, and never overwrites your own.
- **[ZoomPad](https://www.curseforge.com/wow/addons/zoompad)** puts big + and - buttons on screen that zoom the camera, made for handheld touchscreens like the Legion Go and Steam Deck.
- **[GamepadMacros](https://www.curseforge.com/wow/addons/gamepadmacros)** adds ready-made macros for controller players, on a PC or a handheld like the Legion Go or Steam Deck: heal yourself, use a quest item, eat and drink, save and wear gear, leave a group, emotes.
- **[FDR - Flight Data Recorder](https://www.curseforge.com/wow/addons/fdr-flight-data-recorder)** times every flight-master flight and counts your next one down to landing.
- **[AuctionMate](https://www.curseforge.com/wow/addons/auctionmate)** gives you a clean auction house window: what to price things at, shopping lists, and which of your auctions are undercut. With SecondOpinion, its Upgrades tab shows the gear for sale that your AI picked.
- **[TalentMate](https://www.curseforge.com/wow/addons/talentmate)** picks a leveling talent build for your class and the tree you want, from Forever community guides, and says which talent to take with each new point, and why.
- **[SecondOpinion](https://www.curseforge.com/wow/addons/secondopinion)** records your fights, shows what to fix first with the evidence, and writes a report your own AI (Claude, ChatGPT, any chat) can coach you from. Its plan picks your gear: first at the auction house with AuctionMate, and grouped first in your bags with BagMate.
- **[RangeShade](https://www.curseforge.com/wow/addons/rangeshade)** shades action buttons red when your target is out of range, and flashes them when they're ready again.
- **[CooldownMate](https://www.curseforge.com/wow/addons/cooldownmate)** shows only your abilities on cooldown, in one bar you can drag anywhere, with a countdown, and your missing buffs above it. It works with macros and in fights.

## Installing

Copy this folder into `World of Warcraft\_forever_\Interface\AddOns\` as `ChatMate`, restart the game, and enable ChatMate on the character select screen.

## Developing

- `tools\Link-Addon.ps1` links this folder into the game's AddOns folder, so edits are live after `/reload`.
- `python tests/run.py` runs the tests (`pip install lupa` once). They run the addon in real Lua 5.1 against a fake of the game's API.
- `tools\Publish.ps1 -Message "..."` runs the tests and pushes to GitHub. GitHub runs the tests again on every push.

## Releasing

`tools\Publish.ps1 -Message "Release x.y.z" -Tag vx.y.z` publishes and tags. The tag makes GitHub package the addon and attach the zip to a GitHub release.

To also upload to CurseForge and Wago, two things are needed once:

1. Create the project on each site, then add its ID to `ChatMate.toc`:
   `## X-Curse-Project-ID: 123456` and `## X-Wago-ID: abc123`.
2. Create an upload token on each site and add it to this repository's secrets (Settings, Secrets and variables, Actions) as `CF_API_KEY` and `WAGO_API_TOKEN`.

Before each release: raise `## Version:` in `ChatMate.toc` and add the version to `CHANGELOG.md`.

## License

MIT. See `LICENSE`.
