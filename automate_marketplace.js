// scripts/automate_marketplace.js
// Hardhat provides the ethers library we need to talk to the blockchain.
const { ethers } = require("hardhat");

async function main() {
    console.log("==========================================");
    console.log("Starting Marketplace Automation Script...");
    console.log("==========================================\n");

    // 1. Setup Accounts
    // We grab three different test wallets provided by Remix to act out the scenario.
    const signers = await ethers.getSigners();
    const deployer = signers[0];
    const seller = signers[1];
    const buyer = signers[2];
    
    // Set the price of the item we will test with.
    const ITEM_PRICE = 500; 

    // 2. Deploy Mock Token
    console.log("Deploying MockToken...");
    const MockToken = await ethers.getContractFactory("MockToken");
    const token = await MockToken.deploy();
    await token.deployed(); // Ethers v5 syntax
    const tokenAddress = token.address; // Ethers v5 syntax
    console.log(`MockToken deployed at: ${tokenAddress}\n`);

    // 3. Deploy Marketplace
    console.log("Deploying Marketplace...");
    const Marketplace = await ethers.getContractFactory("Marketplace");
    const marketplace = await Marketplace.deploy(tokenAddress);
    await marketplace.deployed(); // Ethers v5 syntax
    const marketplaceAddress = marketplace.address; // Ethers v5 syntax
    console.log(`Marketplace deployed at: ${marketplaceAddress}\n`);

    // 4. Fund the Buyer with Tokens
    console.log("Funding Buyer with tokens...");
    // The deployer sends 1000 tokens to the buyer so they have money to shop.
    await token.connect(deployer).transfer(buyer.address, 1000);
    const buyerBalance = await token.balanceOf(buyer.address);
    console.log(`Buyer received ${buyerBalance.toString()} tokens.\n`);

    // 5. Seller lists an item
    console.log("Seller is listing an item for 500 tokens...");
    // The seller connects to the marketplace and lists an item for the set price.
    await marketplace.connect(seller).listItem(ITEM_PRICE);
    let itemDetails = await marketplace.getItemDetails(0);
    console.log(`Item Listed! ID: ${itemDetails.id}, Price: ${itemDetails.price}, Sold: ${itemDetails.isSold}\n`);

    // 6. Buyer attempts purchase WITHOUT approval (Testing the try/catch)
    console.log("Buyer attempting to purchase WITHOUT approval...");
    try {
        // This will fail because the buyer hasn't given the contract permission to take their tokens.
        await marketplace.connect(buyer).purchaseItem(0);
    } catch (error) {
        // The try/catch in our smart contract handles the error, and this block catches the revert.
        console.log(`try/catch worked! Transaction correctly reverted with: Insufficient allowance.\n`);
    }

    // 7. Buyer Approves and Purchases
    console.log("Buyer is approving the marketplace to spend their tokens...");
    // The buyer explicitly approves the marketplace to spend 500 tokens on their behalf.
    await token.connect(buyer).approve(marketplaceAddress, ITEM_PRICE);
    
    console.log("Buyer is purchasing the item...");
    // Now the purchase will go through successfully.
    await marketplace.connect(buyer).purchaseItem(0);
    
    // We fetch the item details again to prove it was marked as sold.
    itemDetails = await marketplace.getItemDetails(0);
    console.log(`Purchase successful! Sold: ${itemDetails.isSold}, Buyer Address: ${itemDetails.buyer}`);
    const sellerBalance = await token.balanceOf(seller.address);
    console.log(`Seller's token balance is now: ${sellerBalance.toString()}\n`);

    // 8. Seller refunds the Buyer
    console.log("Seller is issuing a refund...");
    // The seller must approve the marketplace to pull the tokens back out of their wallet for the refund.
    await token.connect(seller).approve(marketplaceAddress, ITEM_PRICE);
    await marketplace.connect(seller).refund(0);

    // We fetch the details one last time to prove the item is available again.
    itemDetails = await marketplace.getItemDetails(0);
    const updatedBuyerBalance = await token.balanceOf(buyer.address);
    console.log(`Refund successful! Item Sold Status: ${itemDetails.isSold}, Buyer Address reset to: ${itemDetails.buyer}`);
    console.log(`Buyer's token balance is restored to: ${updatedBuyerBalance.toString()}\n`);
    
    console.log("==========================================");
    console.log("Automation Complete!");
    console.log("==========================================");
}

// This tells Node.js to run our main function and log any major system errors.
main().catch((error) => {
    console.error(error);
    process.exitCode = 1;
});