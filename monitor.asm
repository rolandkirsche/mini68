; =============================================================
;  MINIMON 1.0 - Monitor fuer den MINI-68 (MC6800)
; =============================================================
ACIAS   EQU $8000       ; ACIA Status/Steuerung
ACIAD   EQU $8001       ; ACIA Daten
LEDS    EQU $8010       ; 8 Leuchtdioden

; ---- Monitor-Variablen (oberste Seite im RAM) ----
USP     EQU $7F80       ; gesicherter Benutzer-Stack
IRQVEC  EQU $7F82       ; Sprungziel fuer IRQ
NUM     EQU $7F84       ; eingelesene Zahl
CNT     EQU $7F86       ; Anzahl Ziffern
ADDR    EQU $7F87       ; aktuelle Adresse
TEMP    EQU $7F89
LCNT    EQU $7F8A
ENDCH   EQU $7F8B       ; Zeichen, das die Eingabe beendet
XSAVE   EQU $7F8C
CKSUM   EQU $7F8E
MONSTK  EQU $7F7F       ; Stack des Monitors
USRTOP  EQU $7EFF       ; Stack fuer Programme

        ORG $E000
; ---- Sprungtabelle fuer eigene Programme ----
        JMP RESET       ; E000
        JMP INCH        ; E003  Zeichen nach A lesen
        JMP OUTCH       ; E006  Zeichen aus A ausgeben
        JMP PSTR        ; E009  Text ab X bis $00
        JMP OUTHEX      ; E00C  A als zwei Hexziffern
        JMP CRLF        ; E00F
        JMP WARM        ; E012  zurueck zum Monitor

RESET   LDS #MONSTK
        LDAA #$03       ; ACIA zuruecksetzen
        STAA ACIAS
        LDAA #$15       ; 8N1, Takt/16
        STAA ACIAS
        CLR LEDS
        LDX #IRQRET
        STX IRQVEC
        CLR ADDR
        CLR ADDR+1
        LDX #$0100
        STX NUM
        JSR MKFRAME
        LDX #BANNER
        JSR PSTR

WARM    LDS #MONSTK
PROMPT  JSR CRLF
        LDAA #'>'
        JSR OUTCH
PR1     JSR INCH
        CMPA #$60
        BLS PR2
        SUBA #$20       ; Grossbuchstaben
PR2     CMPA #13
        BEQ PROMPT
        CMPA #' '
        BLS PR1
        JSR OUTCH
        PSHA
        JSR SPACE
        PULA
        CMPA #'D'
        BNE C1
        JMP DUMP
C1      CMPA #'M'
        BNE C2
        JMP MODIFY
C2      CMPA #'G'
        BNE C3
        JMP GO
C3      CMPA #'R'
        BNE C4
        JMP REGS
C4      CMPA #'F'
        BNE C5
        JMP FILL
C5      CMPA #'L'
        BNE C6
        JMP LOAD
C6      CMPA #'B'
        BNE C7
        JMP $C000       ; MINI-BASIC
C7      CMPA #'H'
        BEQ HELP
        CMPA #'?'
        BEQ HELP
        LDX #WHAT
        JSR PSTR
        JMP PROMPT
HELP    LDX #HLPTXT
        JSR PSTR
        JMP PROMPT

; ---- D [adr] : 64 Bytes anzeigen ----
DUMP    JSR GETHEX
        TST CNT
        BEQ DU0
        LDX NUM
        STX ADDR
DU0     LDAA #4
        STAA LCNT
DULINE  JSR CRLF
        JSR PADDR
        LDAB #16
        LDX ADDR
DUBYTE  LDAA 0,X
        JSR OUTHEX
        JSR SPACE
        INX
        DECB
        BNE DUBYTE
        LDAB #16
        LDX ADDR
DUCHR   LDAA 0,X
        CMPA #$20
        BCS DUDOT
        CMPA #$7E
        BLS DUOK
DUDOT   LDAA #'.'
DUOK    JSR OUTCH
        INX
        DECB
        BNE DUCHR
        STX ADDR
        DEC LCNT
        BNE DULINE
        JMP PROMPT

; ---- M adr : Speicher ansehen und aendern ----
MODIFY  JSR GETHEX
        TST CNT
        BEQ MOEND
        LDX NUM
        STX ADDR
MOLOOP  JSR CRLF
        JSR PADDR
        LDX ADDR
        LDAA 0,X
        JSR OUTHEX
        JSR SPACE
        JSR GETHEX
        TST CNT
        BEQ MOSKIP
        LDAA NUM+1
        LDX ADDR
        STAA 0,X
