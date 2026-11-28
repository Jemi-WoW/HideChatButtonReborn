# HideChatButtonReborn

Lightweight chat toggle button for World of Warcraft Classic Era, World of Warcraft: Forever and Retail (Midnight).

## Supported clients

| Client | Interface | TOC |
|---|---|---|
| Classic Era 1.15.9 | 11509 | `HideChatButtonReborn_Vanilla.toc` |
| WoW Forever 1.60.1 | 16001 | `HideChatButtonReborn_Camelot.toc` |
| Retail 12.1.5 / 12.1.7 | 120100, 120105, 120107 | `HideChatButtonReborn_Mainline.toc` |
| fallback | 11509, 16001, 120100, 120105, 120107 | `HideChatButtonReborn.toc` |

## Features

- One button toggles all chat frames, tabs, the dock and the chat side buttons.
- Activity indicator on the button while chat is hidden, colour-coded per channel.
- Toast popups for missed messages, per channel, with class-coloured sender names.
- Right-click the button for the missed message list.
- Drag anchor, size and opacity sliders, bottom-left / bottom-right presets.
- Works with [Chattynator](https://www.curseforge.com/wow/addons/chattynator)

## Forever beta notes

- **Settings do not persist between launches.** The beta client writes SavedVariables on logout but never reads them back, so the addon starts from defaults every session. This is a client bug, not an addon bug.
- Battleground chat toasts are hidden on Forever: the Retail client has no `CHAT_MSG_BATTLEGROUND` events, instance chat covers battlegrounds instead.
- `ReloadUI()` is protected on the beta. Type `/reload` instead.

## Retail (Midnight) notes

- Inside instances, Blizzard hands chat messages to addons as secret values that cannot be read. The button indicator, missed-message count and toasts still work, but a toast shows the channel name and `(hidden in instance)` instead of the sender and text.
- Battleground chat toasts are hidden, same as on Forever.
- Streamer Mode (12.1.7+): when group or whisper message masking is on, those toasts show `(masked)` instead of the text, matching Blizzard's chat.
- Pressing Enter, Reply or Whisper while chat is hidden opens chat through Blizzard's own code; the addon only notices the input box gained focus and unhides, it never calls chat functions itself.

## Edit Mode

All clients ship Edit Mode. While the Edit Mode window is open the chat frames are restored so they can be moved, and hidden again when it closes.
