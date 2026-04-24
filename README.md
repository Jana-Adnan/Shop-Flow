# 🚀 ShopFlow: The Intelligent Distributed Commerce System
# ═══════════════════════════════════════════════════════════════

Welcome to **ShopFlow**! This project is a professional-grade example of a **Distributed System**. Instead of one giant, messy database, we split the app into two specialized "Brains" that talk to each other. 

Think of it like a **Bank (System A)** and a **Warehouse (System B)**. The Bank knows *who you are*, and the Warehouse knows *what is on the shelves*.

---

## 🗺️ Code Navigation Map
If you want to see the actual code, here is where to look:
*   **The Orchestrator (The Brain)**: `flutter_app/lib/services/service.dart` (Class: `ApiService`)
*   **System A (The Identity Registry)**: `flutter_app/lib/services/a.dart` (Class: `SystemA` & `ABIA`)
*   **System B (The Inventory Master)**: `flutter_app/lib/services/b.dart` (Class: `SystemB` & `ABIB`)
*   **Data Models**: `flutter_app/lib/models/` (Where we define `Product`, `Order`, etc.)

---

## 🏦 1. System A: The "Identity & Legal" Branch
**File:** `flutter_app/lib/services/a.dart`

System A is the "Buyer's Side." It handles personal data, shopping carts, and receipts. It doesn't care how much a product costs; it only cares that *you* want it.

### 🔍 Function Spotlight:
*   **`createBuyerAccount()`**: 
    *   *What it does:* Writes a "Birth Certificate" for a new user in the database.
    *   *Undergrad View:* Just a basic SQL `INSERT` or Firestore `set()` that gives a user a name and an empty cart.
*   **`persistCartState()`**: 
    *   *How it works:* Every time you tap "Add to Cart," this function saves your cart to the cloud.
    *   *Relatable:* Like a "Save Game" button for your shopping list. If your phone dies, your cart is still there when you log back in.
*   **`finalizeOrderRecord()`**: 
    *   *Communication:* It takes a list of items and generates a permanent, unchangeable receipt.
    *   *Logic:* It stamps the current time and calculates a "fake" delivery date (+3 days).
*   **`trackTagInterest()`**: 
    *   *Internal Case:* It watches what categories you look at and adds them to a "Taste Profile" array.

---

## 📦 2. System B: The "Warehouse & Financial" Branch
**File:** `flutter_app/lib/services/b.dart`

System B is the "Seller's Side." It tracks stock levels, item descriptions, and how much money sellers are making.

### 🔍 Function Spotlight:
*   **`verifyStock()`**: 
    *   *The Logic:* A "Read-Only" check. It looks at the shelf and says "Yes, we have 5" or "No, we are out."
    *   *Undergrad View:* A simple `if (quantityInDb >= quantityRequested)`.
*   **`commitStockReduction()`**: 
    *   *Crucial Detail:* This is **Atomic**. It subtracts from the stock. 
    *   *The "Why":* If two people buy the last item at the exact same millisecond, this ensures we don't accidentally sell -1 items.
*   **`logExternalSale()`**: 
    *   *What it does:* It writes a "Sales Ledger" for the seller.
    *   *Communication:* It records the buyer's name (from System A) and the total price.
*   **`getSellerFinancials()`**: 
    *   *Workings:* It loops through every sale ever made by a seller and adds up the total profit.

---

## 🧠 3. ApiService: The Great Connector (The API)
**File:** `flutter_app/lib/services/service.dart`

This is the most important file. It sits in the middle and tells System A and System B what to do. The UI (the buttons and screens) **only** talks to this file.

### 🔄 How the API Connects Them (Activity Examples):

#### **A. The "Check Out" Process (The Handshake)**
When you hit "Check Out," the `createOrder()` function runs a complex sequence:
1.  **Check B**: "System B, do we have enough stock for all these items?" 
2.  **Verify**: If B says "No," we stop and show an error.
3.  **Update B**: "System B, reduce the stock and tell the sellers they made money."
4.  **Update A**: "System A, create a receipt for the buyer and clear their cart."
*   **Relatable:** It's like a waiter (ApiService) checking with the Kitchen (System B) before taking the Customer's (System A) money.

#### **B. The "80/20" Recommendations**
The `getRecommendations()` function is a "Matchmaker":
1.  **Ask A**: "What does this user like?" (Gets `viewed_tags`).
2.  **Ask B**: "Give me every product in the warehouse."
3.  **The Logic**: It picks 8 items that match the user's tags (80%) and 2 random items (20%) so the user sees new things.

---

## 📊 4. Data Collection & Variables
| Variable Name | System | What it stores | Relatable Example |
| :--- | :--- | :--- | :--- |
| `uid` | A & B | The User ID | Your SSN or Student ID. |
| `cart_item_ids` | A | List of Product IDs | A sticky note on your fridge. |
| `quantity` | B | Number of items | How many apples are in the bin. |
| `requiresApproval` | B | True/False | "Ask your parents before buying." |
| `viewed_tags` | A | Your interests | "I like Tech and Pizza." |

---

## 🎓 Why This Structure? (The Undergrad "Aha!" Moment)
1.  **Independence**: We can wipe all Inventory (System B) without deleting our Users (System A).
2.  **Security**: System B (The Warehouse) never sees your credit card or personal profile; it just sees a "User ID."
3.  **Scalability**: If our warehouse gets too big, we can move System B to a faster server without touching System A at all.

---
**Final Note:** Every function in this project has a specific comment above it in the code explaining these details even further. Happy Coding!
