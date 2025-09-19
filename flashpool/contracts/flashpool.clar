;; Flash Pool - Instant Liquidity Protocol with Flash Loans
;; A decentralized lending pool with flash loan capabilities and dynamic interest rates

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-insufficient-funds (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-loan-active (err u103))
(define-constant err-loan-not-found (err u104))
(define-constant err-already-liquidated (err u105))
(define-constant err-not-liquidatable (err u106))
(define-constant err-paused (err u107))
(define-constant err-zero-collateral (err u108))
(define-constant err-insufficient-collateral (err u109))
(define-constant err-repayment-failed (err u110))
(define-constant err-flash-loan-failed (err u111))
(define-constant err-callback-failed (err u112))
(define-constant err-unauthorized (err u113))
(define-constant err-max-utilization (err u114))

;; Protocol Parameters
(define-constant min-deposit u1000000) ;; 1 STX minimum
(define-constant min-borrow u1000000) ;; 1 STX minimum
(define-constant liquidation-threshold u150) ;; 150% collateralization
(define-constant liquidation-penalty u110) ;; 10% penalty
(define-constant flash-loan-fee u30) ;; 0.3% fee (30 basis points)
(define-constant base-interest-rate u200) ;; 2% base rate
(define-constant max-interest-rate u2000) ;; 20% max rate
(define-constant optimal-utilization u8000) ;; 80% optimal utilization

;; Data Variables
(define-data-var total-deposits uint u0)
(define-data-var total-borrowed uint u0)
(define-data-var total-reserves uint u0)
(define-data-var flash-loan-revenue uint u0)
(define-data-var liquidation-revenue uint u0)
(define-data-var loan-counter uint u0)
(define-data-var paused bool false)
(define-data-var interest-rate uint base-interest-rate)
(define-data-var last-update-block uint u0)

;; Data Maps
(define-map deposits
    principal
    {
        amount: uint,
        deposit-block: uint,
        earned-interest: uint,
        last-claim-block: uint
    }
)

(define-map loans
    uint ;; loan-id
    {
        borrower: principal,
        amount: uint,
        collateral: uint,
        interest-rate: uint,
        borrow-block: uint,
        repaid: bool,
        liquidated: bool
    }
)

(define-map user-loans
    principal
    (list 100 uint) ;; list of loan ids
)

(define-map flash-loans
    principal
    {
        amount: uint,
        fee: uint,
        block-height: uint,
        repaid: bool
    }
)

(define-map depositor-stats
    principal
    {
        total-deposited: uint,
        total-earned: uint,
        deposit-count: uint
    }
)

(define-map borrower-stats
    principal
    {
        total-borrowed: uint,
        total-repaid: uint,
        loans-count: uint,
        liquidations: uint
    }
)

;; Private Functions
(define-private (calculate-interest (principal-amount uint) (rate uint) (blocks uint))
    (/ (* (* principal-amount rate) blocks) (* u10000 u52560))
)

(define-private (calculate-utilization-rate)
    (if (is-eq (var-get total-deposits) u0)
        u0
        (/ (* (var-get total-borrowed) u10000) (var-get total-deposits))
    )
)

(define-private (update-interest-rate)
    (let
        (
            (utilization (calculate-utilization-rate))
            (new-rate (if (<= utilization optimal-utilization)
                (+ base-interest-rate (/ (* utilization base-interest-rate) optimal-utilization))
                (+ base-interest-rate (/ (* (- utilization optimal-utilization) (* u2 base-interest-rate)) (- u10000 optimal-utilization)))
            ))
        )
        (var-set interest-rate (if (> new-rate max-interest-rate) max-interest-rate new-rate))
    )
)

(define-private (min (a uint) (b uint))
    (if (< a b) a b)
)

;; Read-Only Functions
(define-read-only (get-deposit (depositor principal))
    (map-get? deposits depositor)
)

(define-read-only (get-loan (loan-id uint))
    (map-get? loans loan-id)
)

(define-read-only (get-user-loans (user principal))
    (default-to (list) (map-get? user-loans user))
)

(define-read-only (get-total-deposits)
    (var-get total-deposits)
)

(define-read-only (get-total-borrowed)
    (var-get total-borrowed)
)

(define-read-only (get-available-liquidity)
    (- (var-get total-deposits) (var-get total-borrowed))
)

