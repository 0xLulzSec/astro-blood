#!/usr/bin/env python3
"""Head-to-head benchmark: astro-blood vs Astro, Next (SSG), Nuxt
(prerender), Hugo, Eleventy. Equivalent content in every site:
home with a counter starting at 0, /about, /blog/hello-astro-blood,
all prerendered/static. Same load generator (load.py: 32 keep-alive
connections), interleaved rounds, median reported.

Usage: python3 bench/run_bench.py [--skip-build] [--dur 5] [--rounds 3]
Writes bench/results.json and prints a markdown table.

astro-blood builds through its own CLI (scripts/astro-blood.sh
build bench, cached native CLI binary + compile cache, like
Hugo's prebuilt binary / installed node_modules for the JS
frameworks). For honesty the harness also records
force_build_s (ASTRO_FORCE_BUILD=1: rehash + content-addressed
binary-cache restore of the previously built stamp),
force_compile_s (same with ASTRO_NO_BINARY_CACHE=1: the real
native recompile, warm Blood store), direct_build_s (raw
`blood build` +
prerender, bypassing the CLI compile cache), static_build_s
(mode=static template site bench-static/, byte-identical dist,
rendered by the CLI binary with no site compile), and
cold_build_s / cold_static_build_s (fresh HOME = clean Blood
store, no cached CLI/server binaries: the first build on a
clean machine), median of 3 where repeated.
"""
import argparse, json, os, re, shutil, signal, statistics, subprocess
import sys, time, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BENCH = os.path.join(ROOT, "bench")
SITES = os.path.join(ROOT, "bench-sites")
BLOOD = os.path.expanduser("~/.blood/bin/blood")
ENV = {**os.environ, "NODE_OPTIONS": "--max-old-space-size=1536",
       "PATH": os.path.expanduser("~/.blood/bin") + ":" + os.environ["PATH"]}

# name -> dict(build=[cmd...], clean=[paths], dist=path, home_html=path,
#              js_root=path for resolving /src.js, serve=(cmd,cwd,env), port)
FW = {
    "astro-blood": dict(
        build=[["scripts/astro-blood.sh", "build", "bench"]],
        build_cwd=ROOT, clean=["bench/dist"],
        dist="bench/dist", home_html="bench/dist/index.html", js_root="bench/dist",
        serve=([".astro-cache/astro-blood-server-bench-main"], ROOT,
               {"PORT": "14401", "WORKERS": "8"}),
        port=14401),
    "Astro": dict(
        build=[["./node_modules/.bin/astro", "build"]],
        build_cwd=f"{SITES}/astro", clean=["bench-sites/astro/dist"],
        dist="bench-sites/astro/dist", home_html="bench-sites/astro/dist/client/index.html",
        js_root="bench-sites/astro/dist/client",
        serve=(["node", "dist/server/entry.mjs"], f"{SITES}/astro",
               {"HOST": "127.0.0.1", "PORT": "14402"}),
        port=14402),
    "Next SSG": dict(
        build=[["./node_modules/.bin/next", "build"]],
        build_cwd=f"{SITES}/next", clean=["bench-sites/next/.next"],
        dist="bench-sites/next/.next", home_html="bench-sites/next/.next/server/pages/index.html",
        js_root="bench-sites/next/.next",
        serve=(["./node_modules/.bin/next", "start", "-p", "14403",
                "-H", "127.0.0.1"], f"{SITES}/next", {}),
        port=14403),
    "Nuxt SSG": dict(
        build=[["./node_modules/.bin/nuxt", "build"]],
        build_cwd=f"{SITES}/nuxt", clean=["bench-sites/nuxt/.output", "bench-sites/nuxt/.nuxt"],
        dist="bench-sites/nuxt/.output", home_html="bench-sites/nuxt/.output/public/index.html",
        js_root="bench-sites/nuxt/.output/public",
        serve=(["node", ".output/server/index.mjs"], f"{SITES}/nuxt",
               {"HOST": "127.0.0.1", "PORT": "14404", "NITRO_PORT": "14404"}),
        port=14404),
    "Hugo": dict(
        build=[["./hugo", "--cleanDestinationDir"]],
        build_cwd=f"{SITES}/hugo", clean=["bench-sites/hugo/public"],
        dist="bench-sites/hugo/public", home_html="bench-sites/hugo/public/index.html",
        js_root="bench-sites/hugo/public",
        serve=(["./hugo", "server", "--port", "14405", "--bind", "127.0.0.1",
                "--disableLiveReload"], f"{SITES}/hugo", {}),
        port=14405),
    "Eleventy": dict(
        build=[["./node_modules/.bin/eleventy"]],
        build_cwd=f"{SITES}/eleventy", clean=["bench-sites/eleventy/_site"],
        dist="bench-sites/eleventy/_site", home_html="bench-sites/eleventy/_site/index.html",
        js_root="bench-sites/eleventy/_site",
        serve=(["./node_modules/.bin/eleventy", "--serve", "--port=14406"],
               f"{SITES}/eleventy", {}),
        port=14406),
}
ENDPOINTS = ["/", "/about", "/blog/hello-astro-blood"]
# Hugo/Eleventy dev servers canonicalise to trailing-slash URLs
# (301 otherwise); measure their canonical path, note it in results.
SLASH = {"Hugo", "Eleventy"}
def ep_path(name, ep):
    return ep + "/" if name in SLASH and ep != "/" else ep


