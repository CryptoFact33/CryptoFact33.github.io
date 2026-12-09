// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import {IERC7702Account, Call} from "./interfaces/IERC7702Account.sol";
import {EIP712Types} from "./lib/EIP712Types.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";

/// @title EndpoorAccount — EIP-7702 delegate implementation
/// @notice Deployed once per chain. EOAs set their code to this via EIP-7702
///         authorization lists, then relayers can execute signed batches on
///         their behalf with zero user gas.
/// @dev Storage layout uses ERC-7201 namespaced storage so it never collides
///      with any other delegate the EOA may point to in the future.
contract EndpoorAccount is IERC7702Account {
    using ECDSA for bytes32;

    // ──────────────────── ERC-7201 namespaced storage ────────────────────
    // keccak256(abi.encode(uint256(keccak256("endpoor.account.storage")) - 1)) & ~bytes32(uint256(0xff))
    bytes32 private constant STORAGE_SLOT = 0x7e5271d0cbed79b32898fe2aa0423cd290e8c098f53546e85dae2f696df2f400;

    struct AccountStorage {
        uint256 nonce;
    }

    function _storage() private pure returns (AccountStorage storage s) {
        bytes32 slot = STORAGE_SLOT;
        assembly { s.slot := slot }
    }

    // ──────────────────── EIP-712 constants ──────────────────────────────
    bytes32 private constant TYPE_HASH =
        keccak256("EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)");
    bytes32 private constant NAME_HASH = keccak256("EndpoorAccount");
    bytes32 private constant VERSION_HASH = keccak256("1");

    // ──────────────────── Errors ─────────────────────────────────────────
    error NotSelf();
    error DeadlineExpired();
    error InvalidNonce();
    error InvalidSignature();
    error CallFailed(uint256 index);

    // ──────────────────── Views ──────────────────────────────────────────
    function nonce() external view returns (uint256) {
        return _storage().nonce;
    }

    function DOMAIN_SEPARATOR() public view returns (bytes32) {
        return keccak256(abi.encode(TYPE_HASH, NAME_HASH, VERSION_HASH, block.chainid, address(this)));
    }

    // ──────────────────── Direct execution (owner only) ──────────────────
    /// @notice Execute calls directly. Only callable by the EOA itself (tx.origin == address(this))
    ///         or by the account when it has code set via 7702.
    function execute(Call[] calldata calls) external payable {
        if (msg.sender != address(this)) revert NotSelf();
        _executeBatch(calls);
    }

    // ──────────────────── Relayed execution (signature) ──────────────────
    /// @notice Relayer calls this after EIP-7702 sets the EOA's code to this contract.
    ///         The EOA's address becomes `address(this)` in the delegate context,
    ///         so the recovered signer must equal `address(this)`.
    function executeSigned(
        Call[] calldata calls,
        uint256 _nonce,
        uint256 deadline,
        bytes calldata signature
    ) external {
        if (block.timestamp > deadline) revert DeadlineExpired();

        AccountStorage storage s = _storage();
        if (_nonce != s.nonce) revert InvalidNonce();

        bytes32 structHash = EIP712Types.hashExecute(calls, _nonce, deadline);
        bytes32 digest = _toTypedDataHash(structHash);

        address signer = digest.recover(signature);
        if (signer != address(this)) revert InvalidSignature();

        unchecked { ++s.nonce; }

        _executeBatch(calls);
    }

    // ──────────────────── Internal ───────────────────────────────────────
    function _executeBatch(Call[] calldata calls) private {
        uint256 len = calls.length;
        for (uint256 i; i < len;) {
            (bool ok,) = calls[i].target.call{value: calls[i].value}(calls[i].data);
            if (!ok) revert CallFailed(i);
            unchecked { ++i; }
        }
        emit Executed(msg.sender, len);
    }

    function _toTypedDataHash(bytes32 structHash) private view returns (bytes32) {
        return keccak256(abi.encodePacked("\x19\x01", DOMAIN_SEPARATOR(), structHash));
    }

    receive() external payable {}
}
