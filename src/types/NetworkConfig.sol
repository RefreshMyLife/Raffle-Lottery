// SPDX-License-Identifier: MIT
pragma solidity ^0.8.18;

struct NetworkConfig {
    uint256 subscriptionId;
    bytes32 gasLane;
    uint256 automationUpdateInterval;
    uint256 raffleEntranceFee;
    uint32 callbackGasLimit;
    address vrfCoordinator;
    address link;
    address account;
}
