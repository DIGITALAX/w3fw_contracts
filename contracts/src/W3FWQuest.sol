// SPDX-License-Identifier: UNLICENSE

pragma solidity ^0.8.28;
import "./W3FWErrors.sol";
import "./W3FWAccessControl.sol";
import "./W3FWLibrary.sol";
import "@openzeppelin/contracts/token/ERC721/IERC721.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

interface IW3FWNFT {
    function questMint(address to, string memory uri) external returns (uint256);
}

contract W3FWQuest {
    W3FWAccessControl private _accessControl;
    IW3FWNFT private _nftContract;
    uint256 private _stepCounter;

    modifier onlyAdmin() {
        if (!_accessControl.isAdmin(msg.sender)) {
            revert W3FWErrors.Unauthorized();
        }
        _;
    }

    mapping(uint256 => W3FWLibrary.StepConfig) private _stepConfigs;
    mapping(uint256 => mapping(uint8 => W3FWLibrary.StepLang)) private _stepLangs;
    mapping(uint256 => W3FWLibrary.ERC721Gate[]) private _stepERC721Gates;
    mapping(uint256 => W3FWLibrary.ERC20Gate[]) private _stepERC20Gates;
    mapping(address => W3FWLibrary.QuestProfile) private _profiles;
    mapping(uint256 => mapping(uint8 => mapping(address => bool))) private _stepCompletedBy;

    event StepAdded(uint256 indexed stepNumber);
    event StepLangAdded(uint256 indexed stepNumber, uint8 indexed langId);
    event StepRemoved(uint256 indexed stepNumber);
    event StepCompleted(
        address indexed user,
        uint256 indexed stepNumber,
        uint256 timestamp,
        uint8 langId,
        bool mintSkipped
    );
    event StepMinted(
        address indexed user,
        uint256 indexed stepNumber,
        uint256 tokenId,
        uint8 langId,
        string uri
    );

    constructor(address accessControlAddr) {
        _accessControl = W3FWAccessControl(accessControlAddr);
        _stepCounter = 0;
    }

    function addStep(
        uint256 minGateThreshold,
        W3FWLibrary.ERC721Gate[] calldata erc721Gates,
        W3FWLibrary.ERC20Gate[] calldata erc20Gates,
        bool allGatesRequired
    ) external onlyAdmin returns (uint256) {
        _stepCounter++;
        uint256 stepNumber = _stepCounter;

        W3FWLibrary.StepConfig storage config = _stepConfigs[stepNumber];
        config.minGateThreshold = minGateThreshold;
        config.allGatesRequired = allGatesRequired;
        config.exists = true;

        for (uint256 i = 0; i < erc721Gates.length; i++) {
            _stepERC721Gates[stepNumber].push(erc721Gates[i]);
        }

        for (uint256 i = 0; i < erc20Gates.length; i++) {
            _stepERC20Gates[stepNumber].push(erc20Gates[i]);
        }

        emit StepAdded(stepNumber);
        return stepNumber;
    }

    function addStepLang(
        uint256 stepNumber,
        string calldata uri,
        string[] calldata mintUris,
        uint8 langId
    ) external onlyAdmin {
        if (!_stepConfigs[stepNumber].exists) {
            revert W3FWErrors.StepDoesNotExist();
        }

        W3FWLibrary.StepLang storage stepLang = _stepLangs[stepNumber][langId];
        stepLang.uri = uri;
        stepLang.exists = true;

        for (uint256 i = 0; i < mintUris.length; i++) {
            stepLang.mintUris.push(mintUris[i]);
        }

        emit StepLangAdded(stepNumber, langId);
    }

    function removeStep(uint256 stepNumber) external onlyAdmin {
        if (!_stepConfigs[stepNumber].exists) {
            revert W3FWErrors.StepDoesNotExist();
        }

        delete _stepConfigs[stepNumber];
        delete _stepERC721Gates[stepNumber];
        delete _stepERC20Gates[stepNumber];

        emit StepRemoved(stepNumber);
    }

    function completeStep(uint256 stepNumber, uint8 langId) external {
        if (!_stepConfigs[stepNumber].exists) {
            revert W3FWErrors.StepDoesNotExist();
        }

        W3FWLibrary.StepLang storage stepLang = _stepLangs[stepNumber][langId];
        if (!stepLang.exists) {
            revert W3FWErrors.StepDoesNotExist();
        }

        if (_stepCompletedBy[stepNumber][langId][msg.sender]) {
            revert W3FWErrors.StepAlreadyCompleted();
        }

        W3FWLibrary.QuestProfile storage profile = _profiles[msg.sender];
        uint256 currentLangStep = profile.currentStepByLang[langId];

        if (stepNumber > 1) {
            if (currentLangStep < stepNumber - 1) {
                revert W3FWErrors.PreviousStepNotCompleted();
            }
        }

        bool gatesPassed = _checkGates(stepNumber, msg.sender);

        _stepCompletedBy[stepNumber][langId][msg.sender] = true;

        if (stepNumber > currentLangStep) {
            profile.currentStepByLang[langId] = stepNumber;
        }

        W3FWLibrary.StepCompletion memory completion;
        completion.stepNumber = stepNumber;
        completion.completedAt = block.timestamp;
        completion.langId = langId;

        if (stepLang.mintUris.length > 0) {
            if (!gatesPassed) {
                completion.mintSkipped = true;
            } else {
                if (address(_nftContract) == address(0)) {
                    revert W3FWErrors.NFTContractNotSet();
                }

                uint256[] memory tokenIds = new uint256[](stepLang.mintUris.length);
                for (uint256 i = 0; i < stepLang.mintUris.length; i++) {
                    uint256 tokenId = _nftContract.questMint(msg.sender, stepLang.mintUris[i]);
                    tokenIds[i] = tokenId;
                    emit StepMinted(msg.sender, stepNumber, tokenId, langId, stepLang.mintUris[i]);
                }
                completion.mintedTokenIds = tokenIds;
            }
        }

        profile.completions.push(completion);

        emit StepCompleted(msg.sender, stepNumber, block.timestamp, langId, completion.mintSkipped);
    }

    function _checkGates(uint256 stepNumber, address user) internal view returns (bool) {
        uint256 totalGates = _stepERC721Gates[stepNumber].length + _stepERC20Gates[stepNumber].length;

        if (totalGates == 0) {
            return true;
        }

        uint256 gatesMet = 0;

        for (uint256 i = 0; i < _stepERC721Gates[stepNumber].length; i++) {
            W3FWLibrary.ERC721Gate memory gate = _stepERC721Gates[stepNumber][i];
            uint256 balance = IERC721(gate.token).balanceOf(user);
            if (balance >= gate.requiredAmount) {
                gatesMet++;
            }
        }

        for (uint256 i = 0; i < _stepERC20Gates[stepNumber].length; i++) {
            W3FWLibrary.ERC20Gate memory gate = _stepERC20Gates[stepNumber][i];
            uint256 balance = IERC20(gate.token).balanceOf(user);
            if (balance >= gate.requiredAmount) {
                gatesMet++;
            }
        }

        W3FWLibrary.StepConfig storage config = _stepConfigs[stepNumber];
        uint256 minThreshold = config.minGateThreshold;

        if (config.allGatesRequired) {
            if (minThreshold == 0) {
                minThreshold = totalGates;
            }
            return gatesMet >= minThreshold;
        } else {
            if (minThreshold == 0) {
                minThreshold = 1;
            }
            return gatesMet >= minThreshold;
        }
    }

    function hasCompletedStep(uint256 stepNumber, address user, uint8 langId) external view returns (bool) {
        return _stepCompletedBy[stepNumber][langId][user];
    }

    function getCurrentStepByLang(address user, uint8 langId) external view returns (uint256) {
        return _profiles[user].currentStepByLang[langId];
    }

    function getStepConfig(uint256 stepNumber) external view returns (W3FWLibrary.StepConfig memory) {
        return _stepConfigs[stepNumber];
    }

    function getStepLang(uint256 stepNumber, uint8 langId) external view returns (W3FWLibrary.StepLang memory) {
        return _stepLangs[stepNumber][langId];
    }

    function getStepERC721Gates(uint256 stepNumber) external view returns (W3FWLibrary.ERC721Gate[] memory) {
        return _stepERC721Gates[stepNumber];
    }

    function getStepERC20Gates(uint256 stepNumber) external view returns (W3FWLibrary.ERC20Gate[] memory) {
        return _stepERC20Gates[stepNumber];
    }

    function getStepCounter() external view returns (uint256) {
        return _stepCounter;
    }

    function getCompletions(address user) external view returns (W3FWLibrary.StepCompletion[] memory) {
        return _profiles[user].completions;
    }

    function getAccessControl() external view returns (address) {
        return address(_accessControl);
    }

    function getNFTContract() external view returns (address) {
        return address(_nftContract);
    }

    function setNFTContract(address nftContractAddr) external onlyAdmin {
        _nftContract = IW3FWNFT(nftContractAddr);
    }

    function setAccessControl(address accessControlAddr) external onlyAdmin {
        _accessControl = W3FWAccessControl(accessControlAddr);
    }
}