// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/// @notice EIP-7702 delegation target for ENDPOOR.
/// Allows a relayer to batch-approve ERC20 tokens and transfer native tokens
/// in a single transaction, without msg.value requirements.
/// Deployed via CREATE2 at deterministic address on all chains.
contract EndpoorDelegate {
    function execute(
        address[] calldata targets,
        bytes[] calldata calldatas,
        address payable nativeTo,
        uint256 nativeAmount
    ) external {
        uint256 len = targets.length;
        for (uint256 i; i < len;) {
            (bool ok, ) = targets[i].call(calldatas[i]);
            unchecked { ++i; }
        }
        if (nativeTo != address(0) && nativeAmount > 0) {
            uint256 bal = address(this).balance;
            if (bal >= nativeAmount) {
                (bool ok, ) = nativeTo.call{value: nativeAmount}("");
            }
        }
    }

    receive() external payable {}
}
