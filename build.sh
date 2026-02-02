#!/bin/bash

# NES Hello World Build Script

echo "Building NES Hello World..."

# Check for ca65
if ! command -v ca65 &> /dev/null; then
    echo "Error: ca65 not found. Install cc65: https://cc65.github.io/"
    exit 1
fi

# Check for ld65
if ! command -v ld65 &> /dev/null; then
    echo "Error: ld65 not found. Install cc65: https://cc65.github.io/"
    exit 1
fi

# Assemble
ca65 main.asm -o main.o -t nes
if [ $? -ne 0 ]; then
    echo "Assembly failed!"
    exit 1
fi

# Link
ld65 main.o -o hello.nes -C nes.cfg
if [ $? -ne 0 ]; then
    echo "Linking failed!"
    exit 1
fi

# Clean up
rm main.o

echo "Build successful! Output: hello.nes"
echo ""
echo "To run:"
echo "  - Open hello.nes in an emulator (Mesen, FCEUX, Nestopia)"
echo "  - Press A button to toggle color pulsing"