MOSKIP  LDAA ENDCH
        CMPA #'.'
        BEQ MOEND
        LDX ADDR
        INX
        STX ADDR
        BRA MOLOOP
MOEND   JMP PROMPT

; ---- F von bis wert : Speicher fuellen ----
FILL    JSR GETHEX
        LDX NUM
        STX ADDR
        JSR GETHEX
        LDX NUM
        STX XSAVE
        JSR GETHEX
        LDAA NUM+1
        LDX ADDR
FI1     STAA 0,X
        CPX XSAVE
        BEQ FI2
        INX
        BRA FI1
FI2     JMP PROMPT

; ---- G [adr] : Programm starten ----
GO      JSR GETHEX
        TST CNT
        BEQ GOCONT
        JSR MKFRAME     ; neuer Start mit frischem Stack
GOCONT  LDS USP
        RTI

; Registerrahmen fuer RTI bauen, PC = NUM.
; Ein RTS des Programms fuehrt zurueck zu WARM.
MKFRAME LDX #WARM
        STX USRTOP-1
        LDX NUM
        STX USRTOP-3    ; PC
        CLR USRTOP-5    ; X
        CLR USRTOP-4
        CLR USRTOP-6    ; A
        CLR USRTOP-7    ; B
        LDAA #$C0
        STAA USRTOP-8   ; CC
        LDX #USRTOP-9
        STX USP
        RTS

; ---- SWI und NMI: Register sichern und zeigen ----
BREAK   STS USP
        LDS #MONSTK
        LDX #BRKTXT
        JSR PSTR
        BRA SHOW
REGS    JSR CRLF
SHOW    LDX #T_PC
        JSR PSTR
        LDX USP
        LDAA 6,X
        JSR OUTHEX
        LDX USP
        LDAA 7,X
        JSR OUTHEX
        LDX #T_A
        JSR PSTR
        LDX USP
        LDAA 3,X
        JSR OUTHEX
        LDX #T_B
        JSR PSTR
        LDX USP
        LDAA 2,X
        JSR OUTHEX
        LDX #T_X
        JSR PSTR
        LDX USP
        LDAA 4,X
        JSR OUTHEX
        LDX USP
        LDAA 5,X
        JSR OUTHEX
        LDX #T_CC
        JSR PSTR
        LDX USP
        LDAA 1,X
        JSR OUTHEX
        LDX #T_SP
        JSR PSTR
        LDAA USP        ; SP vor der Unterbrechung = USP+7
        LDAB USP+1
        ADDB #7
        ADCA #0
        JSR OUTHEX
        TBA
        JSR OUTHEX
        JMP PROMPT

; ---- L : S-Records laden ----
LOAD    LDX #LDTXT
        JSR PSTR
LD1     JSR INCH
        CMPA #27        ; ESC bricht ab
        BEQ LDEND
        CMPA #'S'
        BNE LD1
        JSR INCH
        CMPA #'9'
        BEQ LD9
        CMPA #'1'
        BNE LD1
        CLR CKSUM
        JSR BYTE
        SUBA #3
        STAA LCNT       ; Anzahl Datenbytes
        JSR BYTE
        STAA ADDR
        JSR BYTE
        STAA ADDR+1
LD2     TST LCNT
        BEQ LD3
        JSR BYTE
        LDX ADDR
        STAA 0,X
        INX
        STX ADDR
        DEC LCNT
        BRA LD2
LD3     JSR BYTE        ; Pruefsumme
        LDAA CKSUM
        CMPA #$FF
        BEQ LD1
        LDX #BADSUM
        JSR PSTR
        JMP PROMPT
LD9     JSR INCH        ; Rest der S9-Zeile verwerfen
        CMPA #13
        BNE LD9
LDEND   LDX #OKTXT
        JSR PSTR
        JMP PROMPT

; zwei Hexzeichen -> A, Pruefsumme mitfuehren
BYTE    JSR INCH
        BSR NIBBLE
        ASLA
        ASLA
        ASLA
        ASLA
        STAA TEMP
        JSR INCH
        BSR NIBBLE
        ORAA TEMP
        TAB
        ADDB CKSUM
        STAB CKSUM
        RTS
NIBBLE  SUBA #'0'
        CMPA #9
        BLS NIB1
        SUBA #7
NIB1    ANDA #$0F
        RTS

