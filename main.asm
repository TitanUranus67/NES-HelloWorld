; NES Hello World - White text that pulses colors when A is pressed
; Assemble with: ca65 main.asm -o main.o -t nes && ld65 main.o -o hello.nes -C nes.cfg

; iNES Header
.segment "HEADER"
    .byte "NES", $1A     ; NES signature
    .byte $01             ; 16KB PRG-ROM
    .byte $01             ; 8KB CHR-ROM
    .byte $01             ; Vertical mirroring, no SRAM
    .byte $00             ; Mapper 0 (NROM)
    .byte $00, $00, $00, $00, $00, $00, $00, $00

; Vectors
.segment "VECTORS"
    .word nmi_handler
    .word reset_handler
    .word irq_handler

; Zero-page variables
.segment "ZEROPAGE"
    nmi_ready:      .res 1
    frame_count:    .res 1
    pulse_active:   .res 1
    pulse_color:    .res 1
    button_state:   .res 1
    button_prev:    .res 1

; Code
.segment "CODE"

; Constants
PPU_CTRL    = $2000
PPU_MASK    = $2001
PPU_STATUS  = $2002
PPU_SCROLL  = $2005
PPU_ADDR    = $2006
PPU_DATA    = $2007
OAM_ADDR    = $2003
OAM_DMA     = $4014
CONTROLLER1 = $4016

; Palette colors
WHITE       = $30

reset_handler:
    SEI                 ; Disable interrupts
    CLD                 ; Clear decimal mode
    LDX #$00
    STX PPU_CTRL        ; Disable NMI
    STX PPU_MASK        ; Disable rendering
    STX $4015           ; Disable APU
    DEX                 ; X = $FF
    TXS                 ; Initialize stack pointer
    
    ; Wait for PPU warmup (2 frames)
    BIT PPU_STATUS
wait_vblank1:
    BIT PPU_STATUS
    BPL wait_vblank1
wait_vblank2:
    BIT PPU_STATUS
    BPL wait_vblank2
    
    ; Clear RAM
    LDA #$00
    TAX
clear_ram:
    STA $0000, x
    STA $0100, x
    STA $0200, x
    STA $0300, x
    STA $0400, x
    STA $0500, x
    STA $0600, x
    STA $0700, x
    INX
    BNE clear_ram
    
    ; Load palette
    LDA PPU_STATUS
    LDA #$3F
    STA PPU_ADDR
    LDA #$00
    STA PPU_ADDR
    
    ; Background palette 0
    LDA #$0F            ; Black (universal background)
    STA PPU_DATA
    LDA #WHITE          ; White
    STA PPU_DATA
    LDA #$00
    STA PPU_DATA
    STA PPU_DATA
    
    ; Clear remaining palettes
    LDX #$1C            ; 28 more bytes
    LDA #$0F
clear_palette:
    STA PPU_DATA
    DEX
    BNE clear_palette
    
    ; Clear nametable $2000
    LDA PPU_STATUS
    LDA #$20
    STA PPU_ADDR
    LDA #$00
    STA PPU_ADDR
    
    LDX #$08            ; 8 pages = 2048 bytes
    LDY #$00
    LDA #$20            ; Space (tile $20, but we'll use font tiles starting at $00)
    
    ; Actually clear with tile $00 (space in our font)
    LDA #$00
clear_nt:
    STA PPU_DATA
    INY
    BNE clear_nt
    DEX
    BNE clear_nt
    
    ; Write "HELLO WORLD" to nametable centered on screen
    ; Screen is 32x30 tiles, text is 11 chars
    ; Horizontal center: (32-11)/2 = 10, Vertical center: row 14
    ; Address = $2000 + (14*32) + 10 = $21CA
    LDA PPU_STATUS
    LDA #$21
    STA PPU_ADDR
    LDA #$CA            ; Row 14, column 10 (centered)
    STA PPU_ADDR
    
    ; Write each character
    LDX #$00
write_text:
    LDA hello_text, x
    BEQ text_done
    CMP #$20            ; Check if space
    BNE convert_char
    LDA #$00            ; Space = tile $00
    JMP write_char
