import { useState, useEffect, useCallback } from "react";

interface Particle {
  id: number;
  x: number;
  y: number;
}

const MAX_ENERGY = 1000;
const REGEN = 3;

export function TapGame() {
  const [score, setScore] = useState(0);
  const [energy, setEnergy] = useState(MAX_ENERGY);
  const [particles, setParticles] = useState<Particle[]>([]);
  const [pressed, setPressed] = useState(false);

  useEffect(() => {
    const iv = setInterval(
      () => setEnergy((e) => Math.min(MAX_ENERGY, e + REGEN)),
      1000,
    );
    return () => clearInterval(iv);
  }, []);

  const tap = useCallback(
    (e: React.MouseEvent | React.TouchEvent) => {
      e.preventDefault();
      if (energy < 1) return;
      const p = "touches" in e ? e.touches[0] : e;
      const r = e.currentTarget.getBoundingClientRect();
      setScore((s) => s + 1);
      setEnergy((en) => en - 1);
      const id = performance.now();
      setParticles((ps) => [
        ...ps,
        { id, x: p.clientX - r.left, y: p.clientY - r.top },
      ]);
      setTimeout(
        () => setParticles((ps) => ps.filter((pt) => pt.id !== id)),
        700,
      );
      setPressed(true);
      setTimeout(() => setPressed(false), 80);
    },
    [energy],
  );

  const pct = Math.round((energy / MAX_ENERGY) * 100);

  return (
    <div style={S.root}>
      <style>{`@keyframes ep-float{0%{opacity:1;transform:translate(-50%,-50%)}100%{opacity:0;transform:translate(-50%,-100px) scale(1.4)}}`}</style>

      <div style={S.top}>
        <span style={S.lvl}>Lv.{Math.floor(score / 100) + 1}</span>
        <span style={S.pts}>
          <span style={{ marginRight: 6 }}>⛏</span>
          {score.toLocaleString()}
        </span>
      </div>

      <div
        onMouseDown={tap}
        onTouchStart={tap}
        style={{ ...S.area, transform: pressed ? "scale(0.93)" : "scale(1)" }}
      >
        <div style={S.coin}>
          <span style={S.sym}>$</span>
        </div>
        {particles.map((p) => (
          <span key={p.id} style={{ ...S.pop, left: p.x, top: p.y }}>
            +1
          </span>
        ))}
      </div>

      <div style={S.barWrap}>
        <div style={S.barLabel}>
          ⚡ {energy}/{MAX_ENERGY}
        </div>
        <div style={S.track}>
          <div
            style={{
              height: "100%",
              borderRadius: 5,
              width: `${pct}%`,
              background:
                pct > 20
                  ? "linear-gradient(90deg,#6366f1,#818cf8)"
                  : "#ef4444",
              transition: "width .3s",
            }}
          />
        </div>
      </div>
    </div>
  );
}

const S: Record<string, React.CSSProperties> = {
  root: {
    display: "flex",
    flexDirection: "column",
    alignItems: "center",
    justifyContent: "center",
    minHeight: "100vh",
    background: "#0A0E17",
    color: "#fff",
    userSelect: "none",
    WebkitUserSelect: "none" as any,
    touchAction: "manipulation",
    overflow: "hidden",
    fontFamily: "system-ui, -apple-system, sans-serif",
  },
  top: {
    display: "flex",
    alignItems: "center",
    gap: 10,
    marginBottom: 36,
  },
  lvl: {
    fontSize: 13,
    fontWeight: 600,
    color: "#818cf8",
    background: "rgba(99,102,241,.15)",
    padding: "4px 10px",
    borderRadius: 8,
  },
  pts: { fontSize: 36, fontWeight: 900 },
  area: {
    position: "relative",
    width: 220,
    height: 220,
    cursor: "pointer",
    transition: "transform .08s",
  },
  coin: {
    width: "100%",
    height: "100%",
    borderRadius: "50%",
    background:
      "radial-gradient(circle at 38% 38%,#FFE066,#FFD700,#DAA520,#B8860B)",
    boxShadow:
      "0 8px 32px rgba(255,215,0,.25), inset 0 -6px 16px rgba(0,0,0,.25), inset 0 2px 8px rgba(255,255,255,.3)",
    display: "flex",
    alignItems: "center",
    justifyContent: "center",
    border: "3px solid rgba(255,215,0,.3)",
  },
  sym: {
    fontSize: 72,
    fontWeight: 900,
    color: "#8B6914",
    textShadow: "0 2px 4px rgba(0,0,0,.2)",
  },
  pop: {
    position: "absolute" as const,
    fontSize: 22,
    fontWeight: 800,
    color: "#FFD700",
    pointerEvents: "none" as const,
    animation: "ep-float .7s ease-out forwards",
    textShadow: "0 1px 4px rgba(0,0,0,.5)",
  },
  barWrap: { marginTop: 36, width: 220, textAlign: "center" as const },
  barLabel: {
    fontSize: 13,
    color: "rgba(255,255,255,.45)",
    marginBottom: 8,
  },
  track: {
    width: "100%",
    height: 10,
    background: "rgba(255,255,255,.08)",
    borderRadius: 5,
    overflow: "hidden" as const,
  },
};
