```typescript
import { expect } from "chai";
import { ethers, network } from "hardhat";

describe("OmnichainResolver", function () {
  let resolver: any;
  let ensLookup: any;
  let lensLookup: any;
  const ccipReadUrl = "http://localhost:3000/resolve";
  const lzEndpoint = "0x0000000000000000000000000000000000000000"; // Mock
  const ENS_REGISTRY_ADDRESS = "0x00000000000C2E074eC69A0dFb2997BA6C7d2e1e";
  const LENS_HUB_ADDRESS = "0xDb46d1Dc15589e6866E0E2F1b4e7c8B4F29e9C3B";

  beforeEach(async () => {
    const OmnichainResolver = await ethers.getContractFactory("OmnichainResolver");
    resolver = await OmnichainResolver.deploy(lzEndpoint, ccipReadUrl);
    await resolver.waitForDeployment();
    ensLookup = await ethers.getContractAt("ENSLookup", await resolver.ensLookup());
    lensLookup = await ethers.getContractAt("LensLookup", await resolver.lensLookup());
  });

  it("should revert with CCIP-Read for unresolved .eth name", async () => {
    await expect(resolver.resolveName("jerry.eth")).to.be.revertedWith(
      `CCIP-Read: ${ccipReadUrl}?name=jerry.eth`
    );
  });

  it("should revert with CCIP-Read for unresolved .lens name", async () => {
    await expect(resolver.resolveName("jerry.lens")).to.be.revertedWith(
      `CCIP-Read: ${ccipReadUrl}?name=jerry.lens`
    );
  });

  it("should correctly identify .eth name", async () => {
    expect(await resolver.isEnsName("jerry.eth")).to.be.true;
    expect(await resolver.isEnsName("jerry.lens")).to.be.false;
    expect(await resolver.isEnsName("jerry")).to.be.false;
  });

  it("should correctly identify .lens name", async () => {
    expect(await resolver.isLensName("jerry.lens")).to.be.true;
    expect(await resolver.isLensName("jerry.eth")).to.be.false;
    expect(await resolver.isLensName("jerry")).to.be.false;
  });

  it("should return correct destination chain ID", async () => {
    expect(await resolver.getDestinationChainId("jerry.eth")).to.equal(101);
    expect(await resolver.getDestinationChainId("jerry.lens")).to.equal(137);
    expect(await resolver.getDestinationChainId("jerry")).to.equal(0);
  });

  it("should resolve jerry.eth with mock and store in resolvedNames", async () => {
    const nameHash = ethers.namehash("jerry.eth");
    const mockResolver = "0x1234567890abcdef1234567890abcdef12345678";
    await network.provider.send("hardhat_setStorageAt", [
      ENS_REGISTRY_ADDRESS,
      ethers.keccak256(ethers.toUtf8Bytes(ethers.hexlify(nameHash))),
      ethers.zeroPadValue(mockResolver, 32),
    ]);
    await network.provider.send("hardhat_setStorageAt", [
      mockResolver,
      ethers.keccak256(ethers.toUtf8Bytes(ethers.hexlify(nameHash))),
      ethers.zeroPadValue("0xabcdef1234567890abcdef1234567890abcdef12", 32),
    ]);

    const resolved = await resolver.resolveName("jerry.eth");
    expect(resolved).to.equal("0xabcdef1234567890abcdef1234567890abcdef12");
    expect(await resolver.getResolvedName("jerry.eth")).to.equal("0xabcdef1234567890abcdef1234567890abcdef12");
  });

  it("should resolve jerry.lens with mock and store in resolvedNames", async () => {
    await network.provider.send("hardhat_setStorageAt", [
      LENS_HUB_ADDRESS,
      ethers.keccak256(ethers.toUtf8Bytes("jerry")),
      ethers.zeroPadValue("0x1", 32), // Profile ID 1
    ]);
    await network.provider.send("hardhat_setStorageAt", [
      LENS_HUB_ADDRESS,
      ethers.keccak256(ethers.toUtf8Bytes(ethers.hexlify(1))),
      ethers.zeroPadValue("0x1234567890abcdef1234567890abcdef12345678", 32),
    ]);

    const resolved = await resolver.resolveName("jerry.lens");
    expect(resolved).to.equal("0x1234567890abcdef1234567890abcdef12345678");
    expect(await resolver.getResolvedName("jerry.lens")).to.equal("0x1234567890abcdef1234567890abcdef12345678");
  });

  it("should handle LayerZero cross-chain response", async () => {
    const dstChainId = 101; // Ethereum
    const remoteAddress = ethers.hexlify(ethers.randomBytes(20));
    await resolver.setTrustedRemote(dstChainId, remoteAddress);

    await expect(resolver.resolveName("jerry.eth")).to.be.revertedWith(
      "Cross-chain resolution initiated, please wait"
    );

    const mockPayload = ethers.AbiCoder.defaultAbiCoder().encode(
      ["string", "address"],
      ["jerry.eth", "0x1234567890abcdef1234567890abcdef12345678"]
    );
    await resolver._nonblockingLzReceive(dstChainId, remoteAddress, 1, mockPayload);

    const resolved = await resolver.getResolvedName("jerry.eth");
    expect(resolved).to.equal("0x1234567890abcdef1234567890abcdef12345678");
  });

  it("should resolve vitalik.eth on Ethereum fork", async function () {
    if (!(network.config as any).forking?.enabled) this.skip();
    const resolved = await resolver.resolveName("vitalik.eth");
    expect(resolved).to.not.equal(ethers.ZeroAddress);
    expect(resolved).to.equal("0xd8dA6BF26964aF9D7eEd9e03E53415D37aA96045");
    expect(await resolver.getResolvedName("vitalik.eth")).to.equal("0xd8dA6BF26964aF9D7eEd9e03E53415D37aA96045");
  });
});
```