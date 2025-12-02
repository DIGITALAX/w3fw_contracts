// SPDX-License-Identifier: UNLICENSE

pragma solidity ^0.8.28;
import "./W3FWErrors.sol";
import "@openzeppelin/contracts/token/ERC721/ERC721.sol";

contract W3FWAccessControl {
    string public symbol;
    string public name;
    bool public adminControlRevoked;

    mapping(address => bool) private _admins;

    event AdminAdded(address indexed admin);
    event AdminRemoved(address indexed admin);
    event AdminRevoked();

    modifier onlyAdmin() {
        if (adminControlRevoked) {
            revert W3FWErrors.Unauthorized();
        }
        if (!_admins[msg.sender]) {
            revert W3FWErrors.Unauthorized();
        }
        _;
    }

    constructor() {
        _admins[msg.sender] = true;
        symbol = "AC";
        name = "AccessControl";
    }

    function addAdmin(address admin) external onlyAdmin {
        if (_admins[admin]) {
            revert W3FWErrors.AlreadyExists();
        }
        _admins[admin] = true;
        emit AdminAdded(admin);
    }

    function removeAdmin(address admin) external onlyAdmin {
        if (admin == msg.sender) {
            revert W3FWErrors.CantRemoveSelf();
        }
        if (!_admins[admin]) {
            revert W3FWErrors.Unauthorized();
        }
        _admins[admin] = false;
        emit AdminRemoved(admin);
    }

    function isAdmin(address _address) public view returns (bool) {
        return _admins[_address];
    }

    function revokeAdminControl() external onlyAdmin {
        adminControlRevoked = true;
        emit AdminRevoked();
    }
}
