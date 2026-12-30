; =============================================================
;  MINI-BASIC 1.0 fuer den MINI-68 (MC6800), ROM ab $C000
;  Ganzzahlen -32768..32767, Variablen A-Z
; =============================================================
ACIAS   EQU $8000
ACIAD   EQU $8001
MOUT    EQU $E006       ; Monitor: Zeichen ausgeben
MWARM   EQU $E012       ; Monitor: Warmstart
PROG    EQU $1000       ; Programmspeicher
LIMIT   EQU $7000
STACK   EQU $7EFF

; ---- Zeropage ----
TXT     EQU $00         ; Zeiger in den Quelltext
CURLN   EQU $02         ; aktuelle Zeile (0 = Direktmodus)
PEND    EQU $04         ; Programmende
LNUM    EQU $06
T1      EQU $08
T2      EQU $0A
RM      EQU $0C
SIGN    EQU $0E
CNT     EQU $0F
VARS    EQU $10         ; 26 x 2 Byte bis $43
SRC     EQU $44
DST     EQU $46
XT      EQU $48
FSP     EQU $4A         ; FOR-Stapel
GSP     EQU $4C         ; GOSUB-Stapel
SEED    EQU $4E
MAGIC   EQU $50
COL     EQU $52
BUFP    EQU $53
BUFS    EQU $55         ; Puffergrenze
QUOTE   EQU $57
FVAR    EQU $58         ; Adresse der Laufvariablen
NLEN    EQU $5A
SAVT    EQU $5C
KHEAD   EQU $5E         ; Tastaturpuffer (Vorauseingabe)
KTAIL   EQU $5F
KPTR    EQU $60         ; 2 Byte, High-Byte fest $0D
LBUF    EQU $80         ; Eingabezeile
LBEND   EQU $DF
IBUF    EQU $E0         ; INPUT-Puffer
IBEND   EQU $FE
FSTK    EQU $0E00       ; 16 FOR-Eintraege zu 9 Byte
FEND    EQU $0E90
GSTK    EQU $0F00       ; 32 GOSUB-Eintraege zu 4 Byte
GEND    EQU $0F80

        ORG $C000
        LDS #STACK
        CLR KHEAD
        CLR KTAIL
        LDAA #$0D
        STAA KPTR
        LDX MAGIC
        CPX #$B451
        BNE COLD
        LDX #BANNER
        JSR PSTR
        JMP READY
COLD    LDX #$B451
        STX MAGIC
        LDX #$2B7D
        STX SEED
        JSR CLRPRG
        LDX #BANNER
        JSR PSTR

READY   LDS #STACK
        JSR STKINI
        TST COL
        BEQ RD0
        JSR CRLF
RD0     LDX #OKTXT
        JSR PSTR
MAIN    LDS #STACK
        CLR CURLN
        CLR CURLN+1
        LDX #LBUF
        STX TXT
        LDAA #LBEND
        STAA BUFS+1
        JSR RDLINE
        JSR SKIPSP
        CMPA #0
        BEQ MAIN
        JSR ISDIG
        BCS DIRECT
        JMP EDIT
DIRECT  JMP EXEC

CLRPRG  LDX #PROG
        STX PEND
CLRVAR  LDX #VARS
        LDAB #52
CV1     CLR 0,X
        INX
        DECB
        BNE CV1
STKINI  LDX #FSTK
        STX FSP
        LDX #GSTK
        STX GSP
        RTS

; ---- Zeile eingeben: TXT zeigt auf den Puffer ----
RDLINE  LDX TXT
        STX BUFP
        CLR QUOTE
RL1     JSR GETC
        CMPA #13
        BEQ RLEND
        CMPA #8
        BEQ RLBS
        CMPA #127
        BEQ RLBS
        CMPA #27
        BEQ RLESC
        CMPA #3
        BEQ RLESC
        CMPA #32
        BCS RL1
        CMPA #'"
        BNE RL2
        COM QUOTE
RL2     TST QUOTE
        BNE RL3
        CMPA #'a
        BCS RL3
        CMPA #'z
        BHI RL3
        SUBA #$20
RL3     LDAB BUFP+1
        CMPB BUFS+1
        BEQ RL1         ; Zeile voll
        LDX BUFP
        STAA 0,X
        INX
        STX BUFP
        JSR PUTC
        BRA RL1
RLBS    LDX BUFP
        CPX TXT
        BEQ RL1
        DEX
        STX BUFP
        LDAA 0,X
        CMPA #'"
        BNE RLB1
        COM QUOTE
RLB1    LDAA #8
        JSR PUTC
        LDAA #32
        JSR PUTC
        LDAA #8
        JSR PUTC
        BRA RL1
RLESC   JSR CRLF
        JMP STOPPD
RLEND   LDX BUFP
        CLR 0,X
        JMP CRLF

GETC    LDAA KHEAD      ; erst den Puffer leeren
        CMPA KTAIL
        BEQ GC0
        STAA KPTR+1
        INC KHEAD
        LDX KPTR
        LDAA 0,X
        RTS
GC0     LDX SEED        ; beim Warten den Zufall ruehren
GC1     INX
        LDAA ACIAS
        ASRA
        BCC GC1
        STX SEED
        LDAA ACIAD
        ANDA #$7F
        RTS

PUTC    JSR MOUT
        CMPA #13
        BNE PU1
        CLR COL
PU1     CMPA #32
        BCS PU2
        INC COL
PU2     CMPA #8
        BNE PU3
        DEC COL
        DEC COL
PU3     RTS
CRLF    LDAA #13
        BSR PUTC
        LDAA #10
        BRA PUTC
PSTR    LDAA 0,X
        BEQ PU3
        BSR PUTC
        INX
        BRA PSTR

; ---- Hilfsroutinen fuer den Text ----
SKIPSP  LDX TXT
SK1     LDAA 0,X
        CMPA #32
        BNE SK2
        INX
        BRA SK1
SK2     STX TXT
        RTS
ADV     LDX TXT
        INX
        STX TXT
        RTS
; C=0 wenn A eine Ziffer ist
ISDIG   CMPA #'0
        BCS ID1
        CMPA #':
        BCC ID2
        CLC
ID1     RTS
ID2     SEC
        RTS
ISLET   CMPA #'A
        BCS ID1
        CMPA #'[
        BCC ID2
        CLC
        RTS
; Zeichen B verlangen
EXPECT  PSHB
        JSR SKIPSP
        PULB
        CBA
        BNE SYNERR
        BRA ADV
; Wort ab X im Text? C=0 und TXT dahinter, sonst C=1
MATCH   STX XT
        JSR SKIPSP
        LDX TXT
        STX SRC
MA1     LDX XT
        LDAB 0,X
        BEQ MAOK
        INX
        STX XT
        LDX SRC
        LDAA 0,X
        CBA
        BNE MANO
        INX
        STX SRC
        BRA MA1
MAOK    LDX SRC
        STX TXT
        CLC
        RTS
MANO    SEC
        RTS

; ---- Fehler ----
SYNERR  LDX #E_SYN
        BRA ERROR
LINERR  LDX #E_LINE
        BRA ERROR
DIVERR  LDX #E_DIV
        BRA ERROR
MEMERR  LDX #E_MEM
        BRA ERROR
NXTERR  LDX #E_NEXT
        BRA ERROR
RETERR  LDX #E_RET
ERROR   STX XT
        LDS #STACK
        TST COL
        BEQ ER1
        JSR CRLF
ER1     LDAA #'?
        JSR PUTC
        LDX XT
ER2     JSR PSTR
        JSR INLINE
        JMP READY
INLINE  LDX CURLN
        BEQ IL1
        LDX #T_IN
        JSR PSTR
        LDX CURLN
        LDAA 0,X
        LDAB 1,X
        JSR PRNUM
IL1     RTS
STOPPD  LDS #STACK
        TST COL
        BEQ ST1
        JSR CRLF
ST1     LDX #T_STOP
        BRA ER2
