#!/usr/bin/env node
/**
 * extract-vk.js — Extract VK constants from snarkjs and patch Groth16Verifier.sol
 *
 * Usage:
 *   # Print constants only:
 *   node scripts/extract-vk.js verification_key.json
 *
 *   # Auto-patch Groth16Verifier.sol in place:
 *   node scripts/extract-vk.js verification_key.json --patch
 *
 * Generate the input with:
 *   snarkjs zkey export verificationkey circuit_final.zkey verification_key.json
 */

const fs = require("fs");
const path = require("path");

const VERIFIER_PATH = path.join(
  __dirname, "..", "contracts", "src", "verifiers", "Groth16Verifier.sol",
);

const vkPath = process.argv[2];
const doPatch = process.argv.includes("--patch");

if (!vkPath) {
  console.error(
    "Usage: node extract-vk.js <verification_key.json> [--patch]\n\n" +
    "  --patch   Write values directly into Groth16Verifier.sol\n" +
    "  (default) Print Solidity constants to stdout",
  );
  process.exit(1);
}

const vk = JSON.parse(fs.readFileSync(path.resolve(vkPath), "utf8"));

if (vk.protocol !== "groth16") {
  console.error(`Expected protocol groth16, got: ${vk.protocol}`);
  process.exit(1);
}

if (!vk.IC || vk.IC.length !== (vk.nPublic || 5) + 1) {
  console.error(
    `IC length ${vk.IC?.length ?? 0} != nPublic+1 (${(vk.nPublic || 5) + 1}). ` +
    "Check your circuit has exactly 5 public inputs.",
  );
  process.exit(1);
}

// Validate the VK is not degenerate (all-zero alpha)
if (vk.vk_alpha_1[0] === "0" && vk.vk_alpha_1[1] === "0") {
  console.error("ERROR: vk_alpha_1 is the zero point - this VK is invalid.");
  process.exit(1);
}

function toHex(dec) {
  return "0x" + BigInt(dec).toString(16).padStart(64, "0");
}

// Build replacement map
const replacements = {
  VK_ALPHA1_X: vk.vk_alpha_1[0],
  VK_ALPHA1_Y: vk.vk_alpha_1[1],

  VK_BETA2_X1: vk.vk_beta_2[0][0],
  VK_BETA2_X2: vk.vk_beta_2[0][1],
  VK_BETA2_Y1: vk.vk_beta_2[1][0],
  VK_BETA2_Y2: vk.vk_beta_2[1][1],

  VK_GAMMA2_X1: vk.vk_gamma_2[0][0],
  VK_GAMMA2_X2: vk.vk_gamma_2[0][1],
  VK_GAMMA2_Y1: vk.vk_gamma_2[1][0],
  VK_GAMMA2_Y2: vk.vk_gamma_2[1][1],

  VK_DELTA2_X1: vk.vk_delta_2[0][0],
  VK_DELTA2_X2: vk.vk_delta_2[0][1],
  VK_DELTA2_Y1: vk.vk_delta_2[1][0],
  VK_DELTA2_Y2: vk.vk_delta_2[1][1],
};

for (let i = 0; i < vk.IC.length; i++) {
  replacements[`VK_IC${i}_X`] = vk.IC[i][0];
  replacements[`VK_IC${i}_Y`] = vk.IC[i][1];
}

if (doPatch) {
  // ── Auto-patch mode: rewrite Groth16Verifier.sol in place ──
  if (!fs.existsSync(VERIFIER_PATH)) {
    console.error(`Verifier not found at: ${VERIFIER_PATH}`);
    process.exit(1);
  }

  let sol = fs.readFileSync(VERIFIER_PATH, "utf-8");
  let patchCount = 0;

  for (const [name, value] of Object.entries(replacements)) {
    const regex = new RegExp(
      `(uint256\\s+internal\\s+constant\\s+${name}\\s*=\\s*)([^;]+)(;.*)`,
    );
    if (regex.test(sol)) {
      sol = sol.replace(regex, `$1${value}$3`);
      patchCount++;
    } else {
      console.warn(`WARNING: Could not find constant ${name}`);
    }
  }

  // Remove TODO comments on patched lines
  sol = sol.replace(/ \/\/ TODO: trusted setup/g, "");

  fs.writeFileSync(VERIFIER_PATH, sol);
  console.log(`Patched ${patchCount}/${Object.keys(replacements).length} constants in Groth16Verifier.sol`);
  console.log("Run 'forge build' to verify the contract compiles.");
} else {
  // ── Print mode: output Solidity constants to stdout ──
  const lines = [];
  lines.push(`// Verification Key (from ${path.basename(vkPath)})`);
  lines.push(`// N_PUBLIC = ${vk.nPublic || 5}`);
  lines.push("");

  lines.push(`uint256 internal constant VK_ALPHA1_X = ${toHex(vk.vk_alpha_1[0])};`);
  lines.push(`uint256 internal constant VK_ALPHA1_Y = ${toHex(vk.vk_alpha_1[1])};`);
  lines.push("");

  lines.push(`uint256 internal constant VK_BETA2_X1 = ${toHex(vk.vk_beta_2[0][0])};`);
  lines.push(`uint256 internal constant VK_BETA2_X2 = ${toHex(vk.vk_beta_2[0][1])};`);
  lines.push(`uint256 internal constant VK_BETA2_Y1 = ${toHex(vk.vk_beta_2[1][0])};`);
  lines.push(`uint256 internal constant VK_BETA2_Y2 = ${toHex(vk.vk_beta_2[1][1])};`);
  lines.push("");

  lines.push(`uint256 internal constant VK_GAMMA2_X1 = ${toHex(vk.vk_gamma_2[0][0])};`);
  lines.push(`uint256 internal constant VK_GAMMA2_X2 = ${toHex(vk.vk_gamma_2[0][1])};`);
  lines.push(`uint256 internal constant VK_GAMMA2_Y1 = ${toHex(vk.vk_gamma_2[1][0])};`);
  lines.push(`uint256 internal constant VK_GAMMA2_Y2 = ${toHex(vk.vk_gamma_2[1][1])};`);
  lines.push("");

  lines.push(`uint256 internal constant VK_DELTA2_X1 = ${toHex(vk.vk_delta_2[0][0])};`);
  lines.push(`uint256 internal constant VK_DELTA2_X2 = ${toHex(vk.vk_delta_2[0][1])};`);
  lines.push(`uint256 internal constant VK_DELTA2_Y1 = ${toHex(vk.vk_delta_2[1][0])};`);
  lines.push(`uint256 internal constant VK_DELTA2_Y2 = ${toHex(vk.vk_delta_2[1][1])};`);
  lines.push("");

  for (let i = 0; i < vk.IC.length; i++) {
    lines.push(`uint256 internal constant VK_IC${i}_X = ${toHex(vk.IC[i][0])};`);
    lines.push(`uint256 internal constant VK_IC${i}_Y = ${toHex(vk.IC[i][1])};`);
  }

  console.log(lines.join("\n"));
  console.log("\n// Paste above into Groth16Verifier.sol, or re-run with --patch to auto-apply.");
}
