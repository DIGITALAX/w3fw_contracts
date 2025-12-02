// SPDX-License-Identifier: UNLICENSE

pragma solidity ^0.8.28;

contract W3FWErrors {
    error Unauthorized();
    error AlreadyExists();
    error CantRemoveSelf();
    error StepDoesNotExist();
    error PreviousStepNotCompleted();
    error StepAlreadyCompleted();
    error InsufficientERC721Balance(address token, uint256 required, uint256 actual);
    error InsufficientERC20Balance(address token, uint256 required, uint256 actual);
    error MinGateThresholdNotMet(uint256 required, uint256 met);
    error InvalidStepNumber();
    error InvalidStepNumbers();
    error ZeroAddress();
    error MintNotEnabled();
    error NFTContractNotSet();
}