; ESC oder Ctrl-C bricht ab, anderes wird aufgehoben
BREAK   LDAA ACIAS
        ASRA
        BCC BK1
        LDAB KTAIL
        INCB
        CMPB KHEAD      ; Puffer voll?
        BEQ BK1
        LDAA ACIAD
        ANDA #$7F
        CMPA #27
        BEQ BKSTOP
        CMPA #3
        BEQ BKSTOP
        LDAB KTAIL
        STAB KPTR+1
        LDX KPTR
        STAA 0,X
        INC KTAIL
BK1     RTS
BKSTOP  CLR KHEAD
        CLR KTAIL
        JMP STOPPD

; ---- Anweisung ausfuehren ----
EXEC    JSR SKIPSP
        CMPA #0
        BEQ NEXTST
        LDX #KEYS
EX1     STX T1
        JSR MATCH
        BCS EX2
        LDX XT          ; steht auf der 0 hinter dem Wort
        LDX 1,X
        JMP 0,X
EX2     LDX T1
EX3     LDAA 0,X
        INX
        CMPA #0
        BNE EX3
        INX
        INX
        LDAA 0,X
        BNE EX1
        JMP LET

; Ende einer Anweisung
NEXTST  JSR SKIPSP
        CMPA #':
        BNE NS1
        JSR ADV
        BRA EXEC
NS1     CMPA #0
        BEQ NS2
        JMP SYNERR
NS2
NEXTLN  LDX CURLN
        BEQ DONE
        LDAB 2,X
        JSR ADDXB
        CPX PEND
        BEQ DONE
; Zeile ab X beginnen
RUNAT   STX CURLN
        INX
        INX
        INX
        STX TXT
        JSR BREAK
        BRA EXEC
DONE    JMP READY

ADDXB   STX XT
        ADDB XT+1
        STAB XT+1
        LDAB XT
        ADCB #0
        STAB XT
        LDX XT
        RTS

; ---- Befehle ----
C_NEW   JSR CLRPRG
        JMP READY
C_END   JMP READY
C_BYE   JMP MWARM
C_REM   JMP NEXTLN
C_RUN   JSR CLRVAR
        LDX #PROG
        CPX PEND
        BEQ DONE
        BRA RUNAT

C_GOTO  JSR EXPR
GOLINE  STAA LNUM
        STAB LNUM+1
        JSR FIND
        BCS GOERR
        BRA RUNAT
GOERR   JMP LINERR

C_GOSUB JSR EXPR
        STAA LNUM
        STAB LNUM+1
        LDX GSP
        CPX #GEND
        BEQ GSERR
        LDAA CURLN
        STAA 0,X
        LDAA CURLN+1
        STAA 1,X
        LDAA TXT
        STAA 2,X
        LDAA TXT+1
        STAA 3,X
        INX
        INX
        INX
        INX
        STX GSP
        LDAA LNUM
        LDAB LNUM+1
        BRA GOLINE
GSERR   JMP MEMERR

C_RET   LDX GSP
        CPX #GSTK
        BEQ REERR
        DEX
        DEX
        DEX
        DEX
        STX GSP
        LDAA 0,X
        STAA CURLN
        LDAA 1,X
        STAA CURLN+1
        LDAA 2,X
        STAA TXT
        LDAA 3,X
        STAA TXT+1
        JMP NEXTST
REERR   JMP RETERR

C_IF    JSR EXPR
        ABA
        ADCA #0
        TSTA
        BEQ C_REM
        LDX #W_THEN
        JSR MATCH
        JSR SKIPSP
        JSR ISDIG
        BCC C_GOTO
        JMP EXEC

; Variable lesen: X = Adresse
GETVAR  JSR SKIPSP
        JSR ISLET
        BCS GVERR
        SUBA #'A
        ASLA
        ADDA #VARS
        STAA XT+1
        CLR XT
        JSR ADV
        LDX XT
        RTS
GVERR   JMP SYNERR

LET     JSR GETVAR
        STX DST
        LDX DST
        PSHB
        LDAA DST+1
        PSHA
        LDAB #'=
        JSR EXPECT
        JSR EXPR
        STAA T1
        STAB T1+1
        PULA
        STAA DST+1
        CLR DST
        PULB
        LDX DST
        LDAA T1
        STAA 0,X
        LDAA T1+1
        STAA 1,X
        JMP NEXTST

