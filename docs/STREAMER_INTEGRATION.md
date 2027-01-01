## Streamer Integration Guide:
***
_The Streamer Integration sub-mod lets you (or your chat) call in events. Settings are found under Options > Mods > EHE Streamer Integration, the "Streamer Guide" button there shows a short version of this in-game._
***

### Triggering Events
- The numpad keys (1-9), pressed manually or sent by a stream deck / Touch Portal.
- Streamer.bot, using the file bridge.

Both can be toggled on/off in the options, use whichever you like.
***

### Numpad Keys
Assign an event to each Numpad slot in the options, then press the key in-game. Stream decks and Touch Portal can send these key presses too.  
_The game window needs to be focused for key presses to register._
***

### Streamer.bot
Toggle on "Streamer.bot file bridge" and load into a game once, this creates the folder:
```
Zomboid/mod_storage/expandedhelicopterevents_streamerintegration/
```
In Streamer.bot add a **Write To File** sub-action to whatever trigger you want (channel points, bits, chat commands, etc).
- File: `EHE_SI_input.txt` in the folder above.
- Append to file: **On**.
- Text: `event|viewer`

For example:
```
jets|%user%
```
The event can be a preset ID (`jets`, `drones`, `news_Bell206`...), `RANDOM`, or `Numpad1`-`Numpad9` to use a slot you've already assigned. The viewer is optional.  
_The game does not need to be focused for this. Leftover requests from a previous session are cleared when the game loads._
***

### Chat Replies
The mod writes the result of each request to `EHE_SI_status.txt` in the same folder:
```
SCHEDULED|event|viewer|day|hour
REJECTED|request|viewer
LAUNCHED|event|viewer
```
Add a **File/Folder Watcher** on `EHE_SI_status.txt` and use its **Changed** trigger to send the line to chat.
***

### Viewer Names
The viewer's name is used as the helicopter's callsign over the AEBS radio. With "Show who sent the event" toggled on a note will pop up over your character when the event arrives.
***

### Options

**Disable events outside of integration**  
Only events you (or chat) trigger will happen. This is the same as the sandbox option "Streamer Integration: Disable Events Outside of Integration" (off by default), toggling it in-game changes the sandbox option for that save/server. Only admins can change it in multiplayer.

**Numpad keys trigger events**  
Pretty self explanatory, toggles the numpad keys.

**Streamer.bot file bridge**  
Toggles reading requests from `EHE_SI_input.txt`.

**Show who sent the event**  
Toggles the note over your character when an event sent by a viewer arrives.

**Target key-presser only**  
Events target you, otherwise a random player is picked.

**Hours Before Events**  
How many in-game hours before events are allowed to occur. Events are still scheduled for later.

**Hours Between Events**  
How many in-game hours must pass in between events.

**Numpad 1-9**  
The event assigned to each key. `RANDOM` picks from any event.
***

### Multiplayer
Only admins, the host, or players in debug mode can trigger events.
***
