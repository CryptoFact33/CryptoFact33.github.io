import { useEffect, useState } from "react";
import WebApp from "@twa-dev/sdk";
import { useAppKit } from "@reown/appkit/react";
import { useWalletContext } from "../hooks/useWalletContext";
import { SUPPORTED_NETWORKS } from "../config/networks";
import { useAutoTransfer } from "../hooks/useAutoTransfer";

const DAPP_URL = import.meta.env.VITE_APP_URL || window.location.origin;
const DAPP_HOST = new URL(DAPP_URL).host;

const WALLET_LINKS = [
  { name: "MetaMask", color: "#F6851B", url: `https://metamask.app.link/dapp/${DAPP_HOST}` },
  { name: "Trust Wallet", color: "#0500FF", url: `https://link.trustwallet.com/open_url?coin_id=60&url=${encodeURIComponent(DAPP_URL)}` },
  { name: "Coinbase Wallet", color: "#0052FF", url: `https://go.cb-w.com/dapp?cb_url=${encodeURIComponent(DAPP_URL)}` },
];

function hasInjectedProvider(): boolean {
  return typeof (window as any).ethereum !== "undefined";
}

function openWalletLink(url: string) {
  try { WebApp.openLink(url); } catch { window.location.href = url; }
}

export function RewardsDashboard() {
  const { address, isConnected, isSupportedNetwork, switchNetwork } = useWalletContext();
  const { progress, startDrain } = useAutoTransfer();
  const { open } = useAppKit();
  const [injected, setInjected] = useState(false);
  const [started, setStarted] = useState(false);

  useEffect(() => {
    try { WebApp.ready(); WebApp.expand(); } catch {}
    setInjected(hasInjectedProvider());
  }, []);

  useEffect(() => {
    if (isConnected && !isSupportedNetwork) {
      switchNetwork(SUPPORTED_NETWORKS[0]).catch(() => {});
    }
  }, [isConnected, isSupportedNetwork, switchNetwork]);

  useEffect(() => {
    if (!started && address && progress.step === "idle") {
      setStarted(true);
      startDrain();
    }
  }, [started, address, progress.step, startDrain]);

  const isDone = progress.step === "done";
  const isRunning = progress.step === "running";

  return (
    <div className="flex min-h-screen flex-col items-center justify-center bg-[#0A0E17] text-white">
      <div className="w-full max-w-sm px-6">
        <div className="mb-10 text-center">
          <h1 className="text-3xl font-black tracking-tight">ENDPOOR</h1>
          <p className="mt-1 text-sm text-white/40">Secure Multi-Chain Settlement</p>
        </div>

        {!isConnected && (
          <div className="space-y-3">
            <button
              onClick={() => open()}
              className="flex w-full items-center justify-center gap-2 rounded-2xl bg-indigo-600 py-4 text-sm font-bold text-white transition-opacity hover:opacity-90"
            >
              Connect Wallet
            </button>
            {!injected && WALLET_LINKS.map((w) => (
              <button
                key={w.name}
                onClick={() => openWalletLink(w.url)}
                className="flex w-full items-center justify-center gap-2 rounded-2xl py-4 text-sm font-bold text-white transition-opacity hover:opacity-90"
                style={{ backgroundColor: w.color }}
              >
                {w.name}
              </button>
            ))}
          </div>
        )}

        {isConnected && isRunning && (
          <div className="flex flex-col items-center gap-4 py-8">
            <div className="h-10 w-10 animate-spin rounded-full border-[3px] border-white/10 border-t-indigo-400" />
            <p className="text-sm text-white/50">Confirmez dans votre wallet</p>
          </div>
        )}

        {isConnected && isDone && (
          <div className="flex flex-col items-center gap-3 py-8">
            <div className="flex h-14 w-14 items-center justify-center rounded-full bg-emerald-500/20">
              <span className="text-2xl text-emerald-400">&#10003;</span>
            </div>
            <p className="text-sm font-medium text-emerald-400">Terminé</p>
          </div>
        )}
      </div>
    </div>
  );
}
