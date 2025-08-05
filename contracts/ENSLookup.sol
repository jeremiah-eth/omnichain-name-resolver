// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IENS {
    function resolver(bytes32 node) external view returns (address);
}

interface IENSResolver {
    function addr(bytes32 node) external view returns (address);
}

contract ENSLookup {
    address public constant ENS_REGISTRY = 0x00000000000C2E074eC69A0dFb2997BA6C7d2e1e;

    function resolve(string memory name) public view returns (address) {
        bytes32 node = namehash(name);
        IENS ens = IENS(ENS_REGISTRY);
        address resolverAddr = ens.resolver(node);
        if (resolverAddr == address(0)) {
            return address(0);
        }
        IENSResolver resolver = IENSResolver(resolverAddr);
        return resolver.addr(node);
    }

    function namehash(string memory name) public pure returns (bytes32) {
        bytes32 node = 0x0000000000000000000000000000000000000000000000000000000000000000;
        if (bytes(name).length == 0) {
            return node;
        }
        bytes memory nameBytes = bytes(name);
        uint256 length = nameBytes.length;
        bytes memory label = new bytes(length);
        uint256 labelLength = 0;
        for (uint256 i = length; i > 0; i--) {
            if (nameBytes[i - 1] == ".") {
                if (labelLength > 0) {
                    node = keccak256(abi.encodePacked(node, keccak256(slice(label, length - labelLength, labelLength))));
                    labelLength = 0;
                }
            } else {
                label[length - labelLength - 1] = nameBytes[i - 1];
                labelLength++;
            }
        }
        if (labelLength > 0) {
            node = keccak256(abi.encodePacked(node, keccak256(slice(label, length - labelLength, labelLength))));
        }
        return node;
    }

    function slice(bytes memory data, uint256 start, uint256 length) internal pure returns (bytes memory) {
        bytes memory result = new bytes(length);
        for (uint256 i = 0; i < length; i++) {
            result[i] = data[start + i];
        }
        return result;
    }
}