pragma circom 2.1.0;

include "node_modules/circomlib/circuits/poseidon.circom";
include "node_modules/circomlib/circuits/mux1.circom";

// Merkle proof checker using Poseidon(2) — matches IncrementalMerkleTree.sol
template MerkleProof(levels) {
    signal input leaf;
    signal input pathElements[levels];
    signal input pathIndices[levels]; // 0 = leaf is left, 1 = leaf is right

    signal output root;

    component hashers[levels];
    component mux[levels];

    signal hashes[levels + 1];
    hashes[0] <== leaf;

    for (var i = 0; i < levels; i++) {
        pathIndices[i] * (1 - pathIndices[i]) === 0;

        mux[i] = MultiMux1(2);
        mux[i].c[0][0] <== hashes[i];
        mux[i].c[0][1] <== pathElements[i];
        mux[i].c[1][0] <== pathElements[i];
        mux[i].c[1][1] <== hashes[i];
        mux[i].s <== pathIndices[i];

        hashers[i] = Poseidon(2);
        hashers[i].inputs[0] <== mux[i].out[0];
        hashers[i].inputs[1] <== mux[i].out[1];

        hashes[i + 1] <== hashers[i].out;
    }

    root <== hashes[levels];
}

// ENDPOOR withdrawal circuit
// Proves: "I know (secret, nullifier) such that Poseidon(secret, nullifier) is a leaf
//          in the Merkle tree with the given root, and the nullifierHash is derived
//          from my nullifier."
// Public inputs match ZKLiquidityPool.sol: root, nullifierHash, recipient, amount, relayerFee
template EndpoorWithdraw(levels) {
    // Public inputs (order matches ZKLiquidityPool._verifyProof)
    signal input root;
    signal input nullifierHash;
    signal input recipient;
    signal input amount;
    signal input relayerFee;

    // Private inputs
    signal input secret;
    signal input nullifier;
    signal input pathElements[levels];
    signal input pathIndices[levels];

    // 1. commitment = Poseidon(secret, nullifier)
    component commitHasher = Poseidon(2);
    commitHasher.inputs[0] <== secret;
    commitHasher.inputs[1] <== nullifier;

    // 2. nullifierHash = Poseidon(nullifier, nullifier)
    component nullHasher = Poseidon(2);
    nullHasher.inputs[0] <== nullifier;
    nullHasher.inputs[1] <== nullifier;
    nullHasher.out === nullifierHash;

    // 3. Verify Merkle proof: leaf = commitment, computed root must match public root
    component merkle = MerkleProof(levels);
    merkle.leaf <== commitHasher.out;
    for (var i = 0; i < levels; i++) {
        merkle.pathElements[i] <== pathElements[i];
        merkle.pathIndices[i] <== pathIndices[i];
    }
    merkle.root === root;

    // 4. Bind public inputs to the proof (prevents proof reuse with different params)
    signal recipientSq;
    signal amountSq;
    signal relayerFeeSq;
    recipientSq <== recipient * recipient;
    amountSq <== amount * amount;
    relayerFeeSq <== relayerFee * relayerFee;
}

component main {public [root, nullifierHash, recipient, amount, relayerFee]} = EndpoorWithdraw(20);
