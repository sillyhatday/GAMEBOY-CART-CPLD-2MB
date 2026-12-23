# Multi Cart Firmware

The multicart firmware allows multiple games to be loaded onto a single cartridge with multiple save data slots. Games are selected from a menu system that launches on boot.
Multiple game files need combining into a single file before flashing. Save data can be extracted for each game if wanted. Currently 2MB flash chips are the largest supported.
The same firmware can be used as a regular MBC5 cartridge, not requiring the firmware to be changed.

<img width="480" height="432" alt="gbmulticart" src="https://github.com/user-attachments/assets/7bf52449-8892-4a85-94d9-5f1340fcf002" />

## Usage

The cart can support up to 9 separate games right now. They must be of a specific size to be used. The first 32KB of ROM space is used by the menu system.

- 3x 32KB Games
- 2x 64KB Games
- 1x 256KB Game
- 3x 512KB Games

Four of these games are assigned a save slot of 8KB. Which games are assigned a slot, is determined at the time the games are compiled into one ROM. Only four games can be compiled that require a save slot.
If more games that require a save slot are added, they will not be compiled. Any one of these games can have a save slot assigned.

In the screenshot, the games that require saving have the floppy disk icon to the right. Games that are GBC only also have the circle icon.

If wanted, a game save can be erased from the menu by holding `start` + `select`. There will then be a prompt to confirm or not with `A` or `B`.

Should you not know what game to play, press `select` and the menu will randomly highlight a game for you to play.

## Compatibility

Most games that fit in the space constraints, are earlier games for the system. Those are mostly MBC1 based games, so therefore the firmware by default supports MBC1 behavior.

Games requiring more than 512KB of ROM space will not work. Likewise for games requiring more than 8KB of save data space.

## Technical

The memory map is as follows:

| Slot | Size  | Flash address | Use |
|------|-------|---------------|-----|
| —    | 32KB  | $000000       | Menu |
| 1 – 3  | 32KB  | $008000 / $010000 / $018000 | Games |
| 4 – 5  | 64KB  | $020000 / $030000 | Games |
| 6    | 256KB | $040000       | Games |
| 7 – 9  | 512KB | $080000 / $100000 / $180000 | Games |

When a game is selected in the menu, two things happen:

- The system writes `$4B` to `$6000` enabling write to the mapper.
- After that, data is written to the mapper according to the game selected. This uses a 7 bit byte, written to `$7000`.

Using data line lines 0 to 6, each bit represents a different function when written to the mapper.

| Data Lines | Function |
| ---------- | -------- |
| 0 - 1 | Save Area |
| 2 - 5 | ROM Area |
| 6 | Save Data? |

| Save Slot | Data |
| --------- | ---- |
| 1 | b00 |
| 2 | b01 |
| 3 | b10 |
| 4 | b11 |

| Game Slot | Data |
| --------- | ---- |
| 1 | b0001 |
| 2 | b0010 |
| 3 | b0011 |
| 4 | b0100 |
| 5 | b0101 |
| 6 | b0110 |
| 7 | b0111 |
| 8 | b1000 |
| 9 | b1001 |

| Save Required? | Data |
| -------------- | ---- |
| Yes | 1 |
| No | 0 |

For a game in slot 5 that is the 2nd game to require save data, at address `$7000` is written `b1010101` or `$55`. This is then latched permanently into the the mapper from now on until the system is powered off.

As there is an enable write and the final data to latch after, this cannot be accidentally triggered by any regular game. The address spaces used for these writes are in the ROM area. Standard games never write to this area,
leaving it open for other uses. This means there is no need to change the firmware for using the cart as a normal MBC5 if wanted.