C_POKE  JSR EXPR
        PSHB
        PSHA
        LDAB #',
        JSR EXPECT
        JSR EXPR
        STAB CNT
        PULA
        STAA XT
        PULB
        STAB XT+1
        LDX XT
        LDAA CNT
        STAA 0,X
        JMP NEXTST

; ---- PRINT ----
C_PRINT JSR SKIPSP
        CMPA #0
        BEQ PR_NL
        CMPA #':
        BEQ PR_NL
PR1     JSR SKIPSP
        CMPA #'"
        BNE PR3
        JSR ADV
PR2     LDX TXT
        LDAA 0,X
        BEQ PRSEP
        JSR ADV
        CMPA #'"
        BEQ PRSEP
        JSR PUTC
        BRA PR2
PR3     LDX #W_CHR
        JSR MATCH
        BCS PR4
        JSR PAREN
        TBA
        JSR PUTC
        BRA PRSEP
PR4     JSR EXPR
        JSR PRNUM
PRSEP   JSR SKIPSP
        CMPA #';
        BEQ PRSEM
        CMPA #',
        BNE PR_NL
        JSR ADV
PRTAB   LDAA #32
        JSR PUTC
        LDAA COL
        ANDA #7
        BNE PRTAB
        BRA PRMORE
PRSEM   JSR ADV
PRMORE  JSR SKIPSP
        CMPA #0
        BEQ PRDONE
        CMPA #':
        BNE PR1
PRDONE  JMP NEXTST
PR_NL   JSR CRLF
        JMP NEXTST

; ---- INPUT ["Text";] Variable ----
C_INPUT JSR SKIPSP
        CMPA #'"
        BNE IN2
        JSR ADV
IN1     LDX TXT
        LDAA 0,X
        BEQ IN2
        JSR ADV
        CMPA #'"
        BEQ IN1B
        JSR PUTC
        BRA IN1
IN1B    LDAB #';
        JSR EXPECT
IN2     JSR GETVAR
        STX FVAR
IN3
        LDAA #'?
        JSR PUTC
        LDAA #32
        JSR PUTC
        LDX TXT
        STX SAVT
        LDX #IBUF
        STX TXT
        LDAA #IBEND
        STAA BUFS+1
        JSR RDLINE
        JSR SKIPSP
        CMPA #0
        BNE IN4
        LDX SAVT
        STX TXT
        BRA IN3         ; leere Eingabe: noch einmal
IN4     JSR EXPR
        LDX FVAR
        STAA 0,X
        STAB 1,X
        LDX SAVT
        STX TXT
        JMP NEXTST

; ---- FOR v=a TO b [STEP s] ----
C_FOR   JSR GETVAR
        STX FVAR
        LDAB #'=
        JSR EXPECT
        JSR EXPR
        LDX FVAR
        STAA 0,X
        STAB 1,X
        LDX #W_TO
        JSR MATCH
        BCS FORSYN
        LDX FVAR
        STX SAVT
        JSR EXPR
        PSHB
        PSHA            ; Grenze
        LDX #W_STEP
        JSR MATCH
        BCS FO1
        JSR EXPR
        BRA FO2
FO1     CLRA
        LDAB #1
FO2     PSHB
        PSHA            ; Schrittweite
        LDX FSP         ; alte Schleife gleicher Variable verwerfen
FO3     CPX #FSTK
        BEQ FO5
        DEX
        DEX
        DEX
        DEX
        DEX
        DEX
        DEX
        DEX
        DEX
        LDAA 0,X
        CMPA SAVT+1
        BNE FO3
        STX FSP
FO5     LDX FSP
        CPX #FEND
        BEQ FORMEM
        LDAA SAVT+1
        STAA 0,X
        PULA
        PULB
        STAA 3,X
        STAB 4,X
        PULA
        PULB
        STAA 1,X
        STAB 2,X
        LDAA CURLN
        STAA 5,X
        LDAA CURLN+1
        STAA 6,X
        LDAA TXT
        STAA 7,X
        LDAA TXT+1
        STAA 8,X
        LDAB #9
        JSR ADDXB
        STX FSP
        JMP NEXTST
