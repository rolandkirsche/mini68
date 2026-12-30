# MINI-68

Emulation eines selbst entworfenen Einplatinenrechners mit Motorola MC6800, läuft im Browser.
`mini68.html` per Doppelklick öffnen.

- MC6800 mit 1 MHz, 32K RAM, 16K ROM, ACIA 6850, 8 LEDs, 8 Schalter
- MINIMON (Monitor) und MINI-BASIC, beide in 6800-Assembler
- Eingebauter Assembler mit Beispielen

## Speicher

| Adresse | Inhalt |
|---|---|
| $0000-$7FFF | RAM |
| $8000/$8001 | ACIA |
| $8010 | LEDs |
| $8011 | Schalter |
| $C000 | MINI-BASIC |
| $E000 | MINIMON |

## Bauen und testen

    python3 build.py    # erzeugt mini68.html
    node test2.js       # CPU-Flags und Beispielprogramme
