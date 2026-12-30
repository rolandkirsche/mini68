; Primzahlen bis 251
OUTCH   EQU $E006
CRLF    EQU $E00F

        ORG $0100
START   JSR CRLF
        LDAA #2
        STAA N
NEXT    LDAB #2         ; Teiler
TEST    CMPB N
        BEQ PRIME       ; kein Teiler gefunden
        LDAA N
MOD     SBA             ; A = A - B, wiederholt
        BHI MOD
        BEQ NOPE        ; Rest 0: teilbar
        INCB
        BRA TEST
PRIME   BSR PRDEC
        LDAA #' '
        JSR OUTCH
NOPE    INC N
        LDAA N
        CMPA #252
        BNE NEXT
        SWI

; N dezimal ausgeben
PRDEC   LDAA N
        LDAB #100
        BSR DIGIT
        LDAB #10
        BSR DIGIT
        ADDA #'0'
        JSR OUTCH
        RTS
DIGIT   PSHB
        STAB DIV
        LDAB #'0'
DG1     CMPA DIV
        BCS DG2
        SUBA DIV
        INCB
        BRA DG1
DG2     PSHA
        TBA
        JSR OUTCH
        PULA
        PULB
        RTS

N       RMB 1
DIV     RMB 1
