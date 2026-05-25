# Authorization-Governed Vault System

This project replaces the unrelated ERC-20 submission with the required two-contract vault system.

## What is implemented

- `AuthorizationManager.sol` verifies off-chain EIP-712 authorizations and marks them as consumed exactly once.
- `SecureVault.sol` accepts native currency deposits and only releases funds after the authorization manager approves the withdrawal.
- `scripts/deploy.js` deploys both contracts in the required order and writes the result to `deployments/<network>.json`.
- `tests/system.spec.js` covers deposits, successful withdrawals, replay protection, and access restriction.
- `docker-compose.yml` starts a local Hardhat node and deploys the contracts automatically.

## Local setup

Install dependencies and compile:

```bash
npm install
npm run compile
```

Run the test suite:

```bash
npm test
```

## Local deployment

Start the full local stack:

```bash
docker compose up --build
```

The deployer container prints the chain id and both contract addresses to the logs and writes them to:

`deployments/localhost.json`

## How authorization works

The vault does not verify signatures itself. It forwards every withdrawal request to the authorization manager, which checks that the signed authorization binds all of these fields:

- vault address
- chain id
- recipient
- amount
- unique authorization id

The authorization manager also binds the signature to a trusted off-chain signer configured at deployment time.

## Manual withdrawal flow

1. Deposit ETH into the vault with a transaction such as `vault.deposit({ value: ethers.parseEther("1") })` or by sending native currency directly to the vault address.
2. Create an EIP-712 signature off-chain using the trusted authorizer account and the deployment values printed by the deploy script.
3. Call `withdraw(recipient, amount, authorizationId, signature)` on `SecureVault`.
4. The authorization manager consumes the authorization and the vault transfers funds only once.

## Default local accounts

If you run `hardhat node`, it exposes unlocked development accounts. The second account is used as the trusted authorizer during deployment, and the deployment script logs that address for convenience.

## Notes for reviewers

- Deposits are accepted through `receive()` and `deposit()`.
- Withdrawal state is updated before value transfer.
- Replay attempts revert with `AUTH_ALREADY_USED`.
- Unauthorized manager calls revert with `AUTH_ONLY_VAULT`.

## EIP-712 signing example (ethers.js)

Use the trusted authorizer account to sign the withdrawal authorization off-chain. Example using `ethers`:

```javascript
const { ethers } = require("ethers");

const domain = {
  name: "AuthorizationManager",
  version: "1",
  chainId: 31337,
  verifyingContract: authorizationManagerAddress,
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

const value = {
  vault: secureVaultAddress,
  chainId: 31337,
  recipient: recipientAddress,
  amount: ethers.parseEther("0.1"),
  authorizationId: authorizationIdBytes32,
};

const signature = await authorizer._signTypedData(domain, types, value);
// send `signature` and `authorizationId` to the recipient to call withdraw
```

## Submission bundle

I packaged the repository into `submission.zip` at the project root. It contains the full project, tests, Docker files, and `deployments/localhost.json` produced by the local deployer.

If you prefer a commit instead, I can create a git branch and prepare a clean commit for review.
