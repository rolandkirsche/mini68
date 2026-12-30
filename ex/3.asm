; Schalter auf die LEDs kopieren
LEDS    EQU $8010
SWITCH  EQU $8011

        ORG $0100
START   LDAA SWITCH
        STAA LEDS
        BRA START
