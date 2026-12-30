; Hallo Welt ueber das Terminal
PSTR    EQU $E009       ; Monitor: Text ausgeben

        ORG $0100
START   LDX #TEXT
        JSR PSTR
        SWI             ; zurueck zum Monitor

TEXT    FCB 13,10
        FCC "Hallo vom MINI-68!"
        FCB 0
