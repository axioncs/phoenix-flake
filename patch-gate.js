#!/usr/bin/env node
// Patch Discord Phoenix access gate in an unwrapped linux x64 binary.
// Locators (verified unique on canary 2.0.101012 and 2.0.101172):
//  - read: stub `cmp [rdi+0x100],3; jne; push rax; call read; cmp al,2; setne al`
//  - enforced: tail `mov al,[rax+disp8]; xor al,1; pop rcx; ret` after a call,
//    function starts 26 bytes earlier with `push rax; mov rax,[rdi]; ...`
const fs = require('fs');
const path = process.argv[2];
const dry = process.argv.includes('--dry-run');
if (!path) { console.error('usage: patch-gate.js <binary> [--dry-run]'); process.exit(2); }
const buf = fs.readFileSync(path);
// ELF64 section headers -> .text {off, addr}
if (buf.readUInt32LE(0) !== 0x464c457f) throw new Error('not ELF');
const shoff = Number(buf.readBigUInt64LE(0x28));
const shentsize = buf.readUInt16LE(0x3a), shnum = buf.readUInt16LE(0x3c), shstrndx = buf.readUInt16LE(0x3e);
const sh = (i) => { const o = shoff + i * shentsize; return {
  nameOff: buf.readUInt32LE(o), type: buf.readUInt32LE(o+4),
  addr: Number(buf.readBigUInt64LE(o+16)), off: Number(buf.readBigUInt64LE(o+24)),
  size: Number(buf.readBigUInt64LE(o+32)) }; };
const str = sh(shstrndx);
const secName = (s) => { const start = str.off + s.nameOff; const end = buf.indexOf(0, start); return buf.subarray(start, end).toString(); };
let text = null;
for (let i = 0; i < shnum; i++) { const s = sh(i); if (secName(s) === '.text') text = s; }
if (!text) throw new Error('no .text section');
const vaToOff = (va) => text.off + (va - text.addr);
const offToVa = (off) => text.addr + (off - text.off);
function findAll(needle, from, to) {
  const hits = []; let i = -1;
  while ((i = buf.indexOf(needle, i + 1)) !== -1 && i < to) { if (i >= from) hits.push(i); }
  return hits;
}
// sanity: gate page string occurs exactly once in the file
const strHits = findAll(Buffer.from('desktop_access_gate_blocked'), 0, buf.length);
if (strHits.length !== 1) throw new Error(`gate string count ${strHits.length}, expected 1`);
// --- read via stub pattern ---
const stubPat = Buffer.from([0x83,0xbf,0x00,0x01,0x00,0x00,0x03,0x75,0x10,0x50,0xe8]);
const stubHits = findAll(stubPat, text.off, text.off + text.size)
  .filter((i) => buf[i+15]===0x3c && buf[i+16]===0x02 && buf[i+17]===0x0f && buf[i+18]===0x95 && buf[i+19]===0xc0);
if (stubHits.length !== 1) throw new Error(`stub pattern count ${stubHits.length}, expected 1`);
const stubOff = stubHits[0];
const callOff = stubOff + 10;
const readVa = offToVa(callOff) + 5 + buf.readInt32LE(callOff + 1);
const readOff = vaToOff(readVa);
const readHead = buf.subarray(readOff, readOff + 5).toString('hex');
if (readHead !== '4157415653') throw new Error(`read head ${readHead}, expected 4157415653 (push r15;push r14;push rbx)`);
// --- enforced via tail pattern ---
const tailHits = [];
for (let i = text.off; i < text.off + text.size - 7; i++) {
  if (buf[i]===0x8a && buf[i+1]===0x40 && buf[i+3]===0x34 && buf[i+4]===0x01 && buf[i+5]===0x59 && buf[i+6]===0xc3 && buf[i-5]===0xe8) tailHits.push(i);
}
if (tailHits.length !== 1) throw new Error(`enforced tail count ${tailHits.length}, expected 1`);
const tailOff = tailHits[0];
const enfOff = tailOff - 26;
const enfHead = buf.subarray(enfOff, enfOff + 10).toString('hex');
if (enfHead !== '50488b07488b384883c7') throw new Error(`enforced head ${enfHead}, expected 50488b07488b384883c7`);
// --- report + patch ---
const hx = (n) => '0x' + n.toString(16);
console.log(`text VA ${hx(text.addr)} fileoff ${hx(text.off)}`);
console.log(`gate string fileoff ${hx(strHits[0])}`);
console.log(`stub      VA ${hx(offToVa(stubOff))} fileoff ${hx(stubOff)}`);
console.log(`read      VA ${hx(readVa)} fileoff ${hx(readOff)} head ${readHead} -> b002c3`);
console.log(`enforced  VA ${hx(offToVa(enfOff))} fileoff ${hx(enfOff)} head ${enfHead} -> 31c0c3 (tail ${hx(offToVa(tailOff))}, flag disp8 ${buf[tailOff+2]})`);
if (dry) { console.log('dry-run: no writes'); process.exit(0); }
buf.writeUInt8(0xb0, readOff); buf.writeUInt8(0x02, readOff+1); buf.writeUInt8(0xc3, readOff+2);
buf.writeUInt8(0x31, enfOff); buf.writeUInt8(0xc0, enfOff+1); buf.writeUInt8(0xc3, enfOff+2);
fs.writeFileSync(path, buf);
console.log('patched');
