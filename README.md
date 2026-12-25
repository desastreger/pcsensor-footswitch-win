# pcsensor-footswitch-win

Zero-dependency Windows PowerShell utility to read and flash the onboard key mappings of **PCsensor / iKKEGOL USB FootSwitch** pedals (`VID_3553&PID_B001` and compatible 8-byte HID pedals) — no vendor bloatware or compilation required.

Changes are written directly to the pedal's internal flash memory, so they persist across reboots and other computers without any background app running.

> **Using a Logitech / Blue Yeti X microphone?**
> Pair this with **[yeti-x-ptt](https://github.com/desastreger/yeti-x-ptt)** to automatically unmute the Yeti X hardware preamp & LED ring (red ↔ green) while your foot pedal is held down.

---

## Quick Start

### 1. Edit `config.json`

Set the key (and optional modifiers) you want flashed to each switch slot:

```json
{
  "vid": "3553",
  "pid": "b001",
  "switches": {
    "switch1": { "key": "KP_Multiply", "modifiers": [] },
    "switch2": { "key": "KP_Multiply", "modifiers": [] },
    "switch3": { "key": "KP_Multiply", "modifiers": [] }
  }
}
```

> **Single-pedal tip:** Most single-pedal PCsensor units reuse the 3-pedal PCB (usually wired to switch 1 or switch 2). Setting all three slots to the same key guarantees your single pedal works regardless of which pin it's soldered to.

### 2. Apply or read mappings

```powershell
# Read current onboard mappings
.\Set-PedalKey.ps1 -Read

# Flash mappings from config.json (and verify read-back)
.\Set-PedalKey.ps1

# Quick one-off override for all 3 slots
.\Set-PedalKey.ps1 -Key KP_Multiply
.\Set-PedalKey.ps1 -Key F13
.\Set-PedalKey.ps1 -Key m -Modifiers l_ctrl, l_shift
```

### 3. Test hold/release behavior

```powershell
.\Test-PedalListener.ps1
```

---

## Choosing a Good Push-to-Talk Key

- **Avoid bare modifier keys** (`Shift`, `Ctrl`, `Alt`) — holding or tapping them can trigger Windows Sticky Keys / Filter Keys.
- **`KP_Multiply` (Numpad `*`, recommended for games):** Non-shifted single key, never triggers Sticky Keys, and is recognized by virtually every game (including Overwatch, which ignores `F13`–`F24`).
- **`F13`–`F24` (recommended for Discord/OBS):** Produces no character in text boxes and works cleanly in Discord, OBS, TeamSpeak, and Steam, though some games don't recognize `F13+`.
- **`Pause` / `ScrollLock`:** Non-typing keys that many games accept.

---

## Supported Keys & Modifiers

- **Letters & Digits:** `a`–`z`, `0`–`9`
- **Function Keys:** `F1`–`F24`
- **Numpad:** `KP_0`–`KP_9`, `KP_Divide`, `KP_Multiply`, `KP_Subtract`, `KP_Add`, `KP_Enter`, `KP_Decimal`
- **Navigation / Special:** `Enter`, `Esc`, `Backspace`, `Tab`, `Space`, `CapsLock`, `PrintScreen`, `ScrollLock`, `Pause`, `Insert`, `Home`, `PageUp`, `Delete`, `End`, `PageDown`, `Up`, `Down`, `Left`, `Right`, `NumLock`, `Minus`, `Equal`, `LeftBracket`, `RightBracket`, `Backslash`, `Semicolon`, `Quote`, `Grave`, `Comma`, `Period`, `Slash`
- **Modifiers:** `l_ctrl`, `l_shift`, `l_alt`, `l_win`, `r_ctrl`, `r_shift`, `r_alt`, `r_win`

---

## Companion Repository

- **[desastreger/yeti-x-ptt](https://github.com/desastreger/yeti-x-ptt)** — Control the Logitech / Blue Yeti X hardware mute + LED ring over HID++ 2.0 and sync it to your push-to-talk key or USB foot pedal.

## Acknowledgments

- HID protocol based on [rgerganov/footswitch](https://github.com/rgerganov/footswitch).

## License

MIT
