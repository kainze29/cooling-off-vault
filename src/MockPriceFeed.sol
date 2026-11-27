// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

/// @title MockPriceFeed
/// @notice A deliberately simple price feed for the demo. It stands in for a
/// real oracle feed on the origin chain (Base Sepolia). Whenever the price
/// drops, it emits PriceDrop, which is the event the reactive contract on
/// Lasna subscribes to.
contract MockPriceFeed {
    address public owner;

    /// @notice Current price, scaled by 1e8 (200_000_000_000 = $2,000.00).
    uint256 public price;

    /// @notice Emitted on every price decrease. All parameters are
    /// non-indexed, so they arrive in the log's data field.
    /// @param oldPrice Price before the drop (1e8 scale).
    /// @param newPrice Price after the drop (1e8 scale).
    /// @param dropBps Size of the drop in basis points (1000 = 10%).
    event PriceDrop(uint256 oldPrice, uint256 newPrice, uint256 dropBps);

    /// @notice Emitted on every price change, up or down.
    event PriceUpdate(uint256 oldPrice, uint256 newPrice);

    constructor(uint256 initialPrice_) {
        owner = msg.sender;
        price = initialPrice_;
    }

    modifier onlyOwner() {
        require(msg.sender == owner, "not owner");
        _;
    }

    /// @notice Set a new price. Emits PriceDrop when the price went down.
    function setPrice(uint256 newPrice_) external onlyOwner {
        uint256 oldPrice = price;
        price = newPrice_;
        emit PriceUpdate(oldPrice, newPrice_);
        if (newPrice_ < oldPrice) {
            uint256 dropBps = ((oldPrice - newPrice_) * 10_000) / oldPrice;
            emit PriceDrop(oldPrice, newPrice_, dropBps);
        }
    }

    /// @notice Convenience helper for the demo: crash the price by dropBps
    /// basis points in a single call (e.g. crash(2000) = -20%).
    function crash(uint256 dropBps_) external onlyOwner {
        require(dropBps_ > 0 && dropBps_ < 10_000, "bad bps");
        uint256 newPrice = (price * (10_000 - dropBps_)) / 10_000;
        uint256 oldPrice = price;
        price = newPrice;
        emit PriceUpdate(oldPrice, newPrice);
        emit PriceDrop(oldPrice, newPrice, dropBps_);
    }
}