FORSYN  JMP SYNERR
FORMEM  JMP MEMERR

C_NEXT  CLR SIGN        ; 1 = Variable genannt
        JSR SKIPSP
        JSR ISLET
        BCS NX1
        JSR GETVAR
        STX FVAR
        INC SIGN
NX1     LDX FSP
        CPX #FSTK
        BEQ NXERR
        DEX
        DEX
        DEX
        DEX
        DEX
        DEX
        DEX
        DEX
        DEX
        TST SIGN
        BEQ NX2
        LDAA 0,X
        CMPA FVAR+1
        BEQ NX2
        STX FSP
        BRA NX1
NXERR   JMP NXTERR
NX2     STX SAVT        ; Eintrag
        LDAA 0,X
        STAA DST+1
        CLR DST
        LDAA 3,X
        STAA T2
        LDAB 4,X
        STAB T2+1
        LDX DST
        LDAA 0,X
        LDAB 1,X
        ADDB T2+1
        ADCA T2
        BVS NXOUT       ; Ueberlauf beendet die Schleife
        STAA 0,X
        STAB 1,X
        LDX SAVT
        STAA T1
        STAB T1+1
        LDAA 1,X
        STAA T2
        LDAA 2,X
        STAA T2+1
        JSR COMPAR      ; 1 kleiner, 2 gleich, 4 groesser
        LDX SAVT
        TST 3,X
        BMI NXNEG
        CMPA #4
        BEQ NXOUT
        BRA NXLOOP
NXNEG   CMPA #1
        BEQ NXOUT
NXLOOP  LDAA 5,X
        STAA CURLN
        LDAA 6,X
        STAA CURLN+1
        LDAA 7,X
        STAA TXT
        LDAA 8,X
        STAA TXT+1
        JSR BREAK
        JMP NEXTST
NXOUT   LDX SAVT
        STX FSP
        JMP NEXTST

; ---- LIST [ab] ----
C_LIST  CLR LNUM
        CLR LNUM+1
        JSR SKIPSP
        JSR ISDIG
        BCS LI0
        JSR NUMBER
        STAA LNUM
        STAB LNUM+1
LI0     JSR FIND
        STX SRC
LI1     LDX SRC
        CPX PEND
        BEQ LI3
        LDAA 0,X
        LDAB 1,X
        JSR PRNUM
        LDAA #32
        JSR PUTC
        LDX SRC
        INX
        INX
        INX
LI2     LDAA 0,X
        INX
        CMPA #0
        BEQ LI2E
        JSR PUTC
        BRA LI2
LI2E    STX SRC
        JSR CRLF
        JSR BREAK
        BRA LI1
LI3     JMP READY

; ---- Zeile LNUM suchen: X = Satz, C=0 gefunden ----
FIND    LDX #PROG
FI1     CPX PEND
        BEQ FINO
        LDAA 0,X
        CMPA LNUM
        BHI FINO
        BCS FI2
        LDAA 1,X
        CMPA LNUM+1
        BHI FINO
        BCS FI2
        CLC
        RTS
FI2     LDAB 2,X
        JSR ADDXB
        BRA FI1
FINO    SEC
        RTS

; ---- Programmzeile einfuegen, ersetzen, loeschen ----
EDIT    JSR NUMBER
        STAA LNUM
        STAB LNUM+1
        LDX TXT
        LDAA 0,X
        CMPA #32
        BNE ED0
        JSR ADV
ED0     JSR FIND
        STX SAVT
        BCS ED2
        STX DST         ; alte Zeile entfernen
        LDAB 2,X
        JSR ADDXB
        STX SRC
ED1     LDX SRC
        CPX PEND
        BEQ ED1E
        LDAA 0,X
        INX
        STX SRC
        LDX DST
        STAA 0,X
        INX
        STX DST
        BRA ED1
ED1E    LDX DST
        STX PEND
ED2     LDX TXT
        LDAB #3
