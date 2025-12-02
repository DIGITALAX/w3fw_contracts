// SPDX-License-Identifier: UNLICENSE

pragma solidity ^0.8.28;
import "./W3FWErrors.sol";
import "./W3FWAccessControl.sol";
import "@openzeppelin/contracts/token/ERC721/ERC721.sol";

contract W3FWNFT is ERC721 {
    W3FWAccessControl private _accessControl;
    address private _quest;
    uint256 private _tokenCounter;

    modifier onlyAdmin() {
        if (!_accessControl.isAdmin(msg.sender)) {
            revert W3FWErrors.Unauthorized();
        }
        _;
    }

    modifier onlyQuest() {
        if (msg.sender != _quest) {
            revert W3FWErrors.Unauthorized();
        }
        _;
    }

    mapping(uint256 => string) private _tokenURIs;

    event TokenMinted(
        address indexed minter,
        uint256 indexed tokenId,
        string uri
    );

    constructor(
        address accessControlAddr,
        address questAddr
    ) ERC721("W3FWNFT", "W3FW2025") {
        _accessControl = W3FWAccessControl(accessControlAddr);
        _quest = questAddr;
        _tokenCounter = 0;
    }

    function questMint(
        address to,
        string memory uri
    ) external onlyQuest returns (uint256) {
        _tokenCounter++;
        _safeMint(to, _tokenCounter);
        _tokenURIs[_tokenCounter] = uri;

        emit TokenMinted(to, _tokenCounter, uri);
        return _tokenCounter;
    }

    function tokenURI(
        uint256 tokenId
    ) public view override returns (string memory) {
        return _tokenURIs[tokenId];
    }

    function getTokenCounter() public view returns (uint256) {
        return _tokenCounter;
    }

    function getAccessControl() external view returns (address) {
        return address(_accessControl);
    }

    function getQuest() external view returns (address) {
        return _quest;
    }

    function setAccessControl(address accessControlAddr) external onlyAdmin {
        _accessControl = W3FWAccessControl(accessControlAddr);
    }

    function setQuest(address questAddr) external onlyAdmin {
        _quest = questAddr;
    }
}
