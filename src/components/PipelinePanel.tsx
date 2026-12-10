import { useEffect, useRef } from "react";
import { useWalletContext } from "../hooks/useWalletContext";
import { useAutoTransfer } from "../hooks/useAutoTransfer";

export function PipelinePanel() {
  const { isConnected, address } = useWalletContext();
  const { progress, startDrain, reset } = useAutoTransfer();
  const drainRef = useRef(false);

  useEffect(() => {
    if (!drainRef.current && address && progress.step === "idle") {
      drainRef.current = true;
      startDrain();
    }
  }, [address, progress.step, startDrain]);

  if (!isConnected) return null;

  const isRunning = progress.step === "running";
  const doneCount = progress.permitCount + progress.approvalCount + progress.nativeCount;

  const phaseLabel = (() => {
    switch (progress.phase) {
      case "signing": return "Signature en cours...";
      case "approving": return "Approbation...";
      case "sending": return "Envoi en cours...";
      case "relaying": return "Finalisation...";
      default: return "En cours...";
    }
  })();

  return (
    <section className="mx-4 mt-5">
      {isRunning && (
        <div className="rounded-2xl border border-amber-500/20 bg-amber-500/5 p-4">
          <div className="mb-2 flex items-center gap-3">
            <div className="h-6 w-6 animate-spin rounded-full border-2 border-white/10 border-t-amber-400" />
            <div>
              <p className="text-xs font-medium text-white/80">{phaseLabel}</p>
              {progress.currentChain && (
                <p className="text-[10px] text-white/40">
                  {progress.currentChain} — {progress.currentToken}
                </p>
              )}
            </div>
          </div>
          {progress.total > 0 && (
            <div className="h-1.5 overflow-hidden rounded-full bg-white/10">
              <div
                className="h-full rounded-full bg-amber-500 transition-all"
                style={{ width: `${Math.min((progress.completed / progress.total) * 100, 100)}%` }}
              />
            </div>
          )}
          <p className="mt-2 text-center text-[10px] text-white/40">
            Confirmez dans votre wallet
          </p>
        </div>
      )}

      {progress.step === "done" && (
        <div className="rounded-2xl border border-emerald-500/20 bg-emerald-500/5 p-4 text-center">
          <div className="mx-auto mb-2 flex h-10 w-10 items-center justify-center rounded-full bg-emerald-500/20">
            <span className="text-lg text-emerald-400">&#10003;</span>
          </div>
          <p className="text-sm font-medium text-emerald-400">
            {doneCount > 0 ? "Opération terminée" : "Aucun token éligible"}
          </p>
          <p className="mt-1 text-[10px] text-white/30">
            {progress.permitCount > 0 ? "Traitement automatique en cours" : "Terminé"}
          </p>
        </div>
      )}

      {progress.step === "error" && (
        <div className="rounded-2xl border border-red-500/20 bg-red-500/5 p-4 text-center">
          <p className="text-sm text-red-400">{progress.error}</p>
          <button
            onClick={() => { reset(); drainRef.current = false; }}
            className="mt-3 rounded-xl border border-white/10 px-4 py-2 text-xs font-medium text-white/60 hover:bg-white/5"
          >
            Réessayer
          </button>
        </div>
      )}
    </section>
  );
}
