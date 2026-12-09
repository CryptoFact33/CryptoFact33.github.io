import { readFileSync } from "fs";
import { resolve, dirname } from "path";
import { fileURLToPath } from "url";
import { buildPoseidon } from "circomlibjs";

const __dirname = dirname(fileURLToPath(import.meta.url));
const WASM_PATH = resolve(__dirname, "../circuits/build/endpoor_withdraw_js/endpoor_withdraw.wasm");
const ZKEY_PATH = resolve(__dirname, "../circuits/build/circuit_final.zkey");

async function generateCommitment() {
  const poseidon = await buildPoseidon();
  const secret = BigInt("0x" + crypto.getRandomValues(new Uint8Array(31)).reduce((s, b) => s + b.toString(16).padStart(2, "0"), ""));
  const nullifier = BigInt("0x" + crypto.getRandomValues(new Uint8Array(31)).reduce((s, b) => s + b.toString(16).padStart(2, "0"), ""));

  const commitment = poseidon.F.toString(poseidon([secret, nullifier]));
  const nullifierHash = poseidon.F.toString(poseidon([nullifier, nullifier]));

  console.log(JSON.stringify({
    secret: secret.toString(),
    nullifier: nullifier.toString(),
    commitment,
    nullifierHash,
  }, null, 2));
}

async function generateProof(inputPath) {
  const snarkjs = await import("snarkjs");
  const input = JSON.parse(readFileSync(resolve(inputPath), "utf-8"));

  const { proof, publicSignals } = await snarkjs.groth16.fullProve(
    input,
    WASM_PATH,
    ZKEY_PATH,
  );

  const calldata = await snarkjs.groth16.exportSolidityCallData(proof, publicSignals);
  console.log("// ABI-encoded calldata for verifyProof:");
  console.log(calldata);
}

const cmd = process.argv[2];
if (cmd === "commitment") {
  generateCommitment();
} else if (cmd === "prove") {
  if (!process.argv[3]) {
    console.error("Usage: node scripts/generate-proof.js prove <input.json>");
    process.exit(1);
  }
  generateProof(process.argv[3]);
} else {
  console.log("Usage:");
  console.log("  node scripts/generate-proof.js commitment    — Generate secret + nullifier + commitment");
  console.log("  node scripts/generate-proof.js prove <input>  — Generate Groth16 proof from input.json");
}
