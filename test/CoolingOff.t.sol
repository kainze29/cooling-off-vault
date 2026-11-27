// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { Test } from "forge-std/Test.sol";
import { MockPriceFeed } from "../src/MockPriceFeed.sol";
import { CoolingOffVault } from "../src/CoolingOffVault.sol";
import { ReactiveLocker } from "../src/ReactiveLocker.sol";
import { IReactive } from "reactive-lib/src/interfaces/IReactive.sol";
import { ISystemContract } from "reactive-lib/src/interfaces/ISystemContract.sol";

/// @notice Minimal stand-in for the Reactive system contract, etched over
/// the real system address so ReactiveLocker's constructor subscription
/// and its callback requests land here and can be asserted on.
contract MockSystemContract {
    uint256 public subscribeCalls;
    uint256 public callbackCount;
    uint256 public lastChainId;
    address public lastRecipient;
    uint64 public lastGasLimit;
    bytes public lastPayload;

    function subscribe(uint256, address, uint256, uint256, uint256, uint256) external {
        subscribeCalls += 1;
    }

    function unsubscribe(uint256, address, uint256, uint256, uint256, uint256) external { }

    function requestCallbackV_1_0(ISystemContract.CallbackConfiguration_V_1_0 memory config_) external {
        callbackCount += 1;
        lastChainId = config_.chainId;
        lastRecipient = config_.recipient;
        lastGasLimit = config_.gasLimit;
        lastPayload = config_.payload;
    }

    function requestCallback(ISystemContract.CallbackVersion, bytes memory) external { }

    function debt(address) external pure returns (uint256) {
        return 0;
    }
}

contract CoolingOffTest is Test {
    address internal constant SYSTEM_ADDR = 0x8888888888888888888888888888888888888888;
    address internal constant BASE_PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;

    MockPriceFeed internal feed;
    ReactiveLocker internal locker;
    CoolingOffVault internal vault;
    MockSystemContract internal sys;

    address internal user = address(0xA11CE);

    function setUp() public {
        MockSystemContract stub = new MockSystemContract();
        vm.etch(SYSTEM_ADDR, address(stub).code);
        sys = MockSystemContract(SYSTEM_ADDR);

        feed = new MockPriceFeed(200_000_000_000); // $2,000.00
        locker = new ReactiveLocker{ value: 1 ether }(address(feed));
        vault = new CoolingOffVault(address(locker));
        locker.setRecipient(address(vault));
    }

    function _dropLog(uint256 dropBps) internal view returns (IReactive.LogRecord memory) {
        uint256 oldPrice = feed.price();
        uint256 newPrice = (oldPrice * (10_000 - dropBps)) / 10_000;
        return IReactive.LogRecord({
            chainId: 84532,
            contractAddress: address(feed),
            topic0: locker.PRICE_DROP_TOPIC0(),
            topic1: 0,
            topic2: 0,
            topic3: 0,
            data: abi.encode(oldPrice, newPrice, dropBps),
            blockNumber: 1,
            opCode: 0,
            blockHash: 0,
            txHash: 0,
            logIndex: 0
        });
    }

    function test_subscribedInConstructor() public view {
        assertEq(sys.subscribeCalls(), 1);
    }

    function test_smallDropDoesNotLock() public {
        IReactive.LogRecord memory log_ = _dropLog(500);
        vm.prank(SYSTEM_ADDR);
        locker.react(log_); // 5% < 10% threshold
        assertEq(sys.callbackCount(), 0);
        assertEq(locker.lockRequests(), 0);
    }

    function test_bigDropRequestsLockWithScaledDuration() public {
        IReactive.LogRecord memory log_ = _dropLog(2_000);
        vm.prank(SYSTEM_ADDR);
        locker.react(log_); // 20% drop
        assertEq(sys.callbackCount(), 1);
        assertEq(sys.lastChainId(), 84532);
        assertEq(sys.lastRecipient(), address(vault));
        assertEq(sys.lastGasLimit(), 400_000);
        // payload: lockVault(address,uint256), 20% drop = 2x base 3 days = 6 days
        bytes memory full = sys.lastPayload();
        bytes memory args = new bytes(full.length - 4);
        for (uint256 i = 0; i < args.length; i++) {
            args[i] = full[i + 4];
        }
        (address senderArg, uint256 duration) = abi.decode(args, (address, uint256));
        assertEq(senderArg, address(0)); // placeholder, proxy injects the real sender
        assertEq(duration, 6 days);
        assertEq(locker.lockRequests(), 1);
    }

    function test_reactRejectsNonSystemCaller() public {
        IReactive.LogRecord memory log_ = _dropLog(2_000);
        vm.expectRevert();
        locker.react(log_);
    }

    function test_vaultDepositLockWithdrawFlow() public {
        vm.deal(user, 2 ether);
        vm.prank(user);
        vault.deposit{ value: 1 ether }();
        assertEq(vault.balances(user), 1 ether);

        // Callback arrives through the proxy, sender injected = locker.
        vm.prank(BASE_PROXY);
        vault.lockVault(address(locker), 2 days);
        assertTrue(vault.isLocked());

        vm.prank(user);
        vm.expectRevert();
        vault.withdraw(0.5 ether);

        vm.warp(block.timestamp + 2 days + 1);
        assertFalse(vault.isLocked());
        vm.prank(user);
        vault.withdraw(0.5 ether);
        assertEq(vault.balances(user), 0.5 ether);
        assertEq(user.balance, 1.5 ether);
    }

    function test_lockRejectsDirectCallAndWrongSender() public {
        vm.expectRevert(); // not the proxy
        vault.lockVault(address(locker), 1 days);

        vm.prank(BASE_PROXY);
        vm.expectRevert(); // proxy called, but injected sender is not the locker
        vault.lockVault(address(0xBAD), 1 days);
    }

    function test_lockCanOnlyExtend() public {
        vm.prank(BASE_PROXY);
        vault.lockVault(address(locker), 5 days);
        uint256 until = vault.coolingOffUntil();
        vm.prank(BASE_PROXY);
        vault.lockVault(address(locker), 1 days); // shorter: must not shorten
        assertEq(vault.coolingOffUntil(), until);
        assertEq(vault.lockCount(), 2);
    }

    function test_feedCrashEmitsDropBps() public {
        vm.expectEmit(false, false, false, true, address(feed));
        emit MockPriceFeed.PriceDrop(200_000_000_000, 160_000_000_000, 2_000);
        feed.crash(2_000);
        assertEq(feed.price(), 160_000_000_000);
    }
}
