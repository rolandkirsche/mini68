// ---- Motorola 6800 CPU ----------------------------------------------------
const OPS = {};   // opcode -> [mnemonic, mode, cycles]
(function () {
  const d = (op, m, mode, cyc) => { OPS[op] = [m, mode, cyc]; };
  const inh = {0x01:['NOP',2],0x06:['TAP',2],0x07:['TPA',2],0x08:['INX',4],0x09:['DEX',4],0x0A:['CLV',2],0x0B:['SEV',2],
    0x0C:['CLC',2],0x0D:['SEC',2],0x0E:['CLI',2],0x0F:['SEI',2],0x10:['SBA',2],0x11:['CBA',2],0x16:['TAB',2],0x17:['TBA',2],
    0x19:['DAA',2],0x1B:['ABA',2],0x30:['TSX',4],0x31:['INS',4],0x32:['PULA',4],0x33:['PULB',4],0x34:['DES',4],0x35:['TXS',4],
    0x36:['PSHA',4],0x37:['PSHB',4],0x39:['RTS',5],0x3B:['RTI',10],0x3E:['WAI',9],0x3F:['SWI',12]};
  for (const k in inh) d(+k, inh[k][0], 'inh', inh[k][1]);
  ['BRA',null,'BHI','BLS','BCC','BCS','BNE','BEQ','BVC','BVS','BPL','BMI','BGE','BLT','BGT','BLE']
    .forEach((m, i) => m && d(0x20 + i, m, 'rel', 4));
  d(0x8D, 'BSR', 'rel', 8);
  const un = {0:'NEG',3:'COM',4:'LSR',6:'ROR',7:'ASR',8:'ASL',9:'ROL',10:'DEC',12:'INC',13:'TST',15:'CLR'};
  for (const n in un) {
    d(0x40 + +n, un[n] + 'A', 'inh', 2); d(0x50 + +n, un[n] + 'B', 'inh', 2);
    d(0x60 + +n, un[n], 'idx', 7); d(0x70 + +n, un[n], 'ext', 6);
  }
  d(0x6E, 'JMP', 'idx', 4); d(0x7E, 'JMP', 'ext', 3);
  const bin = {0:'SUB',1:'CMP',2:'SBC',4:'AND',5:'BIT',6:'LDA',7:'STA',8:'EOR',9:'ADC',10:'ORA',11:'ADD'};
  const modes = ['imm','dir','idx','ext'], cyc = [2,3,5,4];
  modes.forEach((mode, i) => {
    for (const n in bin) {
      if (n === '7' && mode === 'imm') continue;
      const c = n === '7' ? [0,4,6,5][i] : cyc[i];
      d(0x80 + i * 16 + +n, bin[n] + 'A', mode, c);
      d(0xC0 + i * 16 + +n, bin[n] + 'B', mode, c);
    }
    const w = [3,4,6,5][i];
    d(0x8C + i * 16, 'CPX', mode, w);
    d(0x8E + i * 16, 'LDS', mode, w);
    d(0xCE + i * 16, 'LDX', mode, w);
    if (mode !== 'imm') { d(0x8F + i * 16, 'STS', mode, w + 1); d(0xCF + i * 16, 'STX', mode, w + 1); }
  });
  d(0xAD, 'JSR', 'idx', 8); d(0xBD, 'JSR', 'ext', 9);
})();

const H = 32, I = 16, N = 8, Z = 4, V = 2, C = 1;