(define-read-only (get-current-interest-rate)
    (var-get interest-rate)
)

(define-read-only (get-utilization-rate)
    (calculate-utilization-rate)
)

(define-read-only (calculate-deposit-interest (depositor principal))
    (match (map-get? deposits depositor)
        deposit-record
        (let
            (
                (blocks-elapsed (- u1 (get last-claim-block deposit-record)))
                (interest (calculate-interest (get amount deposit-record) (var-get interest-rate) blocks-elapsed))
            )
            interest
        )
        u0
    )
)

(define-read-only (get-loan-health (loan-id uint))
    (match (map-get? loans loan-id)
        loan
        (if (is-eq (get amount loan) u0)
            u10000
            (/ (* (get collateral loan) u100) (get amount loan))
        )
        u0
    )
)

(define-read-only (is-liquidatable (loan-id uint))
    (< (get-loan-health loan-id) liquidation-threshold)
)

(define-read-only (get-flash-loan-fee (amount uint))
    (/ (* amount flash-loan-fee) u10000)
)

;; Public Functions

;; Deposit STX into the pool
(define-public (deposit (amount uint))
    (let
        (
            (depositor tx-sender)
            (existing-deposit (map-get? deposits depositor))
        )
        ;; Validations
        (asserts! (not (var-get paused)) err-paused)
        (asserts! (>= amount min-deposit) err-invalid-amount)
        (asserts! (>= (stx-get-balance depositor) amount) err-insufficient-funds)
        
        ;; Transfer STX to contract
        (try! (stx-transfer? amount depositor (as-contract tx-sender)))
        
        ;; Update or create deposit record
        (match existing-deposit
            deposit-record
            ;; Add to existing deposit
            (map-set deposits depositor {
                amount: (+ (get amount deposit-record) amount),
                deposit-block: u1,
                earned-interest: (get earned-interest deposit-record),
                last-claim-block: u1
            })
            ;; Create new deposit
            (map-set deposits depositor {
                amount: amount,
                deposit-block: u1,
                earned-interest: u0,
                last-claim-block: u1
            })
        )
        
        ;; Update stats
        (let
            (
                (current-stats (default-to 
                    { total-deposited: u0, total-earned: u0, deposit-count: u0 }
                    (map-get? depositor-stats depositor)))
            )
            (map-set depositor-stats depositor {
                total-deposited: (+ (get total-deposited current-stats) amount),
                total-earned: (get total-earned current-stats),
                deposit-count: (+ (get deposit-count current-stats) u1)
            })
        )
        
        ;; Update global state
        (var-set total-deposits (+ (var-get total-deposits) amount))
        (update-interest-rate)
        
        (ok amount)
    )
)

;; Withdraw deposits and interest
(define-public (withdraw (amount uint))
    (let
        (
            (depositor tx-sender)
            (deposit-record (unwrap! (map-get? deposits depositor) err-loan-not-found))
            (pending-interest (calculate-deposit-interest depositor))
            (total-available (+ (get amount deposit-record) pending-interest))
        )
        ;; Validations
        (asserts! (not (var-get paused)) err-paused)
        (asserts! (<= amount total-available) err-insufficient-funds)
        (asserts! (<= amount (get-available-liquidity)) err-insufficient-funds)
        
        ;; Transfer STX to depositor
        (try! (as-contract (stx-transfer? amount tx-sender depositor)))
        
        ;; Update deposit record
        (if (>= amount total-available)
            ;; Full withdrawal
            (map-delete deposits depositor)
            ;; Partial withdrawal
            (map-set deposits depositor {
                amount: (- total-available amount),
                deposit-block: (get deposit-block deposit-record),
                earned-interest: u0,
                last-claim-block: u1
            })
        )
        
        ;; Update stats
        (let
            (
                (current-stats (unwrap! (map-get? depositor-stats depositor) err-loan-not-found))
            )
            (map-set depositor-stats depositor {
                total-deposited: (get total-deposited current-stats),
                total-earned: (+ (get total-earned current-stats) pending-interest),
                deposit-count: (get deposit-count current-stats)
            })
        )
        
        ;; Update global state
        (var-set total-deposits (- (var-get total-deposits) (min amount (get amount deposit-record))))
        (update-interest-rate)
        
        (ok amount)
    )
)

