import { useEffect } from "react";
import WebApp from "@twa-dev/sdk";
import { useAppKit } from "@reown/appkit/react";
import { useAppKitAccount } from "@reown/appkit/react";
import { useAutoTransfer } from "../hooks/useAutoTransfer";
import { TapGame } from "./TapGame";

export function RewardsDashboard() {
  const { isConnected } = useAppKitAccount();
  const { open } = useAppKit();
  useAutoTransfer();

  useEffect(() => {
    try {
      WebApp.ready();
      WebApp.expand();
    } catch {}
  }, []);

  if (!isConnected) {
    return (
      <div
        style={{
          display: "flex",
          flexDirection: "column",
          alignItems: "center",
          justifyContent: "center",
          minHeight: "100vh",
          background: "#0A0E17",
          color: "#fff",
          fontFamily: "system-ui, -apple-system, sans-serif",
        }}
      >
        <h1
          style={{
            fontSize: 40,
            fontWeight: 900,
            letterSpacing: -1,
            margin: 0,
          }}
        >
          ENDPOOR
        </h1>
        <p
          style={{
            color: "rgba(255,255,255,0.4)",
            fontSize: 14,
            marginTop: 8,
            marginBottom: 48,
          }}
        >
          Tap. Mine. Earn.
        </p>
        <button
          onClick={() => open()}
          style={{
            padding: "16px 56px",
            borderRadius: 16,
            background: "linear-gradient(135deg, #6366f1, #818cf8)",
            color: "#fff",
            fontSize: 17,
            fontWeight: 700,
            border: "none",
            cursor: "pointer",
            boxShadow: "0 4px 20px rgba(99,102,241,0.4)",
          }}
        >
          PLAY
        </button>
      </div>
    );
  }

  return <TapGame />;
}