ED3     INCB
        LDAA 0,X
        INX
        CMPA #0
        BNE ED3
        CMPB #4
        BEQ EDDONE      ; nur Nummer: loeschen
        STAB NLEN
        LDX PEND
        JSR ADDXB
        STX DST         ; neues Ende
        LDAA DST        ; CPX setzt beim 6800 kein C
        CMPA #$70
        BCC EDMEM
        LDX PEND
        STX SRC
        LDX DST
        STX PEND
ED4     LDX SRC         ; Rest nach oben schieben
        CPX SAVT
        BEQ ED5
        DEX
        STX SRC
        LDAA 0,X
        LDX DST
        DEX
        STX DST
        STAA 0,X
        BRA ED4
ED5     LDX SAVT
        LDAA LNUM
        STAA 0,X
        LDAA LNUM+1
        STAA 1,X
        LDAA NLEN
        STAA 2,X
        INX
        INX
        INX
        STX DST
ED6     LDX TXT
        LDAA 0,X
        INX
        STX TXT
        LDX DST
        STAA 0,X
        INX
        STX DST
        CMPA #0
        BNE ED6
EDDONE  JSR STKINI
        JMP MAIN
EDMEM   JMP MEMERR

; =============== Ausdruecke: Ergebnis in A:B ===============
EXPR    JSR SUM
        PSHB
        PSHA
        CLRB
REL     JSR SKIPSP
        CMPA #'<
        BNE RE1
        ORAB #1
        BRA RE3
RE1     CMPA #'=
        BNE RE2
        ORAB #2
        BRA RE3
RE2     CMPA #'>
        BNE RE4
        ORAB #4
RE3     JSR ADV
        BRA REL
RE4     CMPB #0
        BNE RE5
        PULA
        PULB
        RTS
RE5     PSHB
        JSR SUM
        STAA T2
        STAB T2+1
        PULB
        STAB CNT
        PULA
        STAA T1
        PULA
        STAA T1+1
        JSR COMPAR
        CLRB
        BITA CNT
        BEQ RE6
        INCB
RE6     CLRA
        RTS
; T1 mit T2 vergleichen (mit Vorzeichen): A = 1, 2 oder 4
COMPAR  LDAA T1
        LDAB T1+1
        SUBB T2+1
        SBCA T2
        BLT CPLT
        LDAA T1
        CMPA T2
        BNE CPGT
        LDAA T1+1
        CMPA T2+1
        BNE CPGT
        LDAA #2
        RTS
CPLT    LDAA #1
        RTS
CPGT    LDAA #4
        RTS

SUM     JSR TERM
SU1     PSHB
        PSHA
        JSR SKIPSP
        CMPA #'+
        BEQ SUADD
        CMPA #'-
        BEQ SUSUB
        PULA
        PULB
        RTS
SUADD   JSR ADV
        JSR TERM
        STAA T2
        STAB T2+1
        PULA
        PULB
        ADDB T2+1
        ADCA T2
        BRA SU1
SUSUB   JSR ADV
        JSR TERM
        STAA T2
        STAB T2+1
        PULA
        PULB
        SUBB T2+1
        SBCA T2
        BRA SU1

TERM    JSR FACTOR
TE1     PSHB
        PSHA
        JSR SKIPSP
        CMPA #'*
        BEQ TEOP
        CMPA #'/
        BEQ TEOP
        CMPA #'%
        BEQ TEOP
        PULA
        PULB
        RTS
TEOP    PSHA            ; Operator
        JSR ADV
        JSR FACTOR
        STAA T2
        STAB T2+1
        PULA
        STAA CNT
        PULA
        STAA T1
        PULA
        STAA T1+1
        LDAA CNT
        CMPA #'*
        BNE TEDIV
        JSR MUL
        BRA TE1
TEDIV   PSHA
        JSR DIVIDE
        PULA
        CMPA #'%
        BEQ TEMOD
        LDAA T1
        LDAB T1+1
        BRA TE1
TEMOD   LDAA RM
        LDAB RM+1
        BRA TE1

NEGAB   COMA
        COMB
        ADDB #1
        ADCA #0
        RTS

; A:B = T1 * T2 (untere 16 Bit)
MUL     CLRA
        CLRB
        PSHA
        LDAA #16
        STAA CNT
        PULA
