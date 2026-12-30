; Lauflicht auf den LEDs - Ende mit NMI (Stop)
LEDS    EQU $8010

        ORG $0100
START   LDAA #1
LOOP    STAA LEDS
        LDX #$2000      ; Wartezeit
WAIT    DEX
        BNE WAIT
        ASLA
        BNE LOOP
        BRA START
