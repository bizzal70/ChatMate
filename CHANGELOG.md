# ChatMate

## 0.4.2

- **Easier to find in the game's addon list:** it now sits under one heading with the other addons, Bizzal's Forever Toolkit.

## 0.4.1

- **With a controller, it says what needs a keyboard, and why.** Copying a web address or your chat takes Ctrl+C, which a controller doesn't have, so the page says so and what you can do instead. The on-screen keyboard no longer opens over a web address by itself.
- The page with errors for a bug report says the same, and that a screenshot of it helps just as much.

## 0.4.0

- **New: How to use.** One short page with pictures: web links, copying chat, chat that is still there after a /reload, and timestamps. New players see it once, the first time they open the options. Everyone can open it with **How to use** at the top of the options, or `/chatmate how`.
- The options window is solid now, so nothing shows through from behind.
- **Your controller's own button names everywhere:** PlayStation and Nintendo controllers get their own button names in ChatMate's texts.
- New file: needs a full restart of the game (not just /reload).

## 0.3.0

- **With a controller, tooltips no longer cover the window.** With room beside the window, the tooltip sits there. With no room, as on a handheld, the list stays clear and the line of button hints says **X Details**: X shows the tooltip under or over the row you're on, and keeps showing it as you move. X again puts it away. X keeps its usual job when there is nothing to show.
- **The game's "Equipped" tooltip no longer lies on top of the window** unless you hold Shift or asked for details with X.

## 0.2.0

- **With a controller, a line under the window says what each button does right now,** and changes as you move. The pictures match your controller: Cross and Circle on PlayStation, A and B on Xbox, Nintendo's own letters. They only show while the game's controller cursor is on the window.
- New file: needs a full restart of the game (not just /reload).

## 0.1.3

- **B, A, X and Y no longer stop working after you close a window by touching the screen.** Back on the controller, the closed window still held them.

## 0.1.2

- Fixed: shorter channel names now work. `[1. General - Elwynn Forest]` shows as `[1. General]`. Before, having a channel with a longer name (LocalDefense) joined kept every name long.

## 0.1.1

- First release on CurseForge, as "ChatMate Forever" (the name "ChatMate" was taken there). The addon folder and `/chatmate` are unchanged.

## 0.1.0

- **Copy chat:** `/chatmate copy` (or `/cm copy`), a key binding, or the small "Copy" button above the chat window opens the chat tab you're looking at as plain text: select it and press Ctrl+C. Next tab shows another tab.
- **Clickable web links:** web addresses in chat turn blue. Click one for a box with the address ready to copy (the game can't open a browser); Shift+click puts it in your chat box.
- **Shorter channel names:** `[1. General - Elwynn Forest]` becomes `[1. General]`. Can be turned off.
- **Timestamps:** one row sets the game's own chat timestamps: Off, 12-hour or 24-hour.
- **Chat kept across /reload and logging in:** the last 100 lines of each chat tab come back grayed at the top, above a line saying they're from before. Whispers too, unless you turn that off; Battle.net whispers never.
- Lines the game hides from addons in fights and instances are always left exactly as they are.
- With a controller: B closes ChatMate's windows, the D-pad moves between their buttons, and Y presses Select all.