class CPU {
  constructor(read, write) {
    this.read = read; this.write = write;
    this.a = 0; this.b = 0; this.x = 0; this.sp = 0; this.pc = 0; this.cc = 0xD0;
    this.wai = false; this.irqLine = false; this.nmiPending = false; this.illegal = null;
  }
  rd16(a) { return (this.read(a) << 8) | this.read((a + 1) & 0xFFFF); }
  wr16(a, v) { this.write(a, v >> 8); this.write((a + 1) & 0xFFFF, v & 255); }
  push(v) { this.write(this.sp, v); this.sp = (this.sp - 1) & 0xFFFF; }
  pull() { this.sp = (this.sp + 1) & 0xFFFF; return this.read(this.sp); }
  pushPC() { this.push(this.pc & 255); this.push(this.pc >> 8); }
  pullPC() { const h = this.pull(); this.pc = (h << 8) | this.pull(); }
  pushAll() { this.pushPC(); this.push(this.x & 255); this.push(this.x >> 8); this.push(this.a); this.push(this.b); this.push(this.cc); }
  reset() { this.cc = 0xD0; this.wai = false; this.nmiPending = false; this.irqLine = false; this.illegal = null; this.pc = this.rd16(0xFFFE); }
  interrupt(vec) {
    if (!this.wai) this.pushAll();
    this.wai = false; this.cc |= I; this.pc = this.rd16(vec);
  }
  fetch() { const v = this.read(this.pc); this.pc = (this.pc + 1) & 0xFFFF; return v; }
  fetch16() { const h = this.fetch(); return (h << 8) | this.fetch(); }
  flag(f, on) { if (on) this.cc |= f; else this.cc &= ~f; }
  nz(r) { this.flag(N, r & 0x80); this.flag(Z, (r & 255) === 0); }
  add(a, b, c) {
    const r = a + b + c;
    this.flag(H, ((a & 15) + (b & 15) + c) > 15);
    this.flag(V, (~(a ^ b) & (a ^ r)) & 0x80);
    this.flag(C, r > 255); this.nz(r); return r & 255;
  }
  sub(a, b, c) {
    const r = a - b - c;
    this.flag(V, ((a ^ b) & (a ^ r)) & 0x80);
    this.flag(C, r < 0); this.nz(r); return r & 255;
  }
  logic(r) { this.flag(V, 0); this.nz(r); return r & 255; }
  unary(op, m) {
    const c = this.cc & C; let r, co;
    switch (op) {
      case 'NEG': r = (-m) & 255; this.nz(r); this.flag(V, r === 0x80); this.flag(C, r !== 0); return r;
      case 'COM': r = (~m) & 255; this.logic(r); this.flag(C, 1); return r;
      case 'LSR': co = m & 1; r = m >> 1; break;
      case 'ROR': co = m & 1; r = (m >> 1) | (c << 7); break;
      case 'ASR': co = m & 1; r = (m >> 1) | (m & 0x80); break;
      case 'ASL': co = m >> 7; r = (m << 1) & 255; break;
      case 'ROL': co = m >> 7; r = ((m << 1) | c) & 255; break;
      case 'DEC': r = (m - 1) & 255; this.nz(r); this.flag(V, m === 0x80); return r;
      case 'INC': r = (m + 1) & 255; this.nz(r); this.flag(V, m === 0x7F); return r;
      case 'TST': this.logic(m); this.flag(C, 0); return m;
      case 'CLR': this.logic(0); this.flag(C, 0); return 0;
    }
    this.nz(r); this.flag(C, co); this.flag(V, ((r >> 7) ^ co) & 1);
    return r;
  }
  daa() {
    const a = this.a; let add = 0, c = this.cc & C;
    const lo = a & 15, hi = a >> 4;
    if ((this.cc & H) || lo > 9) add |= 0x06;
    if (c || hi > 9 || (hi > 8 && lo > 9)) { add |= 0x60; c = 1; }
    this.a = (a + add) & 255; this.nz(this.a); this.flag(C, c);
  }
  step() {
    if (this.nmiPending) { this.nmiPending = false; this.interrupt(0xFFFC); return 12; }
    if (this.irqLine && !(this.cc & I)) { this.irqLine = false; this.interrupt(0xFFF8); return 12; }
    if (this.wai) return 1;
    const at = this.pc, op = this.fetch(), info = OPS[op];
    if (!info) { this.illegal = { op, at }; this.pc = at; return 2; }
    const [mn, mode, cyc] = info;
    const wide = mn === 'CPX' || mn === 'LDS' || mn === 'LDX';
    let ea = 0;
    if (mode === 'imm') { ea = this.pc; this.pc = (this.pc + (wide ? 2 : 1)) & 0xFFFF; }
    else if (mode === 'dir') ea = this.fetch();
    else if (mode === 'idx') ea = (this.x + this.fetch()) & 0xFFFF;
    else if (mode === 'ext') ea = this.fetch16();
    else if (mode === 'rel') { const o = this.fetch(); ea = (this.pc + (o < 128 ? o : o - 256)) & 0xFFFF; }
    const f = this.cc, n = !!(f & N), z = !!(f & Z), v = !!(f & V), c = !!(f & C);
    const br = (t) => { if (t) this.pc = ea; };
    switch (mn) {
      case 'NOP': break;
      case 'TAP': this.cc = this.a | 0xC0; break;
      case 'TPA': this.a = this.cc; break;
      case 'INX': this.x = (this.x + 1) & 0xFFFF; this.flag(Z, this.x === 0); break;
      case 'DEX': this.x = (this.x - 1) & 0xFFFF; this.flag(Z, this.x === 0); break;
      case 'CLV': this.flag(V, 0); break; case 'SEV': this.flag(V, 1); break;
      case 'CLC': this.flag(C, 0); break; case 'SEC': this.flag(C, 1); break;
      case 'CLI': this.flag(I, 0); break; case 'SEI': this.flag(I, 1); break;
      case 'SBA': this.a = this.sub(this.a, this.b, 0); break;
      case 'CBA': this.sub(this.a, this.b, 0); break;
      case 'ABA': this.a = this.add(this.a, this.b, 0); break;
      case 'TAB': this.b = this.logic(this.a); break;
      case 'TBA': this.a = this.logic(this.b); break;
      case 'DAA': this.daa(); break;
      case 'TSX': this.x = (this.sp + 1) & 0xFFFF; break;
      case 'TXS': this.sp = (this.x - 1) & 0xFFFF; break;
      case 'INS': this.sp = (this.sp + 1) & 0xFFFF; break;
      case 'DES': this.sp = (this.sp - 1) & 0xFFFF; break;
      case 'PULA': this.a = this.pull(); break; case 'PULB': this.b = this.pull(); break;
      case 'PSHA': this.push(this.a); break; case 'PSHB': this.push(this.b); break;
      case 'RTS': this.pullPC(); break;
      case 'RTI': {
        this.cc = this.pull() | 0xC0; this.b = this.pull(); this.a = this.pull();
        const h = this.pull(); this.x = (h << 8) | this.pull(); this.pullPC(); break;
      }
      case 'WAI': this.pushAll(); this.wai = true; break;
      case 'SWI': this.pushAll(); this.cc |= I; this.pc = this.rd16(0xFFFA); break;
      case 'BRA': br(true); break;
      case 'BHI': br(!(c || z)); break; case 'BLS': br(c || z); break;
      case 'BCC': br(!c); break; case 'BCS': br(c); break;
      case 'BNE': br(!z); break; case 'BEQ': br(z); break;
      case 'BVC': br(!v); break; case 'BVS': br(v); break;
      case 'BPL': br(!n); break; case 'BMI': br(n); break;
      case 'BGE': br(n === v); break; case 'BLT': br(n !== v); break;
      case 'BGT': br(!z && n === v); break; case 'BLE': br(z || n !== v); break;
      case 'BSR': case 'JSR': this.pushPC(); this.pc = ea; break;
      case 'JMP': this.pc = ea; break;
      case 'CPX': {
        const m = this.rd16(ea), h = this.x >> 8, mh = m >> 8, r = h - mh;
        this.flag(N, r & 0x80); this.flag(V, ((h ^ mh) & (h ^ r)) & 0x80); this.flag(Z, this.x === m); break;
      }
      case 'LDX': this.x = this.rd16(ea); this.ld16(this.x); break;
      case 'LDS': this.sp = this.rd16(ea); this.ld16(this.sp); break;
      case 'STX': this.wr16(ea, this.x); this.ld16(this.x); break;
      case 'STS': this.wr16(ea, this.sp); this.ld16(this.sp); break;
      default: {
        const base = mn.slice(0, 3), acc = mn[3] === 'A' ? 'a' : mn[3] === 'B' ? 'b' : null;
        const bin = op >= 0x80;
        if (bin) {
          if (base === 'STA') { this.write(ea, this[acc]); this.logic(this[acc]); break; }
          const m = this.read(ea), r = this[acc];
          switch (base) {
            case 'SUB': this[acc] = this.sub(r, m, 0); break;
            case 'CMP': this.sub(r, m, 0); break;
            case 'SBC': this[acc] = this.sub(r, m, this.cc & C); break;
            case 'AND': this[acc] = this.logic(r & m); break;
            case 'BIT': this.logic(r & m); break;
            case 'LDA': this[acc] = this.logic(m); break;
            case 'EOR': this[acc] = this.logic(r ^ m); break;
            case 'ADC': this[acc] = this.add(r, m, this.cc & C); break;
            case 'ORA': this[acc] = this.logic(r | m); break;
            case 'ADD': this[acc] = this.add(r, m, 0); break;
          }
        } else if (acc) this[acc] = this.unary(base, this[acc]);
        else {
          const r = this.unary(mn, mn === 'CLR' ? 0 : this.read(ea));
          if (mn !== 'TST') this.write(ea, r);
        }
      }
    }
    return cyc;
  }
  ld16(v) { this.flag(N, v & 0x8000); this.flag(Z, v === 0); this.flag(V, 0); }
}