MU1     ASLB
        ROLA
        ASL T1+1
        ROL T1
        BCC MU2
        ADDB T2+1
        ADCA T2
MU2     DEC CNT
        BNE MU1
        RTS

; T1 = T1 / T2, RM = Rest (mit Vorzeichen)
DIVIDE  LDAA T2
        ORAA T2+1
        BEQ DVZERO
        CLR SIGN
        LDAA T1
        BPL DV1
        LDAB T1+1
        BSR NEGAB
        STAA T1
        STAB T1+1
        LDAA #3         ; Bit0 Quotient, Bit1 Rest
        STAA SIGN
DV1     LDAA T2
        BPL DV2
        LDAB T2+1
        BSR NEGAB
        STAA T2
        STAB T2+1
        LDAA SIGN
        EORA #1
        STAA SIGN
DV2     BSR UDIV
        LDAA SIGN
        BITA #1
        BEQ DV3
        LDAA T1
        LDAB T1+1
        BSR NEGAB
        STAA T1
        STAB T1+1
DV3     LDAA SIGN
        BITA #2
        BEQ DV4
        LDAA RM
        LDAB RM+1
        BSR NEGAB
        STAA RM
        STAB RM+1
DV4     RTS
DVZERO  JMP DIVERR
UDIV    CLR RM
        CLR RM+1
        LDAA #16
        STAA CNT
UD1     ASL T1+1
        ROL T1
        ROL RM+1
        ROL RM
        LDAA RM
        LDAB RM+1
        SUBB T2+1
        SBCA T2
        BCS UD2
        STAA RM
        STAB RM+1
        INC T1+1
UD2     DEC CNT
        BNE UD1
        RTS

FACTOR  JSR SKIPSP
        CMPA #'-
        BNE FA1
        JSR ADV
        BSR FACTOR
        JMP NEGAB
FA1     CMPA #'(
        BNE FA2
PAREN   LDAB #'(
        JSR EXPECT
        JSR EXPR
        PSHB
        PSHA
        LDAB #')
        JSR EXPECT
        PULA
        PULB
        RTS
FA2     JSR ISDIG
        BCS FA3
        JMP NUMBER
FA3     CMPA #'$
        BEQ HEXNUM
        LDX #W_PEEK
        JSR MATCH
        BCS FA4
        BSR PAREN
        STAA XT
        STAB XT+1
        LDX XT
        LDAB 0,X
        CLRA
        RTS
FA4     LDX #W_ABS
        JSR MATCH
        BCS FA5
        BSR PAREN
        TSTA
        BPL FA4E
        JMP NEGAB
FA4E    RTS
FA5     LDX #W_RND
        JSR MATCH
        BCS FA6
        BSR PAREN
        PSHB
        PSHA
        LDX SEED        ; Seed = Seed * 25173 + 13849
        STX T1
        LDX #25173
        STX T2
        JSR MUL
        ADDB #$19
        ADCA #$36
        STAA SEED
        STAB SEED+1
        LSRA
        RORB
        STAA T1
        STAB T1+1
        PULA
        PULB
        STAA T2
        STAB T2+1
        ORAA T2+1
        BNE FA5B
        JMP DIVERR
FA5B
        JSR UDIV
        LDAA RM
        LDAB RM+1
        ADDB #1
        ADCA #0
        RTS
FA6     JSR GETVAR
        LDAA 0,X
        LDAB 1,X
        RTS

HEXNUM  JSR ADV
        CLRA
        CLRB
        PSHB
        PSHA
HX1     LDX TXT
        LDAA 0,X
        SUBA #'0
        BCS HXEND
        CMPA #9
        BLS HX2
        SUBA #7
        CMPA #10
        BCS HXEND
        CMPA #15
        BHI HXEND
HX2     STAA CNT
        PULA
        PULB
        ASLB
        ROLA
        ASLB
        ROLA
        ASLB
        ROLA
        ASLB
        ROLA
        ORAB CNT
        PSHB
        PSHA
        JSR ADV
        BRA HX1
HXEND   PULA
        PULB
        RTS

