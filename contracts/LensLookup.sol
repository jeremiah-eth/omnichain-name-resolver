// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface ILensHub {
    function getProfileByHandle(string memory handle) external view returns (uint256);
    function ownerOf(uint256 tokenId) external view returns (address);
}

contract LensLookup {
    address public constant LENS_HUB = 0xDB46d1DC15589e6866e0E2F1B4e7C8B4f29E9c3B;

    function resolve(string memory name) public view returns (address) {
        string memory handle = removeLensSuffix(name);
        ILensHub lensHub = ILensHub(LENS_HUB);
        uint256 profileId = lensHub.getProfileByHandle(handle);
        if (profileId == 0) {
            return address(0);
        }
        return lensHub.ownerOf(profileId);
    }

    function removeLensSuffix(string memory name) internal pure returns (string memory) {
        bytes memory nameBytes = bytes(name);
        if (nameBytes.length < 5) return name;
        if (
            nameBytes[nameBytes.length - 5] == bytes1(".") &&
            nameBytes[nameBytes.length - 4] == bytes1("l") &&
            nameBytes[nameBytes.length - 3] == bytes1("e") &&
            nameBytes[nameBytes.length - 2] == bytes1("n") &&
            nameBytes[nameBytes.length - 1] == bytes1("s")
        ) {
            bytes memory result = new bytes(nameBytes.length - 5);
            for (uint256 i = 0; i < nameBytes.length - 5; i++) {
                result[i] = nameBytes[i];
            }
            return string(result);
        }
        return name;
    }
}