#!/bin/sh
set -e

RPC_URL="${RPC_URL:-http://blockchain:8545}"
export RPC_URL

until node -e "fetch(process.env.RPC_URL).then(function (response) { if (!response.ok) throw new Error('not ready'); return response.text(); }).then(function () { process.exit(0); }).catch(function () { process.exit(1); })"; do
  sleep 1
done

npx hardhat run --network localhost scripts/deploy.js