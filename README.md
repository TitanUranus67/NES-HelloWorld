# NES Hello World

A simple NES assembly program that displays "HELLO WORLD" in white text.

## Features

- **Default State**: White text on black background
- **Press A Button**: Text pulses through different colors (rainbow effect)
- **Press A Again**: Returns to solid white

## Requirements

- [cc65](https://cc65.github.io/) (ca65 assembler and ld65 linker)
- NES emulator (Mesen, FCEUX, Nestopia, etc.)

## Building

```bash
./build.sh
```

Or manually:
```bash
ca65 main.asm -o main.o -t nes
ld65 main.o -o hello.nes -C nes.cfg
```

## Running

Open `hello.nes` in your favorite NES emulator.

## Controls

- **A Button**: Toggle color pulsing on/off

## Technical Details

- Mapper: NROM (0)
- PRG-ROM: 16KB
- CHR-ROM: 8KB
- Uses standard NES controller polling
- Updates palette during VBlank to avoid visual artifacts