const hex = (v, n = 2) => v.toString(16).toUpperCase().padStart(n, '0');

function disasm(read, at) {
  const op = read(at), info = OPS[op];
  if (!info) return { text: 'FCB $' + hex(op), len: 1 };
  const [mn, mode] = info, b1 = read((at + 1) & 0xFFFF), w = (b1 << 8) | read((at + 2) & 0xFFFF);
  const wide = mn === 'CPX' || mn === 'LDS' || mn === 'LDX';
  if (mode === 'inh') return { text: mn, len: 1 };
  if (mode === 'imm') return wide ? { text: mn + ' #$' + hex(w, 4), len: 3 } : { text: mn + ' #$' + hex(b1), len: 2 };
  if (mode === 'dir') return { text: mn + ' $' + hex(b1), len: 2 };
  if (mode === 'idx') return { text: mn + ' $' + hex(b1) + ',X', len: 2 };
  if (mode === 'ext') return { text: mn + ' $' + hex(w, 4), len: 3 };
  return { text: mn + ' $' + hex((at + 2 + (b1 < 128 ? b1 : b1 - 256)) & 0xFFFF, 4), len: 2 };
}

// ---- Zwei-Pass-Assembler -------------------------------------------------
function assemble(src) {
  const table = {};
  for (const op in OPS) { const [m, mode] = OPS[op]; (table[m] = table[m] || {})[mode] = +op; }
  const sym = {}, errors = [], chunks = [], listing = [], modeAt = [];
  const lines = src.split('\n');
  const stripComment = (s) => {
    let q = null;
    for (let i = 0; i < s.length; i++) {
      const ch = s[i];
      if (q) { if (ch === q) q = null; }
      else if (ch === '"') q = '"';
      else if (ch === "'") i++;          // Zeichenkonstante 'x
      else if (ch === ';') return s.slice(0, i);
    }
    return s;
  };
  const splitList = (s) => s.match(/('.'?|"[^"]*"|[^,])+/g) || [];
  let pc = 0, pass = 1, unknown = false;
  function value(expr) {
    let s = expr.trim(), part = null;
    if (s[0] === '<' || s[0] === '>') { part = s[0]; s = s.slice(1); }
    const re = /\s*([+-])?\s*(\$[0-9A-Fa-f]+|%[01]+|'.'?|\d+|[A-Za-z_.][\w.]*|\*)\s*/y;
    let total = 0, pos = 0, first = true;
    while (pos < s.length) {
      re.lastIndex = pos; const m = re.exec(s);
      if (!m || (!first && !m[1])) throw new Error('Ausdruck nicht lesbar: ' + expr);
      const t = m[2]; let v;
      if (t[0] === '$') v = parseInt(t.slice(1), 16);
      else if (t[0] === '%') v = parseInt(t.slice(1), 2);
      else if (t[0] === "'") v = t.charCodeAt(1);
      else if (/^\d/.test(t)) v = parseInt(t, 10);
      else if (t === '*') v = pc;
      else if (Object.prototype.hasOwnProperty.call(sym, t.toUpperCase())) v = sym[t.toUpperCase()];
      else { if (pass === 2) throw new Error('Unbekanntes Symbol: ' + t); v = 0; unknown = true; }
      total += m[1] === '-' ? -v : v; pos = re.lastIndex; first = false;
    }
    if (first) throw new Error('Operand fehlt');
    if (part === '<') total &= 255; if (part === '>') total = (total >> 8) & 255;
    return total;
  }
  for (pass = 1; pass <= 2; pass++) {
    pc = 0; let cur = null;
    for (let ln = 0; ln < lines.length; ln++) {
      const raw = lines[ln].replace(/\r$/, '');
      const bytes = []; let start = pc;
      try {
        let s = raw[0] === '*' ? '' : stripComment(raw);
        let label = null;
        let m = /^([A-Za-z_.][\w.]*):?/.exec(s) || /^\s+([A-Za-z_.][\w.]*):/.exec(s);
        if (m) { label = m[1].toUpperCase(); s = s.slice(m[0].length); }
        s = s.trim();
        m = /^(\S+)\s*(.*)$/.exec(s);
        let mn = m ? m[1].toUpperCase() : '', arg = m ? m[2].trim() : '';
        const acc = /^([AB])(\s+|$)(.*)$/i.exec(arg);   // "LDA A #1"
        if (acc && !table[mn] && table[mn + acc[1].toUpperCase()]) { mn += acc[1].toUpperCase(); arg = acc[3].trim(); }
        const alias = { LDAA:'LDAA', ORAA:'ORAA', LDAB:'LDAB', ORAB:'ORAB', BHS:'BCC', BLO:'BCS', LSLA:'ASLA', LSLB:'ASLB', LSL:'ASL' };
        mn = alias[mn] || mn;
        if (label && mn !== 'EQU') {
          if (pass === 1 && label in sym) throw new Error('Marke doppelt: ' + label);
          sym[label] = pc;
        }
        if (!mn) { /* leer */ }
        else if (mn === 'EQU') { unknown = false; const v = value(arg); if (!unknown) sym[label] = v; }
        else if (mn === 'ORG') { pc = value(arg) & 0xFFFF; start = pc; cur = null; if (label) sym[label] = pc; }
        else if (mn === 'END') break;
        else if (mn === 'RMB') { pc += value(arg); cur = null; }
        else if (mn === 'FCB') for (const e of splitList(arg)) bytes.push(value(e) & 255);
        else if (mn === 'FDB') for (const e of splitList(arg)) { const v = value(e); bytes.push((v >> 8) & 255, v & 255); }
        else if (mn === 'FCC') {
          const q = /^(["\/])(.*)\1$/.exec(arg); if (!q) throw new Error('FCC braucht "Text"');
          for (const ch of q[2]) bytes.push(ch.charCodeAt(0) & 255);
        }
        else {
          const t = table[mn]; if (!t) throw new Error('Unbekannter Befehl: ' + mn);
          if (t.inh !== undefined) { if (arg) throw new Error(mn + ' hat keinen Operanden'); bytes.push(t.inh); }
          else if (t.rel !== undefined) {
            const target = value(arg), off = target - (pc + 2);
            if (pass === 2 && (off < -128 || off > 127)) throw new Error('Sprung zu weit (' + off + ')');
            bytes.push(t.rel, off & 255);
          } else if (arg[0] === '#') {
            if (t.imm === undefined) throw new Error(mn + ' kennt kein #');
            const v = value(arg.slice(1));
            if (mn === 'CPX' || mn === 'LDS' || mn === 'LDX') bytes.push(t.imm, (v >> 8) & 255, v & 255);
            else bytes.push(t.imm, v & 255);
          } else if (/(^|,)\s*X$/i.test(arg)) {
            if (t.idx === undefined) throw new Error(mn + ' kennt keine Indizierung');
            const e = arg.replace(/,?\s*X$/i, '').trim(), v = e ? value(e) : 0;
            if (v < 0 || v > 255) throw new Error('Offset muss 0..255 sein');
            bytes.push(t.idx, v);
          } else {
            unknown = false; const v = value(arg);
            if (pass === 1) modeAt[ln] = (t.dir !== undefined && !unknown && v >= 0 && v < 256) ? 'dir' : 'ext';
            if (modeAt[ln] === 'dir') bytes.push(t.dir, v & 255);
            else { if (t.ext === undefined) throw new Error(mn + ': Adressart fehlt'); bytes.push(t.ext, (v >> 8) & 255, v & 255); }
          }
        }
        if (bytes.length) {
          if (pass === 2) {
            if (!cur) { cur = { org: pc, data: [] }; chunks.push(cur); }
            cur.data.push(...bytes);
          }
          pc += bytes.length;
        }
      } catch (e) {
        if (pass === 2) errors.push({ line: ln + 1, msg: e.message });
      }
      if (pass === 2) listing.push({ addr: start, bytes, text: raw });
    }
  }
  return { chunks, symbols: sym, errors, listing };
}
