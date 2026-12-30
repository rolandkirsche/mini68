; Interrupt-Zaehler: jeder Druck auf IRQ zaehlt die LEDs hoch
LEDS    EQU $8010
IRQVEC  EQU $7F82       ; Sprungziel im RAM

        ORG $0100
START   CLR LEDS
        LDX #HANDLER
        STX IRQVEC
        CLI             ; Interrupts erlauben
LOOP    WAI             ; schlafen bis IRQ
        BRA LOOP

HANDLER INC LEDS
        RTI
