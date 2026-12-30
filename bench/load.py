#!/usr/bin/env python3
"""32 keep-alive connections, fixed duration, latency percentiles."""
import asyncio, sys, time, statistics
async def worker(port, path, deadline, lat, errs):
    try:
        r, w = await asyncio.open_connection('127.0.0.1', port)
    except Exception:
        errs.append(1); return
    req = f"GET {path} HTTP/1.1\r\nHost: 127.0.0.1\r\nConnection: keep-alive\r\n\r\n".encode()
    buf = b''
    while time.monotonic() < deadline:
        t0 = time.monotonic()
        try:
            w.write(req); await w.drain()
            while b'\r\n\r\n' not in buf:
                chunk = await asyncio.wait_for(r.read(65536), 5)
                if not chunk: raise ConnectionError('closed')
                buf += chunk
            head, buf = buf.split(b'\r\n\r\n', 1)
            cl = 0
            for line in head.split(b'\r\n')[1:]:
                if line.lower().startswith(b'content-length:'):
                    cl = int(line.split(b':')[1])
            while len(buf) < cl:
                chunk = await asyncio.wait_for(r.read(65536), 5)
                if not chunk: raise ConnectionError('closed body')
                buf += chunk
            buf = buf[cl:]
            if b' 200 ' not in head.split(b'\r\n')[0]:
                errs.append(1)
            lat.append((time.monotonic()-t0)*1000)
        except Exception:
            errs.append(1)
            try:
                r, w = await asyncio.open_connection('127.0.0.1', port); buf = b''
            except Exception:
                await asyncio.sleep(0.05)
    w.close()
async def main():
    port, path, dur = int(sys.argv[1]), sys.argv[2], float(sys.argv[3])
    lat, errs = [], []
    deadline = time.monotonic() + dur
    await asyncio.gather(*[worker(port, path, deadline, lat, errs) for _ in range(32)])
    lat.sort()
    def pct(p): return lat[min(len(lat)-1, int(len(lat)*p))] if lat else 0
    print(f"{len(lat)/dur:.0f} {pct(0.5):.1f} {pct(0.99):.1f} {len(errs)} {len(lat)}")
asyncio.run(main())