convert_char:
    SEC
    SBC #$41            ; Convert ASCII 'A' (=$41) to tile $01, 'B' to $02, etc.
    CLC
    ADC #$01            ; Add 1 because tile $00 is space
write_char:
    STA PPU_DATA
    INX
    JMP write_text
    
text_done:
    ; Set background palette to use palette 0 for all tiles
    ; Write attribute table at $23C0-$23FF
    LDA PPU_STATUS
    LDA #$23
    STA PPU_ADDR
    LDA #$C0
    STA PPU_ADDR
    
    LDX #$40            ; 64 bytes of attributes
    LDA #$00            ; All use palette 0
clear_attr:
    STA PPU_DATA
    DEX
    BNE clear_attr
    
    ; Reset scroll
    LDA PPU_STATUS
    LDA #$00
    STA PPU_SCROLL
    STA PPU_SCROLL
    STA PPU_ADDR
    STA PPU_ADDR
    
    ; Enable rendering and NMI
    LDA #%10000000      ; Enable NMI, use first nametable ($2000)
    STA PPU_CTRL
    LDA #%00011110      ; Enable background (no sprites)
    STA PPU_MASK
    
main_loop:
    LDA nmi_ready
    BEQ main_loop
    LDA #$00
    STA nmi_ready
    
    ; Read controller
    JSR read_controller
    
    ; Check for A button press (not hold)
    LDA button_state
    AND #$80            ; A button is in bit 7 after controller read
    BEQ check_release
    
    LDA button_prev
    AND #$80
    BNE check_release   ; Already pressed last frame
    
    ; Toggle pulse mode
    LDA pulse_active
    EOR #$01
    STA pulse_active
    
    ; If turning off pulse, reset to white
    CMP #$00
    BNE check_release
    LDA #WHITE
    STA pulse_color
    JSR update_palette
    
check_release:
    LDA button_state
    STA button_prev
    
    ; Update pulse animation if active
    LDA pulse_active
    BEQ main_loop
    
    ; Increment frame counter
    INC frame_count
    LDA frame_count
    AND #$07            ; Every 8 frames
    BNE main_loop
    
    ; Cycle through colors
    INC pulse_color
    LDA pulse_color
    AND #$0F            ; Keep in valid color range
    ORA #$10            ; Ensure it's light (add $10)
    CMP #$1D            ; Skip black-ish colors
    BCC color_ok
    CMP #$20
    BCS color_ok
    LDA #$20
    
color_ok:
    STA pulse_color
    JSR update_palette
    
    JMP main_loop

update_palette:
    ; Wait for VBlank or forced blank
    LDA PPU_STATUS
    
    LDA #$3F
    STA PPU_ADDR
    LDA #$01            ; Color 1 of palette 0
    STA PPU_ADDR
    LDA pulse_color
    STA PPU_DATA
    
    ; Reset address
    LDA PPU_STATUS
    LDA #$00
    STA PPU_ADDR
    STA PPU_ADDR
    RTS

read_controller:
    ; Strobe controller
    LDA #$01
    STA CONTROLLER1
    LDA #$00
    STA CONTROLLER1
    
    LDX #$08
    LDA #$00
    STA button_state
    
read_loop:
    LDA CONTROLLER1
    LSR A
    ROL button_state
    DEX
    BNE read_loop
    RTS

nmi_handler:
    PHA
    TXA
    PHA
    TYA
    PHA
    
    LDA #$01
    STA nmi_ready
    
    PLA
    TAY
    PLA
    TAX
    PLA
    RTI

irq_handler:
    RTI

hello_text:
    .byte "HELLO WORLD", $00

; CHR-ROM Pattern Tables - Font at tiles $00-$1F
.segment "CHARS"

; Space ($00) - Empty
.byte $00, $00, $00, $00, $00, $00, $00, $00
.byte $00, $00, $00, $00, $00, $00, $00, $00

; A ($01)
.byte $18, $3C, $66, $7E, $66, $66, $66, $66
.byte $00, $00, $00, $00, $00, $00, $00, $00

