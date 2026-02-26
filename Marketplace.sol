// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

/**
 * @title IERC20
 * @dev Standard interface for ERC20 tokens. We need this so our Marketplace 
 * knows how to interact with the token contract (like checking balances and moving funds).
 */
interface IERC20 {
    function transferFrom(address sender, address recipient, uint256 amount) external returns (bool);
    function approve(address spender, uint256 amount) external returns (bool);
    function balanceOf(address account) external view returns (uint256);
}

/**
 * @title Marketplace
 * @dev The main decentralized marketplace contract.
 */
contract Marketplace {
    // The specific ERC20 token that will be used to buy and sell items.
    IERC20 public token;

    // A struct to group all the properties of a single item together.
    struct Item {
        uint256 id;       // Unique ID number for the item
        address seller;   // The wallet address of the person selling it
        uint256 price;    // How many tokens the item costs
        bool isSold;      // True if purchased, false if still available
        address buyer;    // The wallet address of the person who bought it
    }

    // An array that acts as our database to store all listed items.
    Item[] public items;
    
    // A counter to keep track of the total number of items and assign unique IDs.
    uint256 public itemIdCounter;

    // Events allow external applications (like our JS script or a frontend) to listen for actions.
    event ItemListed(uint256 indexed id, address indexed seller, uint256 price);
    event ItemPurchased(uint256 indexed id, address indexed buyer, uint256 price);
    event ItemRefunded(uint256 indexed id, address indexed buyer, uint256 price);

    /**
     * @dev The constructor runs once when the contract is deployed.
     * @param _tokenAddress The contract address of the ERC20 token we want to use.
     */
    constructor(address _tokenAddress) {
        token = IERC20(_tokenAddress);
    }

    /**
     * @dev Allows users to list an item for sale.
     * @param _price The cost of the item in tokens.
     */
    function listItem(uint256 _price) public {
        // Ensure the item isn't being listed for free.
        require(_price > 0, "Price must be greater than zero");

        // Create the new item using the current counter value as its ID.
        Item memory newItem = Item({
            id: itemIdCounter,
            seller: msg.sender, // msg.sender is the person calling this function
            price: _price,
            isSold: false,
            buyer: address(0)   // Set to an empty address initially
        });

        // Save the item to our blockchain array.
        items.push(newItem);
        
        // Announce that the item was listed.
        emit ItemListed(itemIdCounter, msg.sender, _price);
        
        // Increase the counter so the next item gets a different ID.
        itemIdCounter++;
    }

    /**
     * @dev Allows users to buy an item using tokens. Uses try/catch for safety.
     * @param _itemId The ID of the item being purchased.
     */
    function purchaseItem(uint256 _itemId) public {
        // Check that the item actually exists in our array.
        require(_itemId < items.length, "Item does not exist");
        
        // Create a storage reference to the item so we can update it.
        Item storage item = items[_itemId];
        
        // Basic marketplace rules.
        require(!item.isSold, "Item is already sold");
        require(msg.sender != item.seller, "Seller cannot buy their own item");

        // SAFE TRANSFER: We use try/catch to call the token contract.
        // The buyer MUST have approved this marketplace to spend their tokens first.
        try token.transferFrom(msg.sender, item.seller, item.price) returns (bool success) {
            // If the token contract returns false, stop the transaction.
            require(success, "Token transfer failed");
            
            // If the transfer succeeds, mark the item as sold and record the buyer.
            item.isSold = true;
            item.buyer = msg.sender;
            
            emit ItemPurchased(_itemId, msg.sender, item.price);
            
        } catch Error(string memory reason) {
            // This catches specific error messages sent back by the token contract 
            // (for example, if the buyer didn't approve enough tokens).
            revert(string(abi.encodePacked("Purchase failed: ", reason)));
        } catch {
            // This catches any other unknown errors so the transaction fails safely.
            revert("Purchase failed: unknown error");
        }
    }

    /**
     * @dev Allows sellers to refund the buyer and relist the item.
     * @param _itemId The ID of the item being refunded.
     */
    function refund(uint256 _itemId) public {
        // Check that the item exists.
        require(_itemId < items.length, "Item does not exist");
        Item storage item = items[_itemId];
        
        // Ensure the item was actually sold and the caller is the original seller.
        require(item.isSold, "Item is not sold yet");
        require(msg.sender == item.seller, "Only the seller can issue a refund");

        // Temporarily hold the buyer's address.
        address previousBuyer = item.buyer;

        // SAFE TRANSFER: Moving tokens back to the buyer.
        // The seller MUST have approved the marketplace to move their tokens for the refund.
        try token.transferFrom(msg.sender, previousBuyer, item.price) returns (bool success) {
            require(success, "Token transfer failed");
            
            // Reset the item so it can be bought again.
            item.isSold = false;
            item.buyer = address(0);
            
            emit ItemRefunded(_itemId, previousBuyer, item.price);
            
        } catch Error(string memory reason) {
            revert(string(abi.encodePacked("Refund failed: ", reason)));
        } catch {
            revert("Refund failed: unknown error");
        }
    }

    /**
     * @dev Returns the full details of a specific item.
     */
    function getItemDetails(uint256 _itemId) public view returns (Item memory) {
        require(_itemId < items.length, "Item does not exist");
        return items[_itemId];
    }
}

/**
 * @title MockToken
 * @dev A simple test token so we have something to trade in Remix.
 */
contract MockToken {
    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;
    
    constructor() {
        // Give the person who deploys this contract 10,000 tokens to start.
        balanceOf[msg.sender] = 10000;
    }

    function transfer(address recipient, uint256 amount) external returns (bool) {
        require(balanceOf[msg.sender] >= amount, "Insufficient balance");
        balanceOf[msg.sender] -= amount;
        balanceOf[recipient] += amount;
        return true;
    }

    function approve(address spender, uint256 amount) external returns (bool) {
        allowance[msg.sender][spender] = amount;
        return true;
    }

    function transferFrom(address sender, address recipient, uint256 amount) external returns (bool) {
        require(balanceOf[sender] >= amount, "Insufficient balance");
        require(allowance[sender][msg.sender] >= amount, "Insufficient allowance");
        
        allowance[sender][msg.sender] -= amount;
        balanceOf[sender] -= amount;
        balanceOf[recipient] += amount;
        return true;
    }
}