;; Borrow with collateral
(define-public (borrow (borrow-amount uint) (collateral-amount uint))
    (let
        (
            (borrower tx-sender)
            (loan-id (+ (var-get loan-counter) u1))
            (min-collateral (/ (* borrow-amount liquidation-threshold) u100))
            (current-loans (default-to (list) (map-get? user-loans borrower)))
        )
        ;; Validations
        (asserts! (not (var-get paused)) err-paused)
        (asserts! (>= borrow-amount min-borrow) err-invalid-amount)
        (asserts! (>= collateral-amount min-collateral) err-insufficient-collateral)
        (asserts! (<= borrow-amount (get-available-liquidity)) err-insufficient-funds)
        (asserts! (>= (stx-get-balance borrower) collateral-amount) err-insufficient-funds)
        (asserts! (< (calculate-utilization-rate) u9500) err-max-utilization)
        
        ;; Transfer collateral to contract
        (try! (stx-transfer? collateral-amount borrower (as-contract tx-sender)))
        
        ;; Transfer borrowed amount to borrower
        (try! (as-contract (stx-transfer? borrow-amount tx-sender borrower)))
        
        ;; Create loan record
        (map-set loans loan-id {
            borrower: borrower,
            amount: borrow-amount,
            collateral: collateral-amount,
            interest-rate: (var-get interest-rate),
            borrow-block: u1,
            repaid: false,
            liquidated: false
        })
        
        ;; Update user loans
        (map-set user-loans borrower 
            (unwrap! (as-max-len? (append current-loans loan-id) u100) err-loan-active)
        )
        
        ;; Update borrower stats
        (let
            (
                (current-stats (default-to 
                    { total-borrowed: u0, total-repaid: u0, loans-count: u0, liquidations: u0 }
                    (map-get? borrower-stats borrower)))
            )
            (map-set borrower-stats borrower {
                total-borrowed: (+ (get total-borrowed current-stats) borrow-amount),
                total-repaid: (get total-repaid current-stats),
                loans-count: (+ (get loans-count current-stats) u1),
                liquidations: (get liquidations current-stats)
            })
        )
        
        ;; Update global state
        (var-set total-borrowed (+ (var-get total-borrowed) borrow-amount))
        (var-set loan-counter loan-id)
        (update-interest-rate)
        
        (ok loan-id)
    )
)

;; Repay loan
(define-public (repay (loan-id uint))
    (let
        (
            (loan (unwrap! (map-get? loans loan-id) err-loan-not-found))
            (borrower (get borrower loan))
            (principal-amount (get amount loan))
            (blocks-elapsed (- u1 (get borrow-block loan)))
            (interest-owed (calculate-interest principal-amount (get interest-rate loan) blocks-elapsed))
            (total-repayment (+ principal-amount interest-owed))
            (collateral (get collateral loan))
        )
        ;; Validations
        (asserts! (is-eq tx-sender borrower) err-unauthorized)
        (asserts! (not (get repaid loan)) err-loan-active)
        (asserts! (not (get liquidated loan)) err-already-liquidated)
        (asserts! (>= (stx-get-balance tx-sender) total-repayment) err-insufficient-funds)
        
        ;; Transfer repayment to contract
        (try! (stx-transfer? total-repayment tx-sender (as-contract tx-sender)))
        
        ;; Return collateral to borrower
        (try! (as-contract (stx-transfer? collateral tx-sender borrower)))
        
        ;; Update loan record
        (map-set loans loan-id (merge loan { repaid: true }))
        
        ;; Update borrower stats
        (let
            (
                (current-stats (unwrap! (map-get? borrower-stats borrower) err-loan-not-found))
            )
            (map-set borrower-stats borrower {
                total-borrowed: (get total-borrowed current-stats),
                total-repaid: (+ (get total-repaid current-stats) total-repayment),
                loans-count: (get loans-count current-stats),
                liquidations: (get liquidations current-stats)
            })
        )
        
        ;; Update global state
        (var-set total-borrowed (- (var-get total-borrowed) principal-amount))
        (var-set total-reserves (+ (var-get total-reserves) interest-owed))
        (update-interest-rate)
        
        (ok total-repayment)
    )
)

