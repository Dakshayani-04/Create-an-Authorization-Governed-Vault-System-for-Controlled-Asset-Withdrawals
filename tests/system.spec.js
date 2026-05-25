const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("SecureVault system", function () {
  async function deployFixture() {
    const [deployer, trustedAuthorizer, recipient, attacker] =
      await ethers.getSigners();

    const AuthorizationManager = await ethers.getContractFactory(
      "AuthorizationManager",
      deployer,
    );
    const authorizationManager = await AuthorizationManager.deploy(
      trustedAuthorizer.address,
    );
    await authorizationManager.waitForDeployment();

    const SecureVault = await ethers.getContractFactory(
      "SecureVault",
      deployer,
    );
    const secureVault = await SecureVault.deploy(
      await authorizationManager.getAddress(),
    );
    await secureVault.waitForDeployment();

    return {
      deployer,
      trustedAuthorizer,
      recipient,
      attacker,
      authorizationManager,
      secureVault,
    };
  }

  async function buildAuthorization(
    secureVault,
    trustedAuthorizer,
    recipient,
    amount,
    authorizationId,
  ) {
    const network = await ethers.provider.getNetwork();
    const domain = {
      name: "AuthorizationManager",
      version: "1",
      chainId: Number(network.chainId),
      verifyingContract: await secureVault.authorizationManager(),
    };

    const types = {
      WithdrawalAuthorization: [
        { name: "vault", type: "address" },
        { name: "chainId", type: "uint256" },
        { name: "recipient", type: "address" },
        { name: "amount", type: "uint256" },
        { name: "authorizationId", type: "bytes32" },
      ],
    };

    const message = {
      vault: await secureVault.getAddress(),
      chainId: Number(network.chainId),
      recipient: recipient.address,
      amount,
      authorizationId,
    };

    const signature = await trustedAuthorizer.signTypedData(
      domain,
      types,
      message,
    );
    return { signature, message };
  }

  it("accepts deposits, authorizes one withdrawal, and blocks replay", async function () {
    const { trustedAuthorizer, recipient, secureVault, authorizationManager } =
      await deployFixture();
    const depositAmount = ethers.parseEther("3");
    const withdrawalAmount = ethers.parseEther("1");
    const authorizationId = ethers.keccak256(ethers.toUtf8Bytes("auth-001"));

    await expect(
      recipient.sendTransaction({
        to: await secureVault.getAddress(),
        value: depositAmount,
      }),
    ).to.emit(secureVault, "Deposit");

    const { signature } = await buildAuthorization(
      secureVault,
      trustedAuthorizer,
      recipient,
      withdrawalAmount,
      authorizationId,
    );

    await expect(
      secureVault
        .connect(recipient)
        .withdraw(
          recipient.address,
          withdrawalAmount,
          authorizationId,
          signature,
        ),
    )
      .to.emit(authorizationManager, "AuthorizationConsumed")
      .and.to.emit(secureVault, "Withdrawal");

    await expect(
      secureVault
        .connect(recipient)
        .withdraw(
          recipient.address,
          withdrawalAmount,
          authorizationId,
          signature,
        ),
    ).to.be.revertedWith("AUTH_ALREADY_USED");

    expect(await secureVault.accountedBalance()).to.equal(
      depositAmount - withdrawalAmount,
    );
  });

  it("reverts when the signature is not bound to the requested recipient", async function () {
    const { trustedAuthorizer, recipient, attacker, secureVault } =
      await deployFixture();
    const authorizationId = ethers.keccak256(ethers.toUtf8Bytes("auth-002"));
    const amount = ethers.parseEther("0.5");

    await attacker.sendTransaction({
      to: await secureVault.getAddress(),
      value: amount,
    });

    const { signature } = await buildAuthorization(
      secureVault,
      trustedAuthorizer,
      recipient,
      amount,
      authorizationId,
    );

    await expect(
      secureVault
        .connect(attacker)
        .withdraw(attacker.address, amount, authorizationId, signature),
    ).to.be.revertedWith("AUTH_INVALID_SIGNER");
  });

  it("prevents direct manager calls from non-vault callers", async function () {
    const { attacker, authorizationManager } = await deployFixture();

    await expect(
      authorizationManager
        .connect(attacker)
        .verifyAuthorization(
          ethers.ZeroAddress,
          attacker.address,
          1n,
          ethers.ZeroHash,
          "0x",
        ),
    ).to.be.revertedWith("AUTH_ONLY_VAULT");
  });
});
