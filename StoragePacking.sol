// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title StoragePacking
/// @notice Packs and unpacks three 64-bit unsigned integers inside one 192-bit word.
/// @dev Self-contained: no imports, no inheritance, compiles with solc >= 0.8.20.
contract StoragePacking {
    /// @notice Bits reserved for every packed value.
    uint256 public constant LANE_BITS = 64;
    /// @notice Mask covering a single lane.
    uint192 public constant LANE_MASK = type(uint64).max;
    /// @notice Number of lanes a single word can carry.
    uint256 public constant LANE_COUNT = 3;

    /// @notice Account allowed to write packed words.
    address public admin;
    /// @notice When true, the write path reverts.
    bool public frozen;
    /// @notice Most recently stored word.
    uint192 public lastWord;
    /// @notice Count of successful writes.
    uint256 public writeCount;

    /// @notice Emitted for every word written through the admin path.
    event WordStored(uint192 indexed word, uint64 a, uint64 b, uint64 c, address indexed writer);
    /// @notice Emitted when the admin role moves.
    event AdminChanged(address indexed previousAdmin, address indexed nextAdmin);
    /// @notice Emitted when the write switch changes.
    event FreezeChanged(bool frozen);

    /// @notice Caller is not the current admin.
    error NotAdmin(address caller);
    /// @notice Writes are disabled.
    error ContractFrozen();
    /// @notice Input shape does not match the expected lane count.
    error LengthMismatch(uint256 expected, uint256 actual);
    /// @notice A zero address was supplied.
    error ZeroAddress();

    /// @notice Sets the deployer as the first admin.
    constructor() {
        admin = msg.sender;
        emit AdminChanged(address(0), msg.sender);
    }

    /// @notice Restricts a function to the current admin.
    modifier onlyAdmin() {
        if (msg.sender != admin) revert NotAdmin(msg.sender);
        _;
    }

    /// @notice Moves the admin role to `nextAdmin`.
    /// @param nextAdmin Non-zero address that receives write rights.
    function transferAdmin(address nextAdmin) external onlyAdmin {
        if (nextAdmin == address(0)) revert ZeroAddress();
        emit AdminChanged(admin, nextAdmin);
        admin = nextAdmin;
    }

    /// @notice Enables or disables the write path.
    /// @param value True to reject writes, false to allow them.
    function setFrozen(bool value) external onlyAdmin {
        frozen = value;
        emit FreezeChanged(value);
    }

    /// @notice Packs three values into one word, lowest lane first.
    /// @param a Value stored in lane 0.
    /// @param b Value stored in lane 1.
    /// @param c Value stored in lane 2.
    /// @return word Packed 192-bit word.
    function pack(uint64 a, uint64 b, uint64 c) public pure returns (uint192 word) {
        word = uint192(a) | (uint192(b) << LANE_BITS) | (uint192(c) << (2 * LANE_BITS));
    }

    /// @notice Unpacks a word produced by {pack}.
    /// @param word Packed word to read.
    /// @return a Lane 0 value.
    /// @return b Lane 1 value.
    /// @return c Lane 2 value.
    function unpack(uint192 word) public pure returns (uint64 a, uint64 b, uint64 c) {
        a = uint64(word & LANE_MASK);
        b = uint64((word >> LANE_BITS) & LANE_MASK);
        c = uint64((word >> (2 * LANE_BITS)) & LANE_MASK);
    }

    /// @notice Reads a single lane without unpacking the rest.
    /// @param word Packed word to read.
    /// @param index Lane index in the range 0..2.
    /// @return value Lane value.
    function lane(uint192 word, uint256 index) public pure returns (uint64 value) {
        if (index >= LANE_COUNT) revert LengthMismatch(LANE_COUNT, index);
        value = uint64((word >> (index * LANE_BITS)) & LANE_MASK);
    }

    /// @notice Returns a copy of `word` with one lane replaced.
    /// @param word Source word.
    /// @param index Lane index in the range 0..2.
    /// @param value New lane value.
    /// @return updated Word carrying the new lane.
    function withLane(uint192 word, uint256 index, uint64 value) public pure returns (uint192 updated) {
        if (index >= LANE_COUNT) revert LengthMismatch(LANE_COUNT, index);
        uint256 shift = index * LANE_BITS;
        uint192 cleared = word & ~(LANE_MASK << shift);
        updated = cleared | (uint192(value) << shift);
    }

    /// @notice Swaps two lanes of a word.
    /// @param word Source word.
    /// @param i First lane index.
    /// @param j Second lane index.
    /// @return Resulting word.
    function swapLanes(uint192 word, uint256 i, uint256 j) external pure returns (uint192) {
        if (i >= LANE_COUNT || j >= LANE_COUNT) {
            revert LengthMismatch(LANE_COUNT, i > j ? i : j);
        }
        if (i == j) return word;
        uint64 left = lane(word, i);
        uint64 right = lane(word, j);
        uint192 updated = withLane(word, i, right);
        return withLane(updated, j, left);
    }

    /// @notice Keeps only the lowest `count` lanes of a word.
    /// @param word Source word.
    /// @param count Number of lanes to keep, 0..3.
    /// @return Resulting word.
    function maskLow(uint192 word, uint256 count) external pure returns (uint192) {
        if (count > LANE_COUNT) revert LengthMismatch(LANE_COUNT, count);
        if (count == 0) return uint192(0);
        uint256 bits = count * LANE_BITS;
        uint192 mask = type(uint192).max >> (192 - bits);
        return word & mask;
    }

    /// @notice Packs a flat array holding up to three values.
    /// @param values Values for lanes 0, 1 and 2 in order.
    /// @return word Packed word with unused lanes left at zero.
    function packArray(uint64[] calldata values) external pure returns (uint192 word) {
        if (values.length > LANE_COUNT) revert LengthMismatch(LANE_COUNT, values.length);
        for (uint256 i = 0; i < values.length; i++) {
            word |= uint192(values[i]) << (i * LANE_BITS);
        }
    }

    /// @notice Packs and stores a word through the admin path.
    /// @param a Value stored in lane 0.
    /// @param b Value stored in lane 1.
    /// @param c Value stored in lane 2.
    /// @return word The stored word.
    function store(uint64 a, uint64 b, uint64 c) external onlyAdmin returns (uint192 word) {
        if (frozen) revert ContractFrozen();
        word = pack(a, b, c);
        lastWord = word;
        writeCount += 1;
        emit WordStored(word, a, b, c, msg.sender);
    }

    /// @notice Packs and stores several words from one flat array.
    /// @param flat Values in groups of three: a0, b0, c0, a1, b1, c1, ...
    /// @return stored Number of words written.
    function storeMany(uint64[] calldata flat) external onlyAdmin returns (uint256 stored) {
        if (frozen) revert ContractFrozen();
        if (flat.length == 0 || flat.length % LANE_COUNT != 0) {
            revert LengthMismatch(LANE_COUNT, flat.length);
        }
        for (uint256 i = 0; i < flat.length; i += LANE_COUNT) {
            uint192 word = pack(flat[i], flat[i + 1], flat[i + 2]);
            lastWord = word;
            writeCount += 1;
            stored += 1;
            emit WordStored(word, flat[i], flat[i + 1], flat[i + 2], msg.sender);
        }
    }

    /// @notice Returns the lanes of the most recently stored word.
    /// @return a Lane 0 value.
    /// @return b Lane 1 value.
    /// @return c Lane 2 value.
    function readStored() external view returns (uint64 a, uint64 b, uint64 c) {
        return unpack(lastWord);
    }

    /// @notice Returns true when two words carry identical lanes.
    /// @param left First word.
    /// @param right Second word.
    /// @return True when both words are equal.
    function sameWord(uint192 left, uint192 right) external pure returns (bool) {
        return left == right;
    }
}