def run(cmd, cwd, env=None, timeout=900):
    t0 = time.monotonic()
    r = subprocess.run(cmd, cwd=cwd, env={**ENV, **(env or {})},
                       capture_output=True, text=True, timeout=timeout)
    dt = time.monotonic() - t0
    if r.returncode != 0:
        print(f"FAIL {cmd} in {cwd}\n{r.stdout[-2000:]}\n{r.stderr[-2000:]}",
              file=sys.stderr)
        raise SystemExit(1)
    return dt


def dir_size(path):
    total = 0
    for dp, _, files in os.walk(path):
        for f in files:
            fp = os.path.join(dp, f)
            if not os.path.islink(fp):
                total += os.path.getsize(fp)
    return total


def home_js(fw):
    html = open(os.path.join(ROOT, fw["home_html"]), encoding="utf-8",
                errors="replace").read()
    total = 0
    for m in re.finditer(r"<script([^>]*)>(.*?)</script>", html, re.S):
        attrs, body = m.groups()
        src = re.search(r'src="([^"]+)"', attrs)
        if src:
            p = src.group(1).split("?")[0].lstrip("/")
            if p.startswith("_next/"):  # Next serves .next/ at /_next/
                p = p[len("_next/"):]
            fp = os.path.join(ROOT, fw["js_root"], p)
            if os.path.exists(fp):
                total += os.path.getsize(fp)
            else:
                print(f"  warn: js src not found {fp}", file=sys.stderr)
        else:
            total += len(body.encode())
    return total, len(html.encode())


def fetch(port, path):
    with urllib.request.urlopen(f"http://127.0.0.1:{port}{path}",
                                timeout=10) as r:
        return r.status, r.read()


def wait_up(port, timeout=60):
    t0 = time.monotonic()
    while time.monotonic() - t0 < timeout:
        try:
            status, _ = fetch(port, "/")
            if status == 200:
                return time.monotonic() - t0
        except Exception:
            time.sleep(0.02)
    raise SystemExit(f"port {port} never came up")


def start(fw):
    cmd, cwd, env = fw["serve"]
    return subprocess.Popen(cmd, cwd=cwd, env={**ENV, **env},
                            stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                            start_new_session=True)


def stop(proc):
    try:
        os.killpg(proc.pid, signal.SIGTERM)
        proc.wait(timeout=10)
    except Exception:
        try:
            os.killpg(proc.pid, signal.SIGKILL)
        except Exception:
            pass


def rss_tree(pid):
    """Sum RSS (bytes) of pid and descendants via /proc."""
    kids = {}
    for p in os.listdir("/proc"):
        if not p.isdigit():
            continue
        try:
            stat = open(f"/proc/{p}/stat").read().rsplit(") ", 1)[1].split()
            kids.setdefault(int(stat[1]), []).append(int(p))
        except Exception:
            pass
    total, stack = 0, [pid]
    while stack:
        cur = stack.pop()
        stack += kids.get(cur, [])
        try:
            for line in open(f"/proc/{cur}/status"):
                if line.startswith("VmRSS:"):
                    total += int(line.split()[1]) * 1024
        except Exception:
            pass
    return total


