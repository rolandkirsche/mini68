class Machine {
  constructor(monitorSrc, basicSrc) {
    this.ram = new Uint8Array(0x8000);
    this.rom = new Uint8Array(0x4000).fill(0xFF);
    this.rx = []; this.leds = 0; this.switches = 0; this.out = () => {};
    this.mon = assemble(monitorSrc);
    this.bas = assemble(basicSrc);
    for (const c of [...this.mon.chunks, ...this.bas.chunks]) c.data.forEach((b, i) => { this.rom[c.org + i - 0xC000] = b; });
    this.cpu = new CPU((a) => this.read(a), (a, v) => this.write(a, v));
    this.cpu.reset();
  }
  peek(a) {   // ohne Nebenwirkungen (Anzeige, Disassembler)
    if (a < 0x8000) return this.ram[a];
    if (a >= 0xC000) return this.rom[a - 0xC000];
    if (a === 0x8010) return this.leds;
    if (a === 0x8011) return this.switches;
    return 0xFF;
  }
  read(a) {
    if (a === 0x8000) return 0x02 | (this.rx.length ? 1 : 0);
    if (a === 0x8001) return this.rx.length ? this.rx.shift() : 0;
    return this.peek(a);
  }
  write(a, v) {
    if (a < 0x8000) this.ram[a] = v;
    else if (a === 0x8001) this.out(v);
    else if (a === 0x8010) this.leds = v;
  }
}
