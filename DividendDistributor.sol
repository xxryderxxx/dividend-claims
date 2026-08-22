// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title Pull Dividend Claims
/// @notice Pro-rata native-token dividend distribution with pull-based settlement.
/// @dev Share balances are managed by the owner. Distributions accrue to a scaled
/// accumulator, and each account settles its own claim through `claim()`.
contract DividendDistributor {
    /// @notice Fixed-point scale used by the per-share accumulator.
    uint256 public constant PRECISION = 1e18;

    /// @notice Upper bound for a single account's share balance.
    uint256 public constant MAX_SHARES_PER_ACCOUNT = 1e30;

    /// @notice Current administrator.
    address public owner;

    /// @notice Sum of all tracked share balances.
    uint256 public totalShares;

    /// @notice Accumulated dividends per share, scaled by PRECISION.
    uint256 public accDividendPerShare;

    /// @notice Share balance for each account.
    mapping(address => uint256) public sharesOf;

    /// @notice Last accumulator checkpoint for each account.
    mapping(address => uint256) public lastAccDividendPerShare;

    /// @notice Settled but unclaimed dividends for each account.
    mapping(address => uint256) public pendingDividends;

    bool private _locked;

    /// @notice Thrown when a caller is not the administrator.
    error NotOwner();

    /// @notice Thrown when an address argument is zero.
    error ZeroAddress();

    /// @notice Thrown when a value argument is zero.
    error ZeroAmount();

    /// @notice Thrown when a distribution has no share supply.
    error NoShares();

    /// @notice Thrown when a share balance exceeds the configured bound.
    error ShareLimitExceeded();

    /// @notice Thrown when batch arguments have different lengths.
    error LengthMismatch();

    /// @notice Thrown when an account has nothing to claim.
    error NothingToClaim();

    /// @notice Thrown when a native-token transfer fails.
    error TransferFailed();

    /// @notice Thrown when a reentrant call is detected.
    error ReentrantCall();

    /// @notice Thrown when the contract balance cannot cover a claim.
    error InsufficientContractBalance();

    /// @notice Emitted when ownership changes.
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    /// @notice Emitted when an account's share balance changes.
    event SharesSet(address indexed account, uint256 previousShares, uint256 newShares);

    /// @notice Emitted when dividends are added to the accumulator.
    event DividendDistributed(address indexed from, uint256 amount, uint256 totalShares);

    /// @notice Emitted when an account settles accrued dividends.
    event DividendSettled(address indexed account, uint256 amount);

    /// @notice Emitted when an account withdraws settled dividends.
    event Claimed(address indexed account, uint256 amount);

    modifier onlyOwner() {
        if (msg.sender != owner) revert NotOwner();
        _;
    }

    modifier nonReentrant() {
        if (_locked) revert ReentrantCall();
        _locked = true;
        _;
        _locked = false;
    }

    constructor() {
        owner = msg.sender;
        emit OwnershipTransferred(address(0), msg.sender);
    }

    /// @notice Transfers administrator rights to a new account.
    /// @param newOwner Address that will receive administrator rights.
    function transferOwnership(address newOwner) external onlyOwner {
        if (newOwner == address(0)) revert ZeroAddress();
        address previousOwner = owner;
        owner = newOwner;
        emit OwnershipTransferred(previousOwner, newOwner);
    }

    /// @notice Adds native-token dividends to the pro-rata accumulator.
    /// @dev Reverts when no shares are outstanding or no value is sent.
    function distribute() external payable onlyOwner {
        _distribute();
    }

    /// @notice Sets an account's share balance after settling prior accrual.
    /// @param account Account whose shares are being updated.
    /// @param newShares New share balance for the account.
    function setShares(address account, uint256 newShares) external onlyOwner {
        if (account == address(0)) revert ZeroAddress();
        if (newShares > MAX_SHARES_PER_ACCOUNT) revert ShareLimitExceeded();
        _settle(account);
        uint256 previousShares = sharesOf[account];
        if (previousShares == newShares) return;
        totalShares = totalShares - previousShares + newShares;
        sharesOf[account] = newShares;
        emit SharesSet(account, previousShares, newShares);
    }

    /// @notice Sets multiple share balances in one administrator call.
    /// @param accounts Accounts to update.
    /// @param newShares New share balances aligned with `accounts`.
    function setSharesBatch(address[] calldata accounts, uint256[] calldata newShares) external onlyOwner {
        if (accounts.length != newShares.length) revert LengthMismatch();
        for (uint256 i = 0; i < accounts.length; i++) {
            address account = accounts[i];
            if (account == address(0)) revert ZeroAddress();
            uint256 value = newShares[i];
            if (value > MAX_SHARES_PER_ACCOUNT) revert ShareLimitExceeded();
            _settle(account);
            uint256 previousShares = sharesOf[account];
            if (previousShares == value) continue;
            totalShares = totalShares - previousShares + value;
            sharesOf[account] = value;
            emit SharesSet(account, previousShares, value);
        }
    }

    /// @notice Withdraws all settled dividends for the caller.
    /// @dev Settlement happens before transfer, and the call is reentrancy guarded.
    function claim() external nonReentrant {
        _settle(msg.sender);
        uint256 amount = pendingDividends[msg.sender];
        if (amount == 0) revert NothingToClaim();
        pendingDividends[msg.sender] = 0;
        if (address(this).balance < amount) revert InsufficientContractBalance();
        emit Claimed(msg.sender, amount);
        (bool success, ) = payable(msg.sender).call{value: amount}("");
        if (!success) revert TransferFailed();
    }

    /// @notice Returns the currently claimable dividend balance for an account.
    /// @param account Account to inspect.
    /// @return amount Settled pending dividends plus newly accrued dividends.
    function owed(address account) public view returns (uint256 amount) {
        uint256 delta = accDividendPerShare - lastAccDividendPerShare[account];
        uint256 accrued = (sharesOf[account] * delta) / PRECISION;
        return pendingDividends[account] + accrued;
    }

    /// @notice Returns claimable balances for several accounts in one call.
    /// @param accounts Accounts to inspect.
    /// @return amounts Claimable balances aligned with `accounts`.
    function owedBatch(address[] calldata accounts) external view returns (uint256[] memory amounts) {
        amounts = new uint256[](accounts.length);
        for (uint256 i = 0; i < accounts.length; i++) {
            amounts[i] = owed(accounts[i]);
        }
    }

    /// @notice Returns share balances for several accounts in one call.
    /// @param accounts Accounts to inspect.
    /// @return balances Share balances aligned with `accounts`.
    function sharesBatch(address[] calldata accounts) external view returns (uint256[] memory balances) {
        balances = new uint256[](accounts.length);
        for (uint256 i = 0; i < accounts.length; i++) {
            balances[i] = sharesOf[accounts[i]];
        }
    }

    /// @notice Returns the native-token balance currently held by the contract.
    /// @return amount Contract balance available for claims and accounting checks.
    function availableDividends() external view returns (uint256 amount) {
        return address(this).balance;
    }

    /// @dev Applies a value-bearing distribution to the accumulator.
    function _distribute() internal {
        if (msg.value == 0) revert ZeroAmount();
        if (totalShares == 0) revert NoShares();
        uint256 scaled = msg.value * PRECISION;
        accDividendPerShare += scaled / totalShares;
        emit DividendDistributed(msg.sender, msg.value, totalShares);
    }

    /// @dev Moves newly accrued dividends into an account's pending balance.
    function _settle(address account) internal {
        uint256 amount = owed(account);
        lastAccDividendPerShare[account] = accDividendPerShare;
        if (amount == 0) return;
        pendingDividends[account] = amount;
        emit DividendSettled(account, amount);
    }
}
