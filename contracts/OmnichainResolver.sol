```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@layerzerolabs/solidity-examples/contracts/lzApp/NonblockingLzApp.sol";
import "./ENSLookup.sol";
import "./LensLookup.sol";

contract OmnichainResolver is NonblockingLzApp, Ownable {
    ENSLookup public ensLookup;
    LensLookup public lensLookup;
    mapping(string => address) private resolvedNames;
    mapping(uint16 => bytes) public trustedRemoteLookup;
    string public ccipReadUrl;

    event NameResolved(string name, address resolvedAddress);
    event CrossChainRequest(uint16 dstChainId, string name);
    event CCIPReadTriggered(string name, string url);

    constructor(address _lzEndpoint, string memory _ccipReadUrl) NonblockingLzApp(_lzEndpoint) Ownable(msg.sender) {
        ensLookup = new ENSLookup();
        lensLookup = new LensLookup();
        ccipReadUrl = _ccipReadUrl;
    }

    function getResolvedName(string calldata name) external view returns (address) {
        return resolvedNames[name];
    }

    function resolveName(string calldata name) external returns (address) {
        if (isEnsName(name)) {
            address resolved = ensLookup.resolve(name);
            if (resolved != address(0)) {
                resolvedNames[name] = resolved;
                emit NameResolved(name, resolved);
                return resolved;
            }
        }

        if (isLensName(name)) {
            address resolved = lensLookup.resolve(name);
            if (resolved != address(0)) {
                resolvedNames[name] = resolved;
                emit NameResolved(name, resolved);
                return resolved;
            }
        }

        uint16 dstChainId = getDestinationChainId(name);
        if (trustedRemoteLookup[dstChainId].length > 0) {
            _sendCrossChainRequest(dstChainId, name);
            emit CrossChainRequest(dstChainId, name);
            revert("Cross-chain resolution initiated, please wait");
        }

        emit CCIPReadTriggered(name, ccipReadUrl);
        revert(string(abi.encodePacked("CCIP-Read: ", ccipReadUrl, "?name=", name)));
    }

    function _sendCrossChainRequest(uint16 _dstChainId, string memory _name) internal {
        bytes memory payload = abi.encode(_name);
        _lzSend(
            _dstChainId,
            payload,
            payable(msg.sender),
            address(0x0),
            bytes(""),
            msg.value
        );
    }

    function _nonblockingLzReceive(
        uint16 _srcChainId,
        bytes memory /* _srcAddress */,
        uint64 /* _nonce */,
        bytes memory _payload
    ) internal virtual override {
        (string memory name, address resolvedAddress) = abi.decode(_payload, (string, address));
        if (resolvedAddress != address(0)) {
            resolvedNames[name] = resolvedAddress;
            emit NameResolved(name, resolvedAddress);
        }
    }

    function setTrustedRemote(uint16 _dstChainId, bytes calldata _remoteAddress) external onlyOwner {
        trustedRemoteLookup[_dstChainId] = _remoteAddress;
    }

    function isEnsName(string memory name) internal pure returns (bool) {
        bytes memory nameBytes = bytes(name);
        if (nameBytes.length < 4) return false;
        return (nameBytes[nameBytes.length - 4] == bytes1(".") &&
                nameBytes[nameBytes.length - 3] == bytes1("e") &&
                nameBytes[nameBytes.length - 2] == bytes1("t") &&
                nameBytes[nameBytes.length - 1] == bytes1("h"));
    }

    function isLensName(string memory name) internal pure returns (bool) {
        bytes memory nameBytes = bytes(name);
        if (nameBytes.length < 5) return false;
        return (nameBytes[nameBytes.length - 5] == bytes1(".") &&
                nameBytes[nameBytes.length - 4] == bytes1("l") &&
                nameBytes[nameBytes.length - 3] == bytes1("e") &&
                nameBytes[nameBytes.length - 2] == bytes1("n") &&
                nameBytes[nameBytes.length - 1] == bytes1("s"));
    }

    function getDestinationChainId(string memory name) internal pure returns (uint16) {
        if (isEnsName(name)) return 101; // Ethereum Mainnet LayerZero ID
        if (isLensName(name)) return 137; // Polygon Mainnet LayerZero ID
        return 0; // Invalid, triggers CCIP-Read
    }
}
```