; Dezimalzahl ab TXT nach A:B
NUMBER  CLR T1
        CLR T1+1
NU1     LDX TXT
        LDAA 0,X
        JSR ISDIG
        BCS NUEND
        SUBA #'0
        STAA CNT
        JSR ADV
        LDAA T1
        LDAB T1+1
        ASLB
        ROLA            ; x2
        STAA T2
        STAB T2+1
        ASLB
        ROLA
        ASLB
        ROLA            ; x8
        ADDB T2+1
        ADCA T2         ; x10
        ADDB CNT
        ADCA #0
        STAA T1
        STAB T1+1
        BRA NU1
NUEND   LDAA T1
        LDAB T1+1
        RTS

; A:B mit Vorzeichen dezimal ausgeben
PRNUM   TSTA
        BPL PN0
        JSR NEGAB
        PSHA
        LDAA #'-
        JSR PUTC
        PULA
PN0     STAA T1
        STAB T1+1
        CLR SIGN        ; schon eine Ziffer gedruckt?
        LDX #POWERS
PN1     LDAB #'0
PN2     LDAA T1+1
        SUBA 1,X
        PSHA
        LDAA T1
        SBCA 0,X
        BCS PN3
        STAA T1
        PULA
        STAA T1+1
        INCB
        BRA PN2
PN3     PULA
        CMPB #'0
        BNE PN4
        TST SIGN
        BNE PN4
        TST 1,X
        BEQ PN5
        LDAA 1,X
        CMPA #1
        BNE PN5
PN4     TBA
        JSR PUTC
        INC SIGN
PN5     INX
        INX
        CPX #POWEND
        BNE PN1
        RTS

; ---- Tabellen ----
POWERS  FDB 10000,1000,100,10,1
POWEND
KEYS    FCC "PRINT"
        FCB 0
        FDB C_PRINT
        FCC "?"
        FCB 0
        FDB C_PRINT
        FCC "INPUT"
        FCB 0
        FDB C_INPUT
        FCC "IF"
        FCB 0
        FDB C_IF
        FCC "GOTO"
        FCB 0
        FDB C_GOTO
        FCC "GOSUB"
        FCB 0
        FDB C_GOSUB
        FCC "RETURN"
        FCB 0
        FDB C_RET
        FCC "FOR"
        FCB 0
        FDB C_FOR
        FCC "NEXT"
        FCB 0
        FDB C_NEXT
        FCC "POKE"
        FCB 0
        FDB C_POKE
        FCC "REM"
        FCB 0
        FDB C_REM
        FCC "END"
        FCB 0
        FDB C_END
        FCC "STOP"
        FCB 0
        FDB C_END
        FCC "LIST"
        FCB 0
        FDB C_LIST
        FCC "RUN"
        FCB 0
        FDB C_RUN
        FCC "NEW"
        FCB 0
        FDB C_NEW
        FCC "BYE"
        FCB 0
        FDB C_BYE
        FCC "LET"
        FCB 0
        FDB LET
        FCB 0
W_THEN  FCC "THEN"
        FCB 0
W_TO    FCC "TO"
        FCB 0
W_STEP  FCC "STEP"
        FCB 0
W_CHR   FCC "CHR$"
        FCB 0
W_PEEK  FCC "PEEK"
        FCB 0
W_ABS   FCC "ABS"
        FCB 0
W_RND   FCC "RND"
        FCB 0

BANNER  FCB 13,10
        FCC "MINI-BASIC 1.0"
        FCB 13,10,0
OKTXT   FCC "OK"
        FCB 13,10,0
E_SYN   FCC "SYNTAXFEHLER"
        FCB 0
E_LINE  FCC "ZEILE FEHLT"
        FCB 0
E_DIV   FCC "DIVISION DURCH NULL"
        FCB 0
E_MEM   FCC "SPEICHER VOLL"
        FCB 0
E_NEXT  FCC "NEXT OHNE FOR"
        FCB 0
E_RET   FCC "RETURN OHNE GOSUB"
        FCB 0
T_IN    FCC " IN "
        FCB 0
T_STOP  FCC "STOP"
        FCB 0
