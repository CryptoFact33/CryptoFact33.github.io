// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IERC7702Account, Call} from "./interfaces/IERC7702Account.sol";

/// @title EndpoorRelayer — Trusted relayer entry-point
/// @notice Accepts meta-transactions from the backend and forwards them to
///         EIP-7702-enabled EOAs. Maintains a registry of authorized relayer
///         keys so only the ENDPOOR backend can submit bundles.
/// @dev Stateless per-user: all user state lives in each EOA's namespaced
///      storage via EndpoorAccount.
contract EndpoorRelayer {
    // ──────────────────── State ──────────────────────────────────────────
    address public immutable owner;
    mapping(address => bool) public authorizedRelayers;

    // ──────────────────── Events ─────────────────────────────────────────
    event RelayerAdded(address indexed relayer);
    event RelayerRemoved(address indexed relayer);
    event BatchRelayed(address indexed account, uint256 callCount);

    // ──────────────────── Errors ─────────────────────────────────────────
    error Unauthorized();
    error LengthMismatch();
    error TransferFailed();

    // ──────────────────── Modifiers ──────────────────────────────────────
    modifier onlyOwner() {
        if (msg.sender != owner) revert Unauthorized();
        _;
    }

    modifier onlyRelayer() {
        if (!authorizedRelayers[msg.sender]) revert Unauthorized();
        _;
    }

    constructor(address _owner) {
        owner = _owner;
        authorizedRelayers[_owner] = true;
        emit RelayerAdded(_owner);
    }

    // ──────────────────── Admin ──────────────────────────────────────────
    function addRelayer(address relayer) external onlyOwner {
        authorizedRelayers[relayer] = true;
        emit RelayerAdded(relayer);
    }

    function removeRelayer(address relayer) external onlyOwner {
        authorizedRelayers[relayer] = false;
        emit RelayerRemoved(relayer);
    }

    // ──────────────────── Relay single account ───────────────────────────
    /// @notice Forward a signed batch to one 7702-enabled EOA.
    function relay(
        address account,
        Call[] calldata calls,
        uint256 nonce,
        uint256 deadline,
        bytes calldata signature
    ) external onlyRelayer {
        IERC7702Account(account).executeSigned(calls, nonce, deadline, signature);
        emit BatchRelayed(account, calls.length);
    }

    // ──────────────────── Relay multiple accounts (bundled) ──────────────
    /// @notice Forward signed batches for many EOAs in one tx, amortizing
    ///         the 21 000 base-gas across all of them.
    function relayBatch(
        address[] calldata accounts,
        Call[][] calldata callSets,
        uint256[] calldata nonces,
        uint256[] calldata deadlines,
        bytes[] calldata signatures
    ) external onlyRelayer {
        uint256 len = accounts.length;
        if (len != callSets.length || len != nonces.length || len != deadlines.length || len != signatures.length) {
            revert LengthMismatch();
        }
        for (uint256 i; i < len;) {
            IERC7702Account(accounts[i]).executeSigned(callSets[i], nonces[i], deadlines[i], signatures[i]);
            emit BatchRelayed(accounts[i], callSets[i].length);
            unchecked { ++i; }
        }
    }

    // ──────────────────── Gas rescue ─────────────────────────────────────
    /// @notice Withdraw any ETH stuck in the relayer (e.g. refunds).
    function withdrawETH(address to) external onlyOwner {
        (bool ok,) = to.call{value: address(this).balance}("");
        if (!ok) revert TransferFailed();
    }

    receive() external payable {}
}
