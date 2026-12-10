# Super Mario Engine - 8086 Assembly (NASM + DOSBox)

A 16-bit VGA Mode 13h platform game written in x86 real-mode assembly.

**Output:** `MARIO.COM` (single-segment COM program, `ORG 100h`).

## Team

| Member | Roll Number | Modules |
|---|---|---|
| Hamza | 25F0121 | Modules 1–6 |
| Daniyal | 25F0070 | Modules 7–11 |
| Farooq | 25F0032 | Modules 12–15 |

## Folder Structure

```text
Mario/
├── src/              NASM source files (+ nasm.exe, AFD.EXE debugger)
│   ├── main.asm      Main file (includes other .asm files)
│   └── sound.asm     Non-blocking PC-speaker sound effects
├── screenshots/      Game screenshots
├── MARIO.COM         Built executable
├── build.BAT         Builds MARIO.COM
└── RUN_DOSBOX.BAT    Runs the game in DOSBox
```

## Build

Run:

```bat
build.BAT
```

Alternatively, use:

```bat
nasm -f bin -Isrc/ src/main.asm -o MARIO.COM
```

A copy of `nasm.exe` is available in the `src/` folder.

## Run

Open DOSBox and enter:

```dos
mount c "C:\Path\To\Mario"
c:
MARIO.COM
```

Run `MARIO.COM`, not an `.ASM` file.

## Controls

| Key | Scan Code | Action |
|---|---|---|
| Left / Right Arrow | 4Bh / 4Dh | Move |
| Left Shift | 2Ah | Run |
| Space | 39h | Jump (hold for a higher jump) |
| Up / Down Arrow | 48h / 50h | Move menu highlight |
| P | 19h | Pause / Resume |
| Enter | 1Ch | Select / Continue |
| Esc | 01h | Return to title / Exit from title |

**There are no debug keys.**

## Memory Management

`MARIO.COM` uses a single 64 KB segment for code, data, and stack.

Since the 64,000-byte frame buffer cannot fit beside the program, the game allocates a second 64 KB memory segment.

- `INT 21h AH=4Ah` resizes the program's memory block.
- `INT 21h AH=48h` allocates the frame buffer segment.
- The allocated segment number is stored in `buffer_seg`.
- All drawing is performed in this buffer.
- Each frame is copied to VGA memory at `A000h` using `REP MOVSW`.
- `INT 21h AH=49h` releases the allocated segment on exit.

The level is stored in two copies:

- `orig_level_map` stores the original level.
- `work_level_map` stores the modified level during gameplay.

`ResetLevel` restores the working map using `REP MOVSW`.

## Interrupt Handling

### INT 09h - Keyboard

A custom keyboard handler:

- Reads keyboard input from port `60h`.
- Ignores the `E0` prefix, and the fake Left Shift (`E0 2A` / `E0 AA`) that some keyboards send with the grey arrow keys when NumLock is on.
- Maintains a 128-byte key-state table named `key_table`.
- Stores one-shot key edge flags.
- Sends EOI after handling the interrupt.

### INT 08h - Timer

- The PIT is reprogrammed to 24 Hz.
- The handler counts timer ticks.
- It chains to the previous BIOS handler at the original 18.2 Hz rate.
- The game loop waits for the tick counter instead of using delay loops.
- The game clock treats 24 frames as one second.

Both interrupt vectors and the PIT rate are restored on every exit path.

## Sound

`sound.asm` drives the PC speaker through PIT channel 2 (port `42h`, gate on port `61h`).

- `sound_start` programs the tone and stores its length in frames.
- `sound_update` runs once per frame from `main_loop` and switches the speaker off when the count reaches 0 (or starts a queued second tone, used by the game-over sound).
- There are no delay loops, so the game never freezes while a sound plays and sound lengths are the same on every CPU speed.
- `exit_game` calls `sound_off` so the speaker is never left on.

## Game States

The game uses a state variable and a compare chain in `main_loop`.

- **TITLE:** Main menu.
- **PLAYING:** Main gameplay.
- **PAUSED:** Game is paused.
- **DYING:** Mario's death sequence.
- **LIFE LOST:** Appears when Mario loses a life.
- **GAME OVER:** Appears when no lives remain.
- **FLAG SLIDE:** Mario slides down the flag.
- **WIN:** Level Complete screen.
- **EXIT:** Restores interrupts, returns to text mode, and exits to DOS.

### State Transitions

- Enter on START → PLAYING
- P → PAUSED
- P while paused → PLAYING
- Esc → TITLE
- Mario dies → DYING
- Lives remaining → LIFE LOST → Level Reset → PLAYING
- No lives remaining → GAME OVER
- Flag touched → FLAG SLIDE → WIN
- Enter from WIN or GAME OVER → TITLE
- Enter on EXIT or Esc from TITLE → EXIT

## Bonus Features

- Walking animation.
- Coin pop-up above question-mark blocks.
- Brick debris effect.
- TIME value blinks when it falls below 100.
- Animated question-mark blocks.
- Animated coins.
- CONTROLS option on the title screen.
- Pause menu with Resume, Restart Game, and Title Menu.
- PC-speaker sound effects for jump, coin, stomp, death and game over (non-blocking, see below).
- Level Complete bonus tally.
- Enemies are activated and removed with a 32-pixel margin around the screen.

## Deviations from the Manual

- Physics constants are tuned for 24 frames per second (see `data.asm`).
- Jumping uses reduced gravity while Space is held instead of a cut-off velocity.
- The title screen includes an additional CONTROLS option.
- The pause screen includes Resume, Restart Game, and Title Menu options. Since there is only one level, Restart Game resets score, coins and lives too, so restarting cannot be used to farm points.
- The Level Complete screen adds a time bonus calculated as remaining time multiplied by 50.
- Stack parameters are used by `AddScore`, `GetTile`, and `FillRect`.
- Other procedures still receive inputs through registers or variables.

## Known Limitations

- Only one level is available.
- No background music (only short sound effects).
- No saved high score.
- Most drawing and update procedures, such as `DrawSprite`, pass parameters through registers and variables.
- Not every procedure preserves every register.
- Jump height is not as strongly variable as in the manual. Even a short Space press produces a jump of approximately four tiles.
