// SPDX-License-Identifier: MIT

pragma solidity ^0.8.19;

import {DeployRaffle} from "@script/DeployRaffle.s.sol";
import {Raffle} from "@src/Raffle.sol";
import {HelperConfig} from "@script/HelperConfig.s.sol";
import {Test, console2} from "forge-std/Test.sol";
import {Vm} from "forge-std/Vm.sol";
import {VRFCoordinatorV2_5Mock} from "@chainlink/contracts/src/v0.8/vrf/mocks/VRFCoordinatorV2_5Mock.sol";
import {LinkToken} from "@mocks/LinkToken.sol";
import {CodeConstants} from "@script/HelperConfig.s.sol";
import {NetworkConfig} from "@types/NetworkConfig.sol";

contract RaffleTest is Test, CodeConstants {
    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    event RequestedRaffleWinner(uint256 indexed requestId);
    event RaffleEnter(address indexed player);
    event WinnerPicked(address indexed player);

    Raffle public raffle;
    HelperConfig public helperConfig;

    uint256 subscriptionId;
    bytes32 gasLane;
    uint256 automationUpdateInterval;
    uint256 raffleEntranceFee;
    uint32 callbackGasLimit;
    address vrfCoordinator;
    LinkToken link;

    address public player = makeAddr("player");
    uint256 public constant STARTING_USER_BALANCE = 10 ether;
    uint256 public constant LINK_BALANCE = 100 ether;

    function setUp() external {
        DeployRaffle deployer = new DeployRaffle();
        (raffle, helperConfig) = deployer.run();
        vm.deal(player, STARTING_USER_BALANCE);

        NetworkConfig memory config = helperConfig.getConfig();
        subscriptionId = config.subscriptionId;
        gasLane = config.gasLane;
        automationUpdateInterval = config.automationUpdateInterval;
        raffleEntranceFee = config.raffleEntranceFee;
        callbackGasLimit = config.callbackGasLimit;
        vrfCoordinator = config.vrfCoordinator;
        link = LinkToken(config.link);

        vm.startPrank(msg.sender);
        if (block.chainid == LOCAL_CHAIN_ID) {
            link.mint(msg.sender, LINK_BALANCE);
            VRFCoordinatorV2_5Mock(vrfCoordinator).fundSubscription(
                subscriptionId,
                LINK_BALANCE
            );
        }
        link.approve(vrfCoordinator, LINK_BALANCE);
        vm.stopPrank();
    }

    function testRaffleInitializesInOpenState() public view {
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    /*//////////////////////////////////////////////////////////////
                              ENTER RAFFLE
    //////////////////////////////////////////////////////////////*/
    function testRaffleRevertsWHenYouDontPayEnought() public {
        // Arrange
        vm.prank(player);
        // Act / Assert
        vm.expectRevert(Raffle.Raffle__SendMoreToEnterRaffle.selector);
        raffle.enterRaffle();
    }

    function testRaffleRecordsPlayerWhenTheyEnter() public {
        // Arrange
        vm.prank(player);
        // Act
        raffle.enterRaffle{value: raffleEntranceFee}();
        // Assert
        address playerRecorded = raffle.getPlayer(0);
        assert(playerRecorded == player);
    }

    function testEmitsEventOnEntrance() public {
        // Arrange
        vm.prank(player);

        // Act / Assert
        vm.expectEmit(true, false, false, false, address(raffle));
        emit RaffleEnter(player);
        raffle.enterRaffle{value: raffleEntranceFee}();
    }

    function testDontAllowPlayersToEnterWhileRaffleIsCalculating() public {
        // Arrange
        vm.prank(player);
        raffle.enterRaffle{value: raffleEntranceFee}();
        vm.warp(block.timestamp + automationUpdateInterval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");

        // Act / Assert
        vm.expectRevert(Raffle.Raffle__RaffleNotOpen.selector);
        vm.prank(player);
        raffle.enterRaffle{value: raffleEntranceFee}();
    }

    /*//////////////////////////////////////////////////////////////
                              CHECKUPKEEP
    //////////////////////////////////////////////////////////////*/
    function testCheckUpkeepReturnsFalseIfItHasNoBalance() public {
        // Arrange
        vm.warp(block.timestamp + automationUpdateInterval + 1);
        vm.roll(block.number + 1);

        // Act
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");

        // Assert
        assert(!upkeepNeeded);
    }

    function testCheckUpkeepReturnsFalseIfRaffleIsntOpen() public {
        // Arrange
        vm.prank(player);
        raffle.enterRaffle{value: raffleEntranceFee}();
        vm.warp(block.timestamp + automationUpdateInterval + 1);
        vm.roll(block.number + 1);
        raffle.performUpkeep("");
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        // Act
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");
        // Assert
        assert(raffleState == Raffle.RaffleState.CALCULATING);
        assert(upkeepNeeded == false);
    }

    function testCheckUpkeepReturnsFalseIfEnoughTimeHasntPassed() public {
        // Arrange
        vm.prank(player);
        raffle.enterRaffle{value: raffleEntranceFee}();

        // Act
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");

        // Assert
        assert(!upkeepNeeded);
    }

    function testCheckUpkeepReturnsTrueWhenParametersGood() public {
        // Arrange
        vm.prank(player);
        raffle.enterRaffle{value: raffleEntranceFee}();
        vm.warp(block.timestamp + automationUpdateInterval + 1);
        vm.roll(block.number + 1);

        // Act
        (bool upkeepNeeded, ) = raffle.checkUpkeep("");

        // Assert
        assert(upkeepNeeded);
    }

    /*//////////////////////////////////////////////////////////////
                             PERFORMUPKEEP
    //////////////////////////////////////////////////////////////*/
    function testPerformUpkeepCanOnlyRunIfCheckUpkeepIsTrue() public {
        // Arrange
        vm.prank(player);
        raffle.enterRaffle{value: raffleEntranceFee}();
        vm.warp(block.timestamp + automationUpdateInterval + 1);
        vm.roll(block.number + 1);

        // Act / Assert
        // It doesnt revert
        raffle.performUpkeep("");
    }

    function testPerformUpkeepRevertsIfCheckUpkeepIsFalse() public {
        // Arrange
        uint256 currentBalance = 0;
        uint256 numPlayers = 0;
        Raffle.RaffleState rState = raffle.getRaffleState();
        // Act / Assert
        vm.expectRevert(
            abi.encodeWithSelector(
                Raffle.Raffle__UpkeepNotNeeded.selector,
                currentBalance,
                numPlayers,
                rState
            )
        );
        raffle.performUpkeep("");
    }

    function testPerformUpkeepUpdatesRaffleStateAndEmitsRequestId() public {
        // Arrange
        vm.prank(player);
        raffle.enterRaffle{value: raffleEntranceFee}();
        vm.warp(block.timestamp + automationUpdateInterval + 1);
        vm.roll(block.number + 1);

        // Act
        vm.recordLogs();
        raffle.performUpkeep(""); // emits requestId
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        // Assert
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        // requestId = raffle.getLastRequestId();
        assert(uint256(requestId) > 0);
        assert(uint256(raffleState) == 1); // 0 = open, 1 = calculating
    }

    /*//////////////////////////////////////////////////////////////
                           FULFILLRANDOMWORDS
    //////////////////////////////////////////////////////////////*/

    modifier raffleEnteredAndTimePassed() {
        vm.prank(player);
        raffle.enterRaffle{value: raffleEntranceFee}();
        vm.warp(block.timestamp + automationUpdateInterval + 1);
        vm.roll(block.number + 1);
        _;
    }

    modifier skipFork() {
        if (block.chainid != 31337) {
            return;
        }
        _;
    }

    function testFulfillRandomWordsCanOnlyBeCalledAfterPerformUpkeep()
        public
        raffleEnteredAndTimePassed
        skipFork
    {
        // Arrange
        // Act / Assert
        vm.expectRevert(VRFCoordinatorV2_5Mock.InvalidRequest.selector);
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(
            0,
            address(raffle)
        );

        vm.expectRevert(VRFCoordinatorV2_5Mock.InvalidRequest.selector);
        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(
            1,
            address(raffle)
        );
    }

    function testFulfillRandomWordsPicksAWinnerResetsAndSendsMoney()
        public
        raffleEnteredAndTimePassed
        skipFork
    {
        address expectedWinner = address(1);

        // Arrange
        uint256 additionalEntrances = 3;
        uint256 startingIndex = 1;
        for (
            uint256 i = startingIndex;
            i < startingIndex + additionalEntrances;
            i++
        ) {
            address playerAddress = address(uint160(i));
            hoax(playerAddress, 1 ether);
            raffle.enterRaffle{value: raffleEntranceFee}();
        }

        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        uint256 startingBalance = expectedWinner.balance;

        // Act
        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        console2.logBytes32(entries[1].topics[1]);
        bytes32 requestId = entries[1].topics[1]; // get the requestId from the logs

        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(
            uint256(requestId),
            address(raffle)
        );

        // Assert
        address recentWinner = raffle.getRecentWinner();
        Raffle.RaffleState raffleState = raffle.getRaffleState();
        uint256 winnerBalance = recentWinner.balance;
        uint256 endingTimeStamp = raffle.getLastTimeStamp();
        uint256 prize = raffleEntranceFee * (additionalEntrances + 1);

        assert(recentWinner == expectedWinner);
        assert(uint256(raffleState) == 0);
        assert(winnerBalance == startingBalance + prize);
        assert(endingTimeStamp > startingTimeStamp);
    }

    function testFulfillRandomWordsSuccessfulExecution()
        public
        raffleEnteredAndTimePassed
        skipFork
    {
        // Arrange
        uint256 additionalEntrances = 5;
        uint256 startingIndex = 1;

        for (
            uint256 i = startingIndex;
            i < startingIndex + additionalEntrances;
            i++
        ) {
            address playerAddress = address(uint160(i));
            hoax(playerAddress, 1 ether);
            raffle.enterRaffle{value: raffleEntranceFee}();
        }

        uint256 startingTimeStamp = raffle.getLastTimeStamp();
        uint256 initialNumberOfPlayers = raffle.getNumberOfPlayers();
        uint256 totalPrize = address(raffle).balance;

        // Act
        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        address[] memory playersAddresses = new address[](
            initialNumberOfPlayers
        );
        uint256[] memory initialBalances = new uint256[](
            initialNumberOfPlayers
        );

        for (uint256 i = 0; i < initialNumberOfPlayers; i++) {
            playersAddresses[i] = raffle.getPlayer(i);
            initialBalances[i] = playersAddresses[i].balance;
        }

        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(
            uint256(requestId),
            address(raffle)
        );

        // Assert
        address recentWinner = raffle.getRecentWinner();
        assert(recentWinner != address(0));
        bool winnerWasPlayer = false;
        uint256 winnerInitialBalance = 0;

        for (uint256 i = 0; i < initialNumberOfPlayers; i++) {
            if (playersAddresses[i] == recentWinner) {
                winnerWasPlayer = true;
                winnerInitialBalance = initialBalances[i];
                break;
            }
        }
        assert(winnerWasPlayer);
        assert(raffle.getNumberOfPlayers() == 0);
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
        assert(raffle.getLastTimeStamp() > startingTimeStamp);
        assert(recentWinner.balance == winnerInitialBalance + totalPrize);
        assert(address(raffle).balance == 0);
    }

    function testFulfillRandomWordsWithSinglePlayer() public skipFork {
        // Arrange
        vm.prank(player);
        raffle.enterRaffle{value: raffleEntranceFee}();

        vm.warp(block.timestamp + automationUpdateInterval + 1);
        vm.roll(block.number + 1);

        uint256 playerInitialBalance = player.balance;
        uint256 prizeAmount = address(raffle).balance;

        // Act
        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(
            uint256(requestId),
            address(raffle)
        );

        // Assert
        assert(raffle.getRecentWinner() == player);
        assert(player.balance == playerInitialBalance + prizeAmount);
        assert(raffle.getNumberOfPlayers() == 0);
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
    }

    function testFulfillRandomWordsPicksCorrectWinner() public skipFork {
        // Arrange
        uint256 numPlayers = 5;
        address[] memory testPlayers = new address[](numPlayers);

        for (uint256 i = 0; i < numPlayers; i++) {
            testPlayers[i] = address(uint160(i + 100));
            hoax(testPlayers[i], 1 ether);
            raffle.enterRaffle{value: raffleEntranceFee}();
        }

        vm.warp(block.timestamp + automationUpdateInterval + 1);
        vm.roll(block.number + 1);

        // Act
        vm.recordLogs();
        raffle.performUpkeep("");
        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(
            uint256(requestId),
            address(raffle)
        );

        // Assert
        address winner = raffle.getRecentWinner();
        bool isValidWinner = false;
        for (uint256 i = 0; i < numPlayers; i++) {
            if (winner == testPlayers[i]) {
                isValidWinner = true;
                break;
            }
        }
        assert(isValidWinner);
    }

    function testFulfillRandomWordsResetsAllState()
        public
        raffleEnteredAndTimePassed
        skipFork
    {
        // Arrange
        uint256 initialBalance = address(raffle).balance;
        uint256 initialPlayers = raffle.getNumberOfPlayers();

        assert(initialBalance > 0);
        assert(initialPlayers > 0);
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);

        // Act
        vm.recordLogs();
        raffle.performUpkeep("");

        assert(raffle.getRaffleState() == Raffle.RaffleState.CALCULATING);

        Vm.Log[] memory entries = vm.getRecordedLogs();
        bytes32 requestId = entries[1].topics[1];

        VRFCoordinatorV2_5Mock(vrfCoordinator).fulfillRandomWords(
            uint256(requestId),
            address(raffle)
        );

        // Assert
        assert(address(raffle).balance == 0);
        assert(raffle.getNumberOfPlayers() == 0);
        assert(raffle.getRaffleState() == Raffle.RaffleState.OPEN);
        assert(raffle.getRecentWinner() != address(0));
    }
    /*//////////////////////////////////////////////////////////////
                              GETTER TESTS
    //////////////////////////////////////////////////////////////*/

    function testGetEntranceFee() public view {
        uint256 actual = raffle.getEntranceFee();

        assert(raffleEntranceFee == actual);
    }
    function testGetRaffleState() public view {
        Raffle.RaffleState expected = Raffle.RaffleState.OPEN;
        Raffle.RaffleState actual = raffle.getRaffleState();
        assert(expected == actual);
    }
    function testGetPlayer() public raffleEnteredAndTimePassed {
        address expected = player;
        address actual = raffle.getPlayer(0);
        assert(expected == actual);
    }
    function testGetLastTimeStamp() public view {
        uint256 actual = raffle.getLastTimeStamp();
        assert(actual > 0);
    }
    function testGetLengthOfPlayers() public raffleEnteredAndTimePassed {
        uint256 expected = 1;
        uint256 actual = raffle.getNumberOfPlayers();
        assert(expected == actual);
    }
    function testGetRecentWinnerStartsAsZero() public view {
        address expected = address(0);
        address actual = raffle.getRecentWinner();
        assert(expected == actual);
    }

    /*//////////////////////////////////////////////////////////////
                                    FUZZ TESTS
        //////////////////////////////////////////////////////////////*/

    function testFuzzEnterRaffleWithDifferentAmounts(uint256 amount) public {
        // Bound amount to reasonable values
        amount = bound(amount, raffleEntranceFee, 100 ether);

        vm.deal(player, amount);
        vm.prank(player);

        raffle.enterRaffle{value: amount}();

        assert(raffle.getPlayer(0) == player);
        assert(raffle.getNumberOfPlayers() == 1);
        assert(address(raffle).balance == amount);
    }

    function testFuzzMultiplePlayersEnterRaffle(uint8 numPlayers) public {
        // Bound to reasonable number of players
        numPlayers = uint8(bound(numPlayers, 1, 100));

        for (uint256 i = 0; i < numPlayers; i++) {
            address playerAdress = address(uint160(i + 1));
            vm.deal(playerAdress, raffleEntranceFee);
            vm.prank(playerAdress);
            raffle.enterRaffle{value: raffleEntranceFee}();
        }

        assert(raffle.getNumberOfPlayers() == numPlayers);
        assert(address(raffle).balance == raffleEntranceFee * numPlayers);
    }

    //     /*//////////////////////////////////////////////////////////////
    //                             INVARIANT TESTS
    //     //////////////////////////////////////////////////////////////*/

    function invariant_contractBalanceEqualsPlayerDeposits() public view {
        uint256 numPlayers = raffle.getNumberOfPlayers();
        uint256 expectedBalance = numPlayers * raffleEntranceFee;
        uint256 actualBalance = address(raffle).balance;
        assert(actualBalance == expectedBalance);
    }
    function invariant_raffleStateIsValid() public view {
        Raffle.RaffleState state = raffle.getRaffleState();
        assert(
            state == Raffle.RaffleState.OPEN ||
                state == Raffle.RaffleState.CALCULATING
        );
    }
}
