// SPDX-License-Identifier: UNLICENSE

pragma solidity ^0.8.28;

contract W3FWLibrary {
    struct ERC721Gate {
        address token;
        uint256 requiredAmount;
    }

    struct ERC20Gate {
        address token;
        uint256 requiredAmount;
    }

    struct StepConfig {
        uint256 minGateThreshold;
        bool allGatesRequired;
        bool exists;
    }

    struct StepLang {
        string uri;
        string[] mintUris;
        bool exists;
    }

    struct StepCompletion {
        uint256 stepNumber;
        uint256 completedAt;
        uint256[] mintedTokenIds;
        uint8 langId;
        bool mintSkipped;
    }

    struct QuestProfile {
        mapping(uint8 => uint256) currentStepByLang;
        StepCompletion[] completions;
    }
}