// SPDX-License-Identifier: MIT
pragma solidity ^0.8.19;

import {Script, console2} from "forge-std/Script.sol";
import {HelperConfig} from "./HelperConfig.s.sol";
import {Raffle} from "../src/Raffle.sol";
import {NetworkConfig} from "@types/NetworkConfig.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";

contract DeployRaffle is Script {
    function run() external returns (Raffle, HelperConfig) {
        HelperConfig helperConfig = new HelperConfig();
        NetworkConfig memory config = helperConfig.getConfig();

        console2.log("subscriptionId from config:", config.subscriptionId);
        console2.log("vrfCoordinator:", config.vrfCoordinator);
        console2.log("account:", config.account);

        if (config.subscriptionId == 0) {
            vm.startBroadcast(config.account);
            uint256 subId = VRFCoordinatorV2_5Mock(config.vrfCoordinator)
                .createSubscription();
            VRFCoordinatorV2_5Mock(config.vrfCoordinator).fundSubscription(
                subId,
                1 ether
            );
            vm.stopBroadcast();

            config.subscriptionId = subId;
        }

        vm.startBroadcast(config.account);
        Raffle raffle = new Raffle(
            config.subscriptionId,
            config.gasLane,
            config.automationUpdateInterval,
            config.raffleEntranceFee,
            config.callbackGasLimit,
            config.vrfCoordinator
        );
        vm.stopBroadcast();

        (, , , address subOwner, ) = VRFCoordinatorV2_5Mock(
            config.vrfCoordinator
        ).getSubscription(config.subscriptionId);
        console2.log("Sub owner:", subOwner);

        vm.startBroadcast(subOwner);
        VRFCoordinatorV2_5Mock(config.vrfCoordinator).addConsumer(
            config.subscriptionId,
            address(raffle)
        );
        vm.stopBroadcast();

        return (raffle, helperConfig);
    }
}
