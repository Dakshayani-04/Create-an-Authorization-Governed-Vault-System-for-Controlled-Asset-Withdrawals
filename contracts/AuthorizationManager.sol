// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

// Minimal ECDSA recover helper (inlined to avoid external imports)
library _ECDSA_inline {
    function recover(
        bytes32 hash,
        bytes memory signature
    ) internal pure returns (address) {
        if (signature.length != 65) return address(0);
        bytes32 r;
        bytes32 s;
        uint8 v;
        assembly {
            r := mload(add(signature, 0x20))
            s := mload(add(signature, 0x40))
            v := byte(0, mload(add(signature, 0x60)))
        }
        if (v < 27) v += 27;
        if (v != 27 && v != 28) return address(0);
        address signer = ecrecover(hash, v, r, s);
        return signer;
    }
}

// Minimal EIP-712 base (inlined)
abstract contract _EIP712_inline {
    bytes32 private constant _EIP712_DOMAIN_TYPEHASH =
        keccak256(
            "EIP712Domain(string name,string version,uint256 chainId,address verifyingContract)"
        );
    string private _name;
    string private _version;

    constructor(string memory name_, string memory version_) {
        _name = name_;
        _version = version_;
    }

    function _domainSeparatorV4() internal view returns (bytes32) {
        return
            keccak256(
                abi.encode(
                    _EIP712_DOMAIN_TYPEHASH,
                    keccak256(bytes(_name)),
                    keccak256(bytes(_version)),
                    block.chainid,
                    address(this)
                )
            );
    }

    function _hashTypedDataV4(
        bytes32 structHash
    ) internal view returns (bytes32) {
        return
            keccak256(
                abi.encodePacked("\x19\x01", _domainSeparatorV4(), structHash)
            );
    }
}

contract AuthorizationManager is _EIP712_inline {
    bytes32 public constant AUTHORIZATION_TYPEHASH =
        keccak256(
            "WithdrawalAuthorization(address vault,uint256 chainId,address recipient,uint256 amount,bytes32 authorizationId)"
        );

    address public immutable trustedSigner;
    mapping(bytes32 => bool) public consumedAuthorizations;

    event AuthorizationConsumed(
        bytes32 indexed authorizationDigest,
        address indexed vault,
        address indexed recipient,
        uint256 amount,
        bytes32 authorizationId
    );

    constructor(address signer) _EIP712_inline("AuthorizationManager", "1") {
        require(signer != address(0), "AUTH_SIGNER_REQUIRED");
        trustedSigner = signer;
    }

    function verifyAuthorization(
        address vault,
        address recipient,
        uint256 amount,
        bytes32 authorizationId,
        bytes calldata signature
    ) external returns (bool) {
        require(msg.sender == vault, "AUTH_ONLY_VAULT");

        bytes32 structHash = keccak256(
            abi.encode(
                AUTHORIZATION_TYPEHASH,
                vault,
                block.chainid,
                recipient,
                amount,
                authorizationId
            )
        );

        bytes32 digest = _hashTypedDataV4(structHash);
        require(!consumedAuthorizations[digest], "AUTH_ALREADY_USED");

        address recoveredSigner = _ECDSA_inline.recover(digest, signature);
        require(recoveredSigner == trustedSigner, "AUTH_INVALID_SIGNER");

        consumedAuthorizations[digest] = true;
        emit AuthorizationConsumed(
            digest,
            vault,
            recipient,
            amount,
            authorizationId
        );
        return true;
    }
}
