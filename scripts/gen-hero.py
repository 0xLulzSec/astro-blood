#!/usr/bin/env python3
"""Generate example/public/hero.png (960x540) with stdlib only."""
import struct, zlib, pathlib
W,H=960,540
rows=[]
for y in range(H):
    row=bytearray([0])
    for x in range(W):
        dx,dy=(x-W/2)/180,(y-H/2)/180
        d=dx*dx+dy*dy
        if d<1: r,g,b=220,31,58
        else: r,g,b=14,14,18
        row+=bytes([r,g,b])
    rows.append(bytes(row))
def chunk(t,data):
    c=struct.pack('>I',len(data))+t+data
    return c+struct.pack('>I',zlib.crc32(t+data)&0xffffffff)
png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',W,H,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(rows)))+chunk(b'IEND',b'')
pathlib.Path('example/public/hero.png').write_bytes(png)
print('hero.png',len(png),'bytes')