def load(port, path, dur):
    out = subprocess.run([sys.executable, f"{BENCH}/load.py", str(port),
                          path, str(dur)], capture_output=True, text=True,
                         timeout=dur + 60)
    rps, p50, p99, errs, n = out.stdout.split()
    return dict(rps=float(rps), p50=float(p50), p99=float(p99),
                errors=int(errs), requests=int(n))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--skip-build", action="store_true")
    ap.add_argument("--dur", type=float, default=5)
    ap.add_argument("--rounds", type=int, default=3)
    args = ap.parse_args()
    results = {name: {} for name in FW}

    if not args.skip_build:
        # astro-blood honesty extras: full recompile + raw
        # blood build/prerender without the CLI compile cache.
        fw = FW["astro-blood"]
        # Cold builds first (they delete the cached binaries the
        # warm measurements below then rebuild).
        def cold_build(site):
            home = "/tmp/astro-blood-cold-home"
            shutil.rmtree(home, ignore_errors=True)
            os.makedirs(home)
            shutil.rmtree(os.path.join(ROOT, ".astro-cache"),
                          ignore_errors=True)
            shutil.rmtree(os.path.join(ROOT, site, "dist"),
                          ignore_errors=True)
            return run(["scripts/astro-blood.sh", "build", site],
                       ROOT, {"HOME": home})
        for key, site in [("cold_build_s", "bench"),
                          ("cold_static_build_s", "bench-static")]:
            results["astro-blood"][key] = round(cold_build(site), 3)
            print(f"astro-blood: {key} {results['astro-blood'][key]}s")
        static_times = []
        for _ in range(3):
            shutil.rmtree(os.path.join(ROOT, "bench-static/dist"),
                          ignore_errors=True)
            static_times.append(run(
                ["scripts/astro-blood.sh", "build", "bench-static"], ROOT))
        results["astro-blood"]["static_build_s"] = round(
            statistics.median(static_times), 3)
        results["astro-blood"]["static_build_runs"] = [
            round(t, 3) for t in static_times]
        print(f"astro-blood: static build median "
              f"{results['astro-blood']['static_build_s']}s {static_times}")
        for c in fw["clean"]:
            shutil.rmtree(os.path.join(ROOT, c), ignore_errors=True)
        results["astro-blood"]["force_build_s"] = round(
            run(["scripts/astro-blood.sh", "build", "bench"], ROOT,
                {"ASTRO_FORCE_BUILD": "1"}), 3)
        print(f"astro-blood: force build {results['astro-blood']['force_build_s']}s")
        results["astro-blood"]["force_compile_s"] = round(
            run(["scripts/astro-blood.sh", "build", "bench"], ROOT,
                {"ASTRO_FORCE_BUILD": "1",
                 "ASTRO_NO_BINARY_CACHE": "1"}), 3)
        print(f"astro-blood: force compile {results['astro-blood']['force_compile_s']}s")
        direct = []
        for _ in range(3):
            for c in fw["clean"]:
                shutil.rmtree(os.path.join(ROOT, c), ignore_errors=True)
            t = run([BLOOD, "build", "bench.main", "-o", "/tmp/bench-blood-direct"], ROOT)
            t += run(["/tmp/bench-blood-direct"], ROOT,
                     {"PRERENDER": "1", "DIST_DIR": "bench/dist"})
            direct.append(t)
        results["astro-blood"]["direct_build_s"] = round(statistics.median(direct), 3)
        results["astro-blood"]["direct_build_runs"] = [round(t, 3) for t in direct]
        print(f"astro-blood: direct build median "
              f"{results['astro-blood']['direct_build_s']}s {direct}")
        for name, fw in FW.items():
            times = []
            for _ in range(3):
                for c in fw["clean"]:
                    shutil.rmtree(os.path.join(ROOT, c), ignore_errors=True)
                t = 0.0
                for cmd in fw["build"]:
                    t += run(cmd, fw["build_cwd"], fw.get("build_env"))
                times.append(t)
            results[name]["build_s"] = round(statistics.median(times), 3)
            results[name]["build_runs"] = [round(t, 3) for t in times]
            print(f"{name}: build median {results[name]['build_s']}s {times}")

    for name, fw in FW.items():
        js, html_bytes = home_js(fw)
        results[name]["home_js_bytes"] = js
        results[name]["home_html_bytes"] = html_bytes
        results[name]["dist_bytes"] = dir_size(os.path.join(ROOT, fw["dist"]))

    # Cold start: spawn -> first 200, 3 tries, sequential.
    for name, fw in FW.items():
        times = []
        for _ in range(3):
            proc = start(fw)
            try:
                times.append(wait_up(fw["port"]))
            finally:
                stop(proc)
                time.sleep(0.3)
        results[name]["cold_start_s"] = round(statistics.median(times), 3)
        print(f"{name}: cold start median {results[name]['cold_start_s']}s")

    # Serving: all up, content check, warmup, interleaved rounds.
    procs = {name: start(fw) for name, fw in FW.items()}
    try:
        for name, fw in FW.items():
            wait_up(fw["port"])
            for ep in ENDPOINTS:
                status, body = fetch(fw["port"], ep_path(name, ep))
                assert status == 200, (name, ep, status)
                if ep == "/":
                    assert b"Count:" in body and b"<h1>Home</h1>" in body, name
            results[name]["rss_bytes"] = rss_tree(procs[name].pid)
            load(fw["port"], "/", 2)  # warmup
        names = list(FW)
        for ep in ENDPOINTS:
            per = {n: [] for n in names}
            for rnd in range(args.rounds):
                order = names[rnd % len(names):] + names[:rnd % len(names)]
                for name in order:
                    per[name].append(load(FW[name]["port"], ep_path(name, ep), args.dur))
                    print(f"{ep} r{rnd} {name}: {per[name][-1]}")
            for name in names:
                runs = per[name]
                results[name].setdefault("serve", {})[ep] = dict(
                    rps=round(statistics.median(r["rps"] for r in runs)),
                    p50=round(statistics.median(r["p50"] for r in runs), 1),
                    p99=round(statistics.median(r["p99"] for r in runs), 1),
                    errors=sum(r["errors"] for r in runs),
                    runs=runs)
        for name in names:  # RSS again after load
            results[name]["rss_bytes_after_load"] = rss_tree(procs[name].pid)
    finally:
        for proc in procs.values():
            stop(proc)

    with open(f"{BENCH}/results.json", "w") as f:
        json.dump(results, f, indent=1)
    print(json.dumps(results, indent=1))


if __name__ == "__main__":
    main()
