// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { AbstractReactive } from "reactive-lib/src/base/AbstractReactive.sol";
import { ISystemContract } from "reactive-lib/src/interfaces/ISystemContract.sol";
import { IReactive } from "reactive-lib/src/interfaces/IReactive.sol";

/// @title ReactiveLocker
/// @notice Reactive contract on Lasna. It subscribes to PriceDrop events
/// from a price feed on Base Sepolia. When a single drop meets the
/// threshold, it requests a callback that locks the CoolingOffVault on
/// Base Sepolia. No keeper, no bot, no human in the loop: the lock happens
/// because the event happened.
contract ReactiveLocker is AbstractReactive {
    uint256 public constant ORIGIN_CHAIN_ID = 84532; // Base Sepolia
    uint256 public constant DESTINATION_CHAIN_ID = 84532; // Base Sepolia

    /// @notice topic0 of MockPriceFeed.PriceDrop(uint256,uint256,uint256).
    uint256 public constant PRICE_DROP_TOPIC0 =
        uint256(keccak256("PriceDrop(uint256,uint256,uint256)"));

    /// @notice Gas forwarded to the callback. The proxy withholds its own
    /// accounting gas on top of this, and lockVault itself is cheap, so
    /// 400k is a comfortable margin over the 100k minimum.
    uint64 public constant CALLBACK_GAS_LIMIT = 400_000;

    address public owner;

    /// @notice Price feed on Base Sepolia whose PriceDrop events we watch.
    address public priceFeed;

    /// @notice The CoolingOffVault on Base Sepolia. Set after the vault is
    /// deployed (the vault needs this contract's address first, so the
    /// deploy order breaks the cycle here).
    address public vault;

    /// @notice Minimum drop, in basis points, that triggers a lock.
    uint256 public thresholdBps = 1_000; // 10%

    /// @notice Base cooling-off period at exactly the threshold drop. The
    /// actual lock duration scales linearly with the drop size, so a 20%
    /// crash locks twice as long as a 10% crash. Capped at MAX_DURATION.
    uint256 public baseDuration = 3 days;
    uint256 public constant MAX_DURATION = 30 days;

    /// @notice Number of locks this contract has requested.
    uint256 public lockRequests;

    event LockRequested(uint256 dropBps, uint256 durationSeconds, uint256 newPrice);
    event RecipientSet(address vault);
    event ThresholdSet(uint256 thresholdBps);
    event BaseDurationSet(uint256 baseDuration);

    error NotOwner();

    /// @param priceFeed_ MockPriceFeed address on Base Sepolia.
    constructor(address priceFeed_) payable {
        owner = msg.sender;
        priceFeed = priceFeed_;
        SYSTEM.subscribe(
            ORIGIN_CHAIN_ID,
            priceFeed_,
            PRICE_DROP_TOPIC0,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE,
            REACTIVE_IGNORE
        );
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    function setRecipient(address vault_) external onlyOwner {
        vault = vault_;
        emit RecipientSet(vault_);
    }

    function setThresholdBps(uint256 thresholdBps_) external onlyOwner {
        thresholdBps = thresholdBps_;
        emit ThresholdSet(thresholdBps_);
    }

    function setBaseDuration(uint256 baseDuration_) external onlyOwner {
        baseDuration = baseDuration_;
        emit BaseDurationSet(baseDuration_);
    }

    /// @notice Entry point called by the system contract for every
    /// PriceDrop log matching the subscription. Anything below the
    /// threshold returns silently: reverting here would still be charged.
    function react(IReactive.LogRecord calldata log_) external override onlySystem {
        if (log_.topic0 != PRICE_DROP_TOPIC0) return;
        if (log_.contractAddress != priceFeed) return;
        if (vault == address(0)) return;

        (uint256 oldPrice, uint256 newPrice, uint256 dropBps) =
            abi.decode(log_.data, (uint256, uint256, uint256));
        if (oldPrice == 0 || dropBps < thresholdBps) return;

        uint256 duration = (baseDuration * dropBps) / thresholdBps;
        if (duration > MAX_DURATION) duration = MAX_DURATION;

        bytes memory payload = abi.encodeWithSignature(
            "lockVault(address,uint256)",
            address(0), // placeholder: the callback proxy injects this contract's address here
            duration
        );

        SYSTEM.requestCallbackV_1_0(
            ISystemContract.CallbackConfiguration_V_1_0({
                chainId: DESTINATION_CHAIN_ID,
                recipient: vault,
                gasLimit: CALLBACK_GAS_LIMIT,
                payload: payload
            })
        );

        lockRequests += 1;
        emit LockRequested(dropBps, duration, newPrice);
    }

    /// @notice Settle any outstanding debt with the system contract so the
    /// subscription keeps running (a contract in debt receives nothing).
    function coverDebt() external {
        _coverDebt();
    }
}