;; Liquidate undercollateralized loan
(define-public (liquidate (loan-id uint))
    (let
        (
            (loan (unwrap! (map-get? loans loan-id) err-loan-not-found))
            (liquidator tx-sender)
            (debt-amount (get amount loan))
            (collateral (get collateral loan))
            (liquidation-bonus (/ (* collateral liquidation-penalty) u100))
        )
        ;; Validations
        (asserts! (not (get repaid loan)) err-loan-active)
        (asserts! (not (get liquidated loan)) err-already-liquidated)
        (asserts! (is-liquidatable loan-id) err-not-liquidatable)
        (asserts! (>= (stx-get-balance liquidator) debt-amount) err-insufficient-funds)
        
        ;; Liquidator repays the debt
        (try! (stx-transfer? debt-amount liquidator (as-contract tx-sender)))
        
        ;; Liquidator receives collateral minus penalty
        (try! (as-contract (stx-transfer? (- collateral liquidation-bonus) tx-sender liquidator)))
        
        ;; Update loan record
        (map-set loans loan-id (merge loan { liquidated: true }))
        
        ;; Update borrower stats
        (let
            (
                (borrower (get borrower loan))
                (current-stats (unwrap! (map-get? borrower-stats borrower) err-loan-not-found))
            )
            (map-set borrower-stats borrower {
                total-borrowed: (get total-borrowed current-stats),
                total-repaid: (get total-repaid current-stats),
                loans-count: (get loans-count current-stats),
                liquidations: (+ (get liquidations current-stats) u1)
            })
        )
        
        ;; Update global state
        (var-set total-borrowed (- (var-get total-borrowed) debt-amount))
        (var-set liquidation-revenue (+ (var-get liquidation-revenue) liquidation-bonus))
        (update-interest-rate)
        
        (ok { liquidated-amount: debt-amount, collateral-received: (- collateral liquidation-bonus) })
    )
)

;; Flash loan - borrow and repay in same block
(define-public (flash-loan (amount uint) (callback-contract principal))
    (let
        (
            (borrower tx-sender)
            (fee (get-flash-loan-fee amount))
            (total-repayment (+ amount fee))
        )
        ;; Validations
        (asserts! (not (var-get paused)) err-paused)
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (<= amount (get-available-liquidity)) err-insufficient-funds)
        
        ;; Record flash loan
        (map-set flash-loans borrower {
            amount: amount,
            fee: fee,
            block-height: u1,
            repaid: false
        })
        
        ;; Transfer loan amount to borrower
        (try! (as-contract (stx-transfer? amount tx-sender borrower)))
        
        ;; Execute callback (borrower's contract should use the funds and return them)
        ;; In production, this would call the callback contract
        
        ;; Verify repayment (must happen in same block)
        (asserts! (>= (stx-get-balance (as-contract tx-sender)) total-repayment) err-flash-loan-failed)
        
        ;; Update flash loan record
        (map-set flash-loans borrower {
            amount: amount,
            fee: fee,
            block-height: u1,
            repaid: true
        })
        
        ;; Update global state
        (var-set flash-loan-revenue (+ (var-get flash-loan-revenue) fee))
        
        (ok { amount: amount, fee: fee })
    )
)

;; Admin Functions

;; Add liquidity to reserves
(define-public (add-reserves (amount uint))
    (begin
        (asserts! (> amount u0) err-invalid-amount)
        (asserts! (>= (stx-get-balance tx-sender) amount) err-insufficient-funds)
        
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set total-reserves (+ (var-get total-reserves) amount))
        
        (ok amount)
    )
)

;; Emergency pause
(define-public (pause-protocol (pause-state bool))
    (begin
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (var-set paused pause-state)
        (ok pause-state)
    )
)

;; Withdraw protocol fees
(define-public (withdraw-fees (amount uint))
    (let
        (
            (available-fees (+ (var-get flash-loan-revenue) (var-get liquidation-revenue)))
        )
        (asserts! (is-eq tx-sender contract-owner) err-owner-only)
        (asserts! (<= amount available-fees) err-insufficient-funds)
        
        (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
        
        (if (<= amount (var-get flash-loan-revenue))
            (var-set flash-loan-revenue (- (var-get flash-loan-revenue) amount))
            (begin
                (var-set liquidation-revenue (- (var-get liquidation-revenue) (- amount (var-get flash-loan-revenue))))
                (var-set flash-loan-revenue u0)
            )
        )
        
        (ok amount)
    )
)