// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ReentrancyGuard} from "./libs/ReentrancyGuard.sol";

import {AuthorizationManager} from "./AuthorizationManager.sol";

contract SecureVault is ReentrancyGuard {
    AuthorizationManager public immutable authorizationManager;
    uint256 public accountedBalance;

    event Deposit(
        address indexed depositor,
        uint256 amount,
        uint256 balanceAfter
    );
    event Withdrawal(
        address indexed recipient,
        uint256 amount,
        bytes32 indexed authorizationId,
        uint256 balanceAfter
    );

    constructor(address authorizationManagerAddress) {
        require(
            authorizationManagerAddress != address(0),
            "VAULT_MANAGER_REQUIRED"
        );
        authorizationManager = AuthorizationManager(
            authorizationManagerAddress
        );
    }

    receive() external payable {
        _acceptDeposit();
    }

    function deposit() external payable {
        _acceptDeposit();
    }

    function withdraw(
        address payable recipient,
        uint256 amount,
        bytes32 authorizationId,
        bytes calldata signature
    ) external nonReentrant {
        require(recipient != address(0), "VAULT_RECIPIENT_REQUIRED");
        require(amount > 0, "VAULT_AMOUNT_REQUIRED");
        require(accountedBalance >= amount, "VAULT_INSUFFICIENT_BALANCE");

        require(
            authorizationManager.verifyAuthorization(
                address(this),
                recipient,
                amount,
                authorizationId,
                signature
            ),
            "VAULT_AUTH_FAILED"
        );

        accountedBalance -= amount;

        (bool sent, ) = recipient.call{value: amount}("");
        require(sent, "VAULT_TRANSFER_FAILED");

        emit Withdrawal(recipient, amount, authorizationId, accountedBalance);
    }

    function _acceptDeposit() internal {
        require(msg.value > 0, "VAULT_DEPOSIT_REQUIRED");
        accountedBalance += msg.value;
        emit Deposit(msg.sender, msg.value, accountedBalance);
    }
}
