// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title AuctionMath
/// @notice Pure helpers for a linear Dutch auction price curve.
library AuctionMath {
    error InvalidWindow();

    /// @notice Returns the price at a timestamp on a straight line.
    /// @param startPrice_ Price when the auction opens.
    /// @param reservePrice_ Floor price when the auction closes.
    /// @param startTime_ Opening timestamp.
    /// @param endTime_ Closing timestamp.
    /// @param at Timestamp to quote.
    /// @return quoted Price at `at`.
    function linear(
        uint256 startPrice_,
        uint256 reservePrice_,
        uint256 startTime_,
        uint256 endTime_,
        uint256 at
    ) internal pure returns (uint256 quoted) {
        if (endTime_ <= startTime_ || startPrice_ < reservePrice_) {
            revert InvalidWindow();
        }
        if (at <= startTime_) return startPrice_;
        if (at >= endTime_) return reservePrice_;

        uint256 window = endTime_ - startTime_;
        uint256 remaining = endTime_ - at;
        quoted = reservePrice_ + ((startPrice_ - reservePrice_) * remaining) / window;
    }
}

/// @title DutchAuction
/// @notice Sells one item at a price that decreases linearly over time.
/// @dev The seller pulls proceeds after a sale. No imports or external calls are required to price the auction.
contract DutchAuction {
    error ZeroAddress();
    error EmptyItem();
    error InvalidConfiguration();
    error SaleNotStarted();
    error SaleEnded();
    error AlreadySold();
    error IncorrectPayment(uint256 expected, uint256 received);
    error NotSeller();
    error NothingToWithdraw();
    error WithdrawFailed();

    event Purchased(address indexed buyer, uint256 price);
    event Withdrawn(address indexed to, uint256 amount);

    address payable public immutable seller;
    string public item;
    uint256 public immutable startPrice;
    uint256 public immutable reservePrice;
    uint64 public immutable startTime;
    uint64 public immutable endTime;
    uint256 public immutable duration;

    bool public sold;
    address public buyer;
    uint256 public paidPrice;
    uint256 public proceeds;

    modifier onlySeller() {
        if (msg.sender != seller) revert NotSeller();
        _;
    }

    /// @notice Creates a single-item auction.
    /// @param seller_ Address that receives proceeds.
    /// @param item_ Human-readable label for the item.
    /// @param startPrice_ Price at the opening timestamp.
    /// @param reservePrice_ Floor price at the closing timestamp.
    /// @param startTime_ Opening timestamp.
    /// @param duration_ Length of the auction in seconds.
    constructor(
        address payable seller_,
        string memory item_,
        uint256 startPrice_,
        uint256 reservePrice_,
        uint64 startTime_,
        uint64 duration_
    ) {
        if (seller_ == address(0)) revert ZeroAddress();
        if (bytes(item_).length == 0) revert EmptyItem();
        if (startPrice_ < reservePrice_) revert InvalidConfiguration();
        if (startTime_ == 0 || duration_ == 0) revert InvalidConfiguration();

        uint256 endTime_ = uint256(startTime_) + uint256(duration_);
        if (endTime_ > type(uint64).max) revert InvalidConfiguration();

        seller = seller_;
        item = item_;
        startPrice = startPrice_;
        reservePrice = reservePrice_;
        startTime = startTime_;
        endTime = uint64(endTime_);
        duration = uint256(duration_);
    }

    /// @notice Current price from the linear curve.
    /// @return current Price at the current block timestamp.
    function price() public view returns (uint256 current) {
        current = AuctionMath.linear(startPrice, reservePrice, startTime, endTime, block.timestamp);
    }

    /// @notice Price at an arbitrary timestamp.
    /// @param timestamp Timestamp to quote.
    /// @return quoted Price at `timestamp`.
    function quoteAt(uint256 timestamp) public view returns (uint256 quoted) {
        quoted = AuctionMath.linear(startPrice, reservePrice, startTime, endTime, timestamp);
    }

    /// @notice Seconds until the auction closes.
    /// @return remaining Seconds remaining, or zero after the close.
    function timeLeft() external view returns (uint256 remaining) {
        if (block.timestamp >= endTime) return 0;
        if (block.timestamp <= startTime) return duration;
        remaining = endTime - block.timestamp;
    }

    /// @notice Buys the item for the exact current price.
    /// @dev Reverts if the auction is closed, sold, or underfunded.
    function buy() external payable {
        if (sold) revert AlreadySold();
        if (block.timestamp < startTime) revert SaleNotStarted();
        if (block.timestamp > endTime) revert SaleEnded();

        uint256 expected = price();
        if (msg.value != expected) revert IncorrectPayment(expected, msg.value);

        sold = true;
        buyer = msg.sender;
        paidPrice = expected;
        proceeds += expected;

        emit Purchased(msg.sender, expected);
    }

    /// @notice Sends all proceeds to the seller.
    function withdraw() external onlySeller {
        _withdraw(seller);
    }

    /// @notice Sends all proceeds to a chosen address.
    /// @param to Destination for the proceeds.
    function withdrawTo(address payable to) external onlySeller {
        if (to == address(0)) revert ZeroAddress();
        _withdraw(to);
    }

    /// @notice Snapshot of the auction state.
    /// @return currentPrice Current price from the curve.
    /// @return isSold Whether the item has been purchased.
    /// @return currentBuyer Address that bought the item.
    /// @return finalPrice Price paid by the buyer.
    /// @return withdrawable Proceeds available to the seller.
    /// @return endsAt Closing timestamp.
    function auctionState()
        external
        view
        returns (
            uint256 currentPrice,
            bool isSold,
            address currentBuyer,
            uint256 finalPrice,
            uint256 withdrawable,
            uint64 endsAt
        )
    {
        currentPrice = price();
        isSold = sold;
        currentBuyer = buyer;
        finalPrice = paidPrice;
        withdrawable = proceeds;
        endsAt = endTime;
    }

    function _withdraw(address payable to) private {
        uint256 amount = proceeds;
        if (amount == 0) revert NothingToWithdraw();

        proceeds = 0;
        (bool ok, ) = to.call{value: amount}("");
        if (!ok) revert WithdrawFailed();

        emit Withdrawn(to, amount);
    }
}
