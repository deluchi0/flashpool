# Flash Pool 💡

A revolutionary DeFi lending protocol on Stacks featuring instant liquidity, flash loans, dynamic interest rates, and automated liquidations. Earn yield on deposits while enabling capital-efficient borrowing.

![Stacks](https://img.shields.io/badge/Stacks-2.0-purple)
![Clarity](https://img.shields.io/badge/Clarity-Smart%20Contract-blue)
![DeFi](https://img.shields.io/badge/DeFi-Lending%20Protocol-orange)
![Status](https://img.shields.io/badge/Status-Production%20Ready-success)
![Flash Loans](https://img.shields.io/badge/Flash%20Loans-Enabled-yellow)

## 🚀 Overview

Flash Pool brings advanced DeFi capabilities to Stacks with a focus on capital efficiency, instant liquidity, and risk management. Our protocol enables flash loans for arbitrage, collateralized borrowing with dynamic rates, and automated liquidations to maintain system health.

### Core Innovation

- **⚡ Flash Loans**: Borrow any amount without collateral within a single block
- **📊 Dynamic Interest Rates**: Rates adjust automatically based on utilization
- **🎯 Automated Liquidations**: Maintain protocol health with incentivized liquidations
- **💰 Dual Yield Sources**: Earn from interest payments and flash loan fees
- **🔐 Over-Collateralized Loans**: 150% collateralization for security
- **📈 Capital Efficiency**: Optimal utilization targeting for maximum yields

## 🌟 Key Features

### 1. Flash Loans
- Borrow up to entire pool liquidity
- 0.3% flat fee
- Same-block repayment required
- Perfect for arbitrage and liquidations

### 2. Dynamic Interest Model
```
Utilization < 80%: Base Rate + Linear increase
Utilization > 80%: Accelerated rate increase
Max Rate: 20% APY (at high utilization)
```

### 3. Lending & Borrowing
- **Deposits**: Earn variable APY based on utilization
- **Borrows**: Over-collateralized loans with competitive rates
- **Liquidations**: 10% bonus for liquidating unhealthy positions

### 4. Protocol Parameters
| Parameter | Value | Description |
|-----------|-------|-------------|
| Min Deposit | 1 STX | Minimum deposit amount |
| Min Borrow | 1 STX | Minimum borrow amount |
| Collateral Ratio | 150% | Required collateralization |
| Liquidation Penalty | 10% | Bonus for liquidators |
| Flash Loan Fee | 0.3% | Per flash loan transaction |
| Base Interest | 2% | Starting interest rate |
| Max Interest | 20% | Maximum interest rate |
| Optimal Utilization | 80% | Target utilization rate |

## 💻 Smart Contract Interface

### Core Functions

#### `deposit`
```clarity
(deposit (amount uint))
```
Deposit STX to earn yield from borrowers.

#### `withdraw`
```clarity
(withdraw (amount uint))
```
Withdraw deposits plus earned interest.

#### `borrow`
```clarity
(borrow (borrow-amount uint) (collateral-amount uint))
```
Take out an over-collateralized loan.

#### `repay`
```clarity
(repay (loan-id uint))
```
Repay loan plus interest to retrieve collateral.

#### `liquidate`
```clarity
(liquidate (loan-id uint))
```
Liquidate undercollateralized position for profit.

#### `flash-loan`
```clarity
(flash-loan (amount uint) (callback-contract principal))
```
Execute a flash loan with same-block repayment.

### Read Functions

- `get-deposit`: View deposit details
- `get-loan`: View loan information
- `get-available-liquidity`: Check borrowable amount
- `get-current-interest-rate`: Current dynamic rate
- `get-utilization-rate`: Pool utilization percentage
- `calculate-deposit-interest`: Pending interest earnings
- `get-loan-health`: Loan collateralization ratio
- `is-liquidatable`: Check if loan can be liquidated

## 📊 Usage Examples

### Earning Yield
```clarity
;; Deposit 100 STX to earn interest
(contract-call? .flash-pool deposit u100000000)

;; Check pending interest
(contract-call? .flash-pool calculate-deposit-interest tx-sender)

;; Withdraw deposit + interest
(contract-call? .flash-pool withdraw u105000000)
```

### Borrowing
```clarity
;; Borrow 50 STX with 75 STX collateral (150% ratio)
(contract-call? .flash-pool borrow u50000000 u75000000)

;; Repay loan to get collateral back
(contract-call? .flash-pool repay u1)
```

### Flash Loan
```clarity
;; Flash loan 1000 STX for arbitrage
(contract-call? .flash-pool flash-loan u1000000000 .arbitrage-contract)
;; Must repay 1003 STX in same block (0.3% fee)
```

### Liquidation
```clarity
;; Liquidate undercollateralized loan
(contract-call? .flash-pool liquidate u5)
;; Receive collateral with 10% bonus
```

## 🔄 Protocol Economics

### Interest Rate Curve
```
0-80% Utilization: 2% - 10% APY (linear)
80-100% Utilization: 10% - 20% APY (exponential)
```

### Revenue Streams
1. **Depositors**: Interest from borrowers
2. **Protocol**: Flash loan fees + liquidation penalties
3. **Liquidators**: 10% bonus on liquidations

### Risk Management
- Over-collateralization prevents bad debt
- Dynamic rates incentivize liquidity
- Liquidations maintain system solvency
- Emergency pause for critical issues

## 🧪 Testing & Deployment

### Local Testing
```bash
# Clone repository
git clone https://github.com/yourusername/flash-pool.git
cd flash-pool

# Run tests
clarinet test
clarinet check

# Console testing
clarinet console
```

### Deployment
```bash
# Testnet
clarinet deployments generate --testnet
clarinet deployments apply --testnet

# Mainnet (after audit)
clarinet deployments generate --mainnet
clarinet deployments apply --mainnet
```

## 🔒 Security Features

- **Over-Collateralization**: 150% minimum ratio
- **Liquidation Mechanism**: Automated bad debt prevention  
- **Emergency Pause**: Admin control for crisis management
- **Maximum Utilization Cap**: Prevents full drainage
- **Input Validation**: Comprehensive parameter checks
- **Reentrancy Protection**: State changes before transfers

## 📈 Analytics & Metrics

Track protocol health through:
- Total Value Locked (TVL)
- Current utilization rate
- Active loans count
- Liquidation frequency
- Flash loan volume
- Interest rate trends
- Revenue generation

## 🛣️ Roadmap

### Phase 1 - Launch ✅
- Core lending/borrowing
- Flash loans
- Dynamic interest rates
- Liquidations

### Phase 2 - Q2 2025
- Multi-collateral support
- Governance token
- Fee sharing mechanism
- Advanced oracles

### Phase 3 - Q3 2025
- Cross-chain flash loans
- Yield optimization strategies
- Insurance fund
- Mobile app

## ⚠️ Risk Disclosure

- Smart contract risk exists despite audits
- Liquidation risk for borrowers
- Interest rate volatility
- Flash loan atomicity requirements
- Impermanent loss possibilities

## 🤝 Contributing

We welcome contributions:
1. Fork repository
2. Create feature branch
3. Write tests
4. Submit PR

## 📜 License

MIT License - see [LICENSE](LICENSE)

## 🔗 Resources

- [Documentation](https://docs.flashpool.io)
- [Discord](https://discord.gg/flashpool)
- [Twitter](https://twitter.com/flashpoolstx)
- [Audit Report](./audit/report.pdf)
- [Whitepaper](./docs/whitepaper.pdf)

## 📞 Support

- Email: support@flashpool.io
- Discord: [Join Community](https://discord.gg/flashpool)
- Telegram: [@FlashPoolSTX](https://t.me/flashpool)

---

**⚡ Flash Pool - Instant Liquidity for Everyone**

*Built on Stacks | Secured by Bitcoin | Powered by Clarity*
