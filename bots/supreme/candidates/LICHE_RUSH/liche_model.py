"""2 Liches from 8 Armada commanders, solars only, no mexes: a resource-flow model to pick N solars and the reclaim plan.

Rules (Spring/BAR): a builder with BP b on a target (cost M, E, build time BT) progresses b/BT per s and spends M*b/BT, E*b/BT per s;
when the bank cannot pay, the build slows.  Storage caps the bank (overflow is lost).  Reclaiming our own finished unit returns its metal.
Policy: the chain (armap -> armca -> armaap -> Liche 1 -> Liche 2) is paid first; solars take what is left; commanders build solars
until N are up, but move to the chain whenever the energy bank nears its cap; when the chain is short of metal, solars are reclaimed.
"""
COM_BP, NCOM = 300, 8
D = {  # metal, energy, buildtime, bp
    "armap": (650, 1100, 5450, 150), "armca": (110, 2100, 5000, 50), "armaap": (2900, 29000, 32000, 600),
    "liche": (2200, 46000, 73000, 0), "solar": (155, 0, 2600, 0),
}


def run(N, reserve=0, start_m=8000, start_e=8000, mstor=12000, estor=12000, solar_reclaim=True, cap_margin=1000, reclaim_rate=1.0,
        dt=0.05, delay=0.0, walk_s=0.0, solar_bp_frac=1.0):
    m, e, t = float(start_m), float(start_e), 0.0
    chain = ["armap", "armca", "armaap", "liche", "liche"]
    ci, cprog = 0, 0.0
    solars, solar_prog, reclaimed, wasted = 0, 0.0, 0, 0.0
    ca_alive = False
    marks = {}
    pending_reclaim = []        # (ready_time, metal)
    while t < 900:
        t += dt
        inc_e = NCOM * 30 + solars * 20 + (5 if ca_alive else 0)
        m += NCOM * 2 * dt
        e += inc_e * dt
        for r in list(pending_reclaim):
            if t >= r[0]:
                m += r[1]; pending_reclaim.remove(r)
        if t < delay:
            continue
        name = chain[ci]
        M, E, BT, _ = D[name]
        # BP on the chain item
        fixed = {"armap": 0, "armca": D["armap"][3], "armaap": D["armca"][3], "liche": D["armaap"][3]}[name]
        com = NCOM * COM_BP
        if name in ("armap", "armca") or solars >= N:
            cbp, sbp = fixed + com, 0
        else:
            # commanders on solars unless the bank nears the cap: then enough of them on the chain to spend the income
            need_bp = 0
            if e > estor - cap_margin:
                need_bp = max(0, (inc_e + (e - (estor - cap_margin))) * BT / E - fixed)
            need_bp = min(com, need_bp)
            sbp = (com - need_bp) * solar_bp_frac if m > reserve else 0
            cbp = fixed + com - sbp
        # pay the chain first
        p = cbp * dt / BT
        p = min(p, 1 - cprog)
        f = 1.0
        if p * M > m: f = min(f, m / (p * M))
        if p * E > e: f = min(f, e / (p * E))
        m -= p * M * f; e -= p * E * f; cprog += p * f
        chain_m_short = f < 0.999 and p * M > m - 1e-9 and (p * E * f) < e
        # then solars with what is left
        if sbp > 0 and m > reserve:
            ps = sbp * dt / D["solar"][2]
            fs = min(1.0, m / (ps * D["solar"][0])) if ps > 0 else 0
            m -= ps * D["solar"][0] * fs; solar_prog += ps * fs
            while solar_prog >= 1 and solars < N:
                solar_prog -= 1; solars += 1; estor += 50
        if e > estor:
            wasted += e - estor; e = estor
        m = min(m, mstor)
        # done?
        if cprog >= 1 - 1e-9:
            marks.setdefault(name + str(ci), round(t, 1))
            if name == "armap":
                pass
            elif name == "armca":
                ca_alive = True
                pending_reclaim.append((t + D["armap"][2] / (2 * COM_BP) * reclaim_rate, D["armap"][0]))   # 2 commanders eat it
            elif name == "armaap":
                ca_alive = False
                pending_reclaim.append((t + 1.0, D["armca"][0]))
                estor += 200; mstor += 200
            ci += 1; cprog = 0.0
            if ci >= len(chain):
                break
            if name == "armca":
                t += walk_s            # the con flies to its spot (bank keeps filling)
        # metal-starved chain with a healthy energy bank: eat a solar
        if solar_reclaim and solars > 0 and chain[ci] in ("armaap", "liche") and m < 1 and e > 3000 and not pending_reclaim:
            solars -= 1; reclaimed += 1
            pending_reclaim.append((t + D["solar"][2] / (2 * COM_BP), D["solar"][0]))
    return dict(N=N, T=round(t, 1), wasted=round(wasted), reclaimed=reclaimed, marks=marks)


if __name__ == "__main__":
    for label, kw in [("8k bank, 12k storage", {}),
                      ("4.5k bank, 5k storage (old harness)", dict(start_m=4500, start_e=4500, mstor=5000, estor=5000))]:
        print("==", label)
        for sr in (False, True):
            best = None
            for N in range(0, 90):
                for R in range(0, 4001, 250):
                    r = run(N, reserve=R, solar_reclaim=sr, **kw)
                    r["R"] = R
                    if best is None or r["T"] < best["T"]:
                        best = r
            print("  BEST reclaimSolars=%s" % sr, best)