; ---- Hexzahl lesen: Ergebnis NUM, CNT, ENDCH ----
GETHEX  CLR NUM
        CLR NUM+1
        CLR CNT
GH1     JSR INCH
        STAA ENDCH
        CMPA #13
        BEQ GHEND
        CMPA #'.'
        BEQ GHEND
        CMPA #' '
        BNE GH2
        TST CNT
        BEQ GH1
        BRA GHSP
GH2     CMPA #8
        BEQ GHBS
        CMPA #127
        BEQ GHBS
        TAB             ; Zeichen fuer das Echo merken
        CMPA #$60
        BLS GH3
        SUBA #$20
GH3     SUBA #'0'
        BCS GH1
        CMPA #9
        BLS GH4
        SUBA #7
        CMPA #10
        BCS GH1
        CMPA #15
        BHI GH1
GH4     PSHA
        TBA
        JSR OUTCH
        LDAB #4
GH5     ASL NUM+1
        ROL NUM
        DECB
        BNE GH5
        PULA
        ORAA NUM+1
        STAA NUM+1
        INC CNT
        BRA GH1
GHBS    TST CNT
        BEQ GH1
        DEC CNT
        LDAB #4
GHB1    LSR NUM
        ROR NUM+1
        DECB
        BNE GHB1
        LDAA #8
        JSR OUTCH
        JSR SPACE
        LDAA #8
        JSR OUTCH
        BRA GH1
GHSP    JSR SPACE
GHEND   RTS

; ---- Ein-/Ausgabe (A, B, X bleiben erhalten) ----
INCH    LDAA ACIAS
        ASRA            ; Bit 0 = Zeichen da
        BCC INCH
        LDAA ACIAD
        ANDA #$7F
        RTS

OUTCH   PSHB
OU1     LDAB ACIAS
        BITB #$02       ; Sender frei?
        BEQ OU1
        STAA ACIAD
        PULB
        RTS

PSTR    LDAA 0,X
        BEQ PS1
        BSR OUTCH
        INX
        BRA PSTR
PS1     RTS

OUTHEX  PSHA
        PSHA
        LSRA
        LSRA
        LSRA
        LSRA
        BSR OUTNIB
        PULA
        ANDA #$0F
        BSR OUTNIB
        PULA
        RTS
OUTNIB  ADDA #'0'
        CMPA #'9'
        BLS OUTCH
        ADDA #7
        BRA OUTCH

SPACE   PSHA
        LDAA #' '
        BSR OUTCH
        PULA
        RTS

CRLF    PSHA
        LDAA #13
        BSR OUTCH
        LDAA #10
        BSR OUTCH
        PULA
        RTS

PADDR   LDAA ADDR
        BSR OUTHEX
        LDAA ADDR+1
        BSR OUTHEX
        LDAA #':'
        JSR OUTCH
        BRA SPACE

; ---- Unterbrechungen ----
IRQ     LDX IRQVEC
        JMP 0,X
IRQRET  RTI

; ---- Texte ----
BANNER  FCB 13,10
        FCC "MINI-68  -  MC6800, 32K RAM"
        FCB 13,10
        FCC "MINIMON 1.0   (H = Hilfe, B = BASIC)"
        FCB 13,10,0
HLPTXT  FCB 13,10
        FCC "D adr          Speicher anzeigen"
        FCB 13,10
        FCC "M adr          aendern (. = Ende)"
        FCB 13,10
        FCC "F von bis wert fuellen"
        FCB 13,10
        FCC "G [adr]        starten / weiter"
        FCB 13,10
        FCC "R              Register"
        FCB 13,10
        FCC "L              S-Records laden"
        FCB 13,10
        FCC "B              BASIC"
        FCB 0
WHAT    FCC "?"
        FCB 0
BRKTXT  FCB 13,10
        FCC "* STOP *"
        FCB 13,10,0
T_PC    FCC "PC="
        FCB 0
T_A     FCC " A="
        FCB 0
T_B     FCC " B="
        FCB 0
T_X     FCC " X="
        FCB 0
T_CC    FCC " CC="
        FCB 0
T_SP    FCC " SP="
        FCB 0
LDTXT   FCC "S-Records senden (ESC = Abbruch) "
        FCB 0
BADSUM  FCB 13,10
        FCC "Pruefsummenfehler"
        FCB 0
OKTXT   FCC "OK"
        FCB 0

; ---- Vektoren ----
        ORG $FFF8
        FDB IRQ         ; IRQ
        FDB BREAK       ; SWI
        FDB BREAK       ; NMI
        FDB RESET       ; RESET