; B ($02)
.byte $7C, $66, $66, $7C, $66, $66, $66, $7C
.byte $00, $00, $00, $00, $00, $00, $00, $00

; C ($03)
.byte $3C, $66, $60, $60, $60, $60, $66, $3C
.byte $00, $00, $00, $00, $00, $00, $00, $00

; D ($04)
.byte $78, $6C, $66, $66, $66, $66, $6C, $78
.byte $00, $00, $00, $00, $00, $00, $00, $00

; E ($05)
.byte $7E, $60, $60, $78, $60, $60, $60, $7E
.byte $00, $00, $00, $00, $00, $00, $00, $00

; F ($06)
.byte $7E, $60, $60, $78, $60, $60, $60, $60
.byte $00, $00, $00, $00, $00, $00, $00, $00

; G ($07)
.byte $3C, $66, $60, $60, $6E, $66, $66, $3C
.byte $00, $00, $00, $00, $00, $00, $00, $00

; H ($08)
.byte $66, $66, $66, $7E, $66, $66, $66, $66
.byte $00, $00, $00, $00, $00, $00, $00, $00

; I ($09)
.byte $3C, $18, $18, $18, $18, $18, $18, $3C
.byte $00, $00, $00, $00, $00, $00, $00, $00

; J ($0A)
.byte $3E, $0C, $0C, $0C, $0C, $6C, $6C, $38
.byte $00, $00, $00, $00, $00, $00, $00, $00

; K ($0B)
.byte $66, $6C, $78, $70, $78, $6C, $66, $66
.byte $00, $00, $00, $00, $00, $00, $00, $00

; L ($0C)
.byte $60, $60, $60, $60, $60, $60, $60, $7E
.byte $00, $00, $00, $00, $00, $00, $00, $00

; M ($0D)
.byte $66, $7E, $7E, $6A, $66, $66, $66, $66
.byte $00, $00, $00, $00, $00, $00, $00, $00

; N ($0E)
.byte $66, $66, $76, $7E, $7E, $6E, $66, $66
.byte $00, $00, $00, $00, $00, $00, $00, $00

; O ($0F)
.byte $3C, $66, $66, $66, $66, $66, $66, $3C
.byte $00, $00, $00, $00, $00, $00, $00, $00

; P ($10)
.byte $7C, $66, $66, $7C, $60, $60, $60, $60
.byte $00, $00, $00, $00, $00, $00, $00, $00

; Q ($11)
.byte $3C, $66, $66, $66, $66, $6A, $6C, $36
.byte $00, $00, $00, $00, $00, $00, $00, $00

; R ($12)
.byte $7C, $66, $66, $7C, $78, $6C, $66, $66
.byte $00, $00, $00, $00, $00, $00, $00, $00

; S ($13)
.byte $3C, $66, $60, $3C, $06, $06, $66, $3C
.byte $00, $00, $00, $00, $00, $00, $00, $00

; T ($14)
.byte $7E, $18, $18, $18, $18, $18, $18, $18
.byte $00, $00, $00, $00, $00, $00, $00, $00

; U ($15)
.byte $66, $66, $66, $66, $66, $66, $66, $3C
.byte $00, $00, $00, $00, $00, $00, $00, $00

; V ($16)
.byte $66, $66, $66, $66, $66, $66, $3C, $18
.byte $00, $00, $00, $00, $00, $00, $00, $00

; W ($17)
.byte $66, $66, $66, $6A, $6A, $7E, $76, $66
.byte $00, $00, $00, $00, $00, $00, $00, $00

; X ($18)
.byte $66, $66, $3C, $18, $18, $3C, $66, $66
.byte $00, $00, $00, $00, $00, $00, $00, $00

; Y ($19)
.byte $66, $66, $3C, $18, $18, $18, $18, $18
.byte $00, $00, $00, $00, $00, $00, $00, $00

; Z ($1A)
.byte $7E, $06, $0C, $18, $30, $60, $60, $7E
.byte $00, $00, $00, $00, $00, $00, $00, $00

; Pad remaining CHR-ROM to 8KB (8192 - 432 = 7760 bytes)
.res 7760, $00
