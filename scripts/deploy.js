const fs = require("fs");
const path = require("path");

async function main() {
  const { ethers, network } = require("hardhat");
  const [deployer, authorizer] = await ethers.getSigners();

  const AuthorizationManager = await ethers.getContractFactory(
    "AuthorizationManager",
    deployer,
  );
  const authorizationManager = await AuthorizationManager.deploy(
    authorizer.address,
  );
  await authorizationManager.waitForDeployment();

  const SecureVault = await ethers.getContractFactory("SecureVault", deployer);
  const secureVault = await SecureVault.deploy(
    await authorizationManager.getAddress(),
  );
  await secureVault.waitForDeployment();

  const networkInfo = await ethers.provider.getNetwork();
  const output = {
    networkName: network.name,
    chainId: Number(networkInfo.chainId),
    deployer: deployer.address,
    trustedAuthorizer: authorizer.address,
    authorizationManager: await authorizationManager.getAddress(),
    secureVault: await secureVault.getAddress(),
  };

  const deploymentsDir = path.join(__dirname, "..", "deployments");
  fs.mkdirSync(deploymentsDir, { recursive: true });
  fs.writeFileSync(
    path.join(deploymentsDir, `${network.name || "local"}.json`),
    JSON.stringify(output, null, 2),
  );

  console.log("Deployment complete");
  console.log(JSON.stringify(output, null, 2));
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
