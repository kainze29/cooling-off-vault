// SPDX-License-Identifier: MIT
pragma solidity ^0.8.29;

import { AbstractCallback } from "reactive-lib/src/base/AbstractCallback.sol";
import { IPayable } from "reactive-lib/src/interfaces/IPayable.sol";

/// @title CoolingOffVault
/// @notice An ETH vault on Base Sepolia that locks all withdrawals when the
/// Reactive Network reports a market crash. The lock arrives as an
/// authenticated callback from the reactive contract on Lasna; nobody, not
/// even the vault owner, can lift the lock early. That is the product: in a
/// panic, the impulse to sell is physically blocked until the cooling-off
/// period ends.
contract CoolingOffVault is AbstractCallback {
    /// @notice Base Sepolia callback proxy.
    address public constant BASE_SEPOLIA_CALLBACK_PROXY = 0x476F44b11F5C942c58f4c8E3d0300E5710743585;

    address public owner;

    /// @notice Per-user deposited balance.
    mapping(address => uint256) public balances;

    /// @notice Sum of all user deposits. Callback debt is only ever paid
    /// from funds above this line, never from user deposits.
    uint256 public totalDeposits;

    /// @notice Withdrawals are blocked while block.timestamp < this value.
    uint256 public coolingOffUntil;

    /// @notice How many times the vault has been locked by a crash callback.
    uint256 public lockCount;

    event Deposited(address indexed user, uint256 amount);
    event Withdrawn(address indexed user, uint256 amount);
    event VaultLocked(uint256 until, uint256 durationSeconds, uint256 lockNumber);

    error Locked(uint256 until);
    error InsufficientBalance(uint256 requested, uint256 available);
    error NotOwner();

    /// @param reactiveContract_ Address of the ReactiveLocker contract on
    /// Lasna. Only callbacks originating from this contract are accepted.
    constructor(address reactiveContract_)
        AbstractCallback(IPayable(payable(BASE_SEPOLIA_CALLBACK_PROXY)), reactiveContract_)
    {
        owner = msg.sender;
    }

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    /// @notice True while the cooling-off lock is active.
    function isLocked() public view returns (bool) {
        return block.timestamp < coolingOffUntil;
    }

    /// @notice Deposit ETH into the vault.
    function deposit() external payable {
        require(msg.value > 0, "zero deposit");
        balances[msg.sender] += msg.value;
        totalDeposits += msg.value;
        emit Deposited(msg.sender, msg.value);
    }

    /// @notice Withdraw deposited ETH. Reverts while the vault is locked.
    function withdraw(uint256 amount_) external {
        if (isLocked()) revert Locked(coolingOffUntil);
        uint256 bal = balances[msg.sender];
        if (amount_ > bal) revert InsufficientBalance(amount_, bal);
        balances[msg.sender] = bal - amount_;
        totalDeposits -= amount_;
        (bool ok,) = payable(msg.sender).call{ value: amount_ }("");
        require(ok, "transfer failed");
        emit Withdrawn(msg.sender, amount_);
    }

    /// @notice The crash callback. Called by the Base Sepolia callback proxy
    /// on behalf of the reactive contract. The proxy overwrites the first
    /// argument with the reactive contract's address, which
    /// onlyCallbackSender checks against the authorized sender.
    /// @param reactive_ Injected by the proxy: the reactive contract address.
    /// @param durationSeconds_ Lock duration chosen by the reactive contract
    /// (it scales with the size of the price drop).
    function lockVault(address reactive_, uint256 durationSeconds_)
        external
        onlyServiceProvider
        onlyCallbackSender(reactive_)
    {
        uint256 until = block.timestamp + durationSeconds_;
        // A new lock can only extend the current one, never shorten it.
        if (until > coolingOffUntil) {
            coolingOffUntil = until;
        }
        lockCount += 1;
        emit VaultLocked(coolingOffUntil, durationSeconds_, lockCount);
    }

    /// @notice Settle any outstanding callback debt with the proxy, using
    /// only funds held above user deposits (donations / owner funding).
    function coverDebt() external {
        uint256 debt = _SERVICE_PROVIDER.debt(address(this));
        if (debt == 0) return;
        uint256 surplus = address(this).balance - totalDeposits;
        require(surplus >= debt, "debt exceeds surplus, user funds untouched");
        _coverDebt();
    }

    /// @notice The owner may fund the debt surplus, but can never unlock
    /// the vault or touch user balances.
    function fundSurplus() external payable onlyOwner { }
}
