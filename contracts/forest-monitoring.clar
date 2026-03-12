;; ForestNet - Blockchain Forest Monitoring System
;; Satellite-based anti-logging smart contract

;; =============================================================================
;; CONSTANTS & ERROR CODES
;; =============================================================================

(define-constant CONTRACT_OWNER tx-sender)
(define-constant MINIMUM_COVERAGE_THRESHOLD u50) ;; 50% minimum forest coverage
(define-constant ALERT_THRESHOLD_PERCENTAGE u10) ;; 10% coverage drop triggers alert
(define-constant VERIFICATION_REWARD u1000000) ;; 1 STX reward for verified reports
(define-constant FALSE_REPORT_PENALTY u500000) ;; 0.5 STX penalty for false reports

;; Error codes
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_REGION_NOT_FOUND (err u101))
(define-constant ERR_REGION_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_COORDINATES (err u103))
(define-constant ERR_INVALID_COVERAGE (err u104))
(define-constant ERR_ALERT_NOT_FOUND (err u105))
(define-constant ERR_INSUFFICIENT_BALANCE (err u106))
(define-constant ERR_ALREADY_VERIFIED (err u107))
(define-constant ERR_INVALID_TIMESTAMP (err u108))
(define-constant ERR_INVALID_REGION_SIZE (err u109))
(define-constant ERR_EMPTY_DATA_HASH (err u110))

;; =============================================================================
;; DATA VARIABLES
;; =============================================================================

(define-data-var next-region-id uint u1000)
(define-data-var next-alert-id uint u5000)
(define-data-var contract-balance uint u0)
(define-data-var total-regions uint u0)
(define-data-var total-alerts uint u0)

;; =============================================================================
;; DATA MAPS
;; =============================================================================

;; Forest region data structure
(define-map forest-regions 
    uint ;; region-id
    {
        owner: principal,
        coordinates: {latitude: int, longitude: int},
        area-hectares: uint,
        name: (string-ascii 100),
        registration-time: uint,
        last-update: uint,
        current-coverage: uint, ;; percentage 0-100
        status: (string-ascii 20) ;; "active", "inactive", "alert"
    })

;; Satellite data submissions
(define-map satellite-data
    {region-id: uint, timestamp: uint} ;; composite key
    {
        coverage-percentage: uint,
        data-hash: (string-ascii 200), ;; IPFS hash or similar
        reporter: principal,
        verified: bool,
        verification-count: uint
    })

;; Deforestation alerts
(define-map deforestation-alerts
    uint ;; alert-id
    {
        region-id: uint,
        alert-timestamp: uint,
        previous-coverage: uint,
        current-coverage: uint,
        coverage-drop: uint,
        severity: (string-ascii 10), ;; "low", "medium", "high", "critical"
        reporter: principal,
        verified: bool,
        verifier: (optional principal),
        resolution-status: (string-ascii 20) ;; "pending", "verified", "false-alarm", "resolved"
    })

;; User reputation system
(define-map user-reputation
    principal
    {
        reports-submitted: uint,
        verified-reports: uint,
        false-reports: uint,
        rewards-earned: uint,
        penalties-paid: uint
    })

;; Region monitoring history
(define-map region-history
    {region-id: uint, block-number: uint}
    {
        coverage: uint,
        change-percentage: int, ;; can be negative
        alert-generated: bool
    })

;; Authorized reporters (satellite data providers, authorities)
(define-map authorized-reporters
    principal
    {
        authorized: bool,
        authorization-time: uint,
        reporter-type: (string-ascii 30) ;; "satellite", "ground", "authority"
    })

;; =============================================================================
;; PRIVATE FUNCTIONS
;; =============================================================================

(define-private (calculate-coverage-change (previous uint) (current uint))
    (if (>= current previous)
        (- current previous)
        (- previous current)))

(define-private (determine-alert-severity (coverage-drop uint))
    (if (>= coverage-drop u30)
        "critical"
        (if (>= coverage-drop u20)
            "high"
            (if (>= coverage-drop u15)
                "medium"
                "low"))))

(define-private (is-authorized-reporter (reporter principal))
    (match (map-get? authorized-reporters reporter)
        entry (get authorized entry)
        false))

(define-private (update-user-reputation (user principal) (verified bool))
    (let ((current-rep (default-to 
                        {reports-submitted: u0, verified-reports: u0, false-reports: u0, 
                         rewards-earned: u0, penalties-paid: u0}
                        (map-get? user-reputation user))))
        (if verified
            (map-set user-reputation user
                {
                    reports-submitted: (+ (get reports-submitted current-rep) u1),
                    verified-reports: (+ (get verified-reports current-rep) u1),
                    false-reports: (get false-reports current-rep),
                    rewards-earned: (+ (get rewards-earned current-rep) VERIFICATION_REWARD),
                    penalties-paid: (get penalties-paid current-rep)
                })
            (map-set user-reputation user
                {
                    reports-submitted: (+ (get reports-submitted current-rep) u1),
                    verified-reports: (get verified-reports current-rep),
                    false-reports: (+ (get false-reports current-rep) u1),
                    rewards-earned: (get rewards-earned current-rep),
                    penalties-paid: (+ (get penalties-paid current-rep) FALSE_REPORT_PENALTY)
                }))))

;; =============================================================================
;; PUBLIC FUNCTIONS
;; =============================================================================

;; Register a new forest region for monitoring
(define-public (register-forest-region 
    (region-id uint)
    (coordinates {latitude: int, longitude: int})
    (area-hectares uint)
    (name (string-ascii 100)))
    (let ((current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1)))))
        (asserts! (is-none (map-get? forest-regions region-id)) ERR_REGION_ALREADY_EXISTS)
        (asserts! (and (>= (get latitude coordinates) -90000000) 
                      (<= (get latitude coordinates) 90000000)) ERR_INVALID_COORDINATES)
        (asserts! (and (>= (get longitude coordinates) -180000000) 
                      (<= (get longitude coordinates) 180000000)) ERR_INVALID_COORDINATES)
        (asserts! (> area-hectares u0) ERR_INVALID_REGION_SIZE)
        (asserts! (> (len name) u0) ERR_EMPTY_DATA_HASH)
        
        (map-set forest-regions region-id
            {
                owner: tx-sender,
                coordinates: coordinates,
                area-hectares: area-hectares,
                name: name,
                registration-time: current-time,
                last-update: current-time,
                current-coverage: u100, ;; Start with 100% coverage assumption
                status: "active"
            })
        
        (var-set total-regions (+ (var-get total-regions) u1))
        (print {event: "forest-region-registered", region-id: region-id, owner: tx-sender})
        (ok region-id)))

;; Submit satellite data for a forest region
(define-public (submit-satellite-data 
    (region-id uint)
    (coverage-percentage uint)
    (timestamp uint)
    (data-hash (string-ascii 200)))
    (let ((region (unwrap! (map-get? forest-regions region-id) ERR_REGION_NOT_FOUND))
          (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1))))
          (previous-coverage (get current-coverage region)))
        
        (asserts! (<= coverage-percentage u100) ERR_INVALID_COVERAGE)
        (asserts! (> timestamp u0) ERR_INVALID_TIMESTAMP)
        (asserts! (> (len data-hash) u0) ERR_EMPTY_DATA_HASH)
        
        ;; Store satellite data
        (map-set satellite-data {region-id: region-id, timestamp: timestamp}
            {
                coverage-percentage: coverage-percentage,
                data-hash: data-hash,
                reporter: tx-sender,
                verified: (is-authorized-reporter tx-sender),
                verification-count: u0
            })
        
        ;; Update region with new coverage data
        (map-set forest-regions region-id
            (merge region {
                current-coverage: coverage-percentage,
                last-update: current-time,
                status: (if (< coverage-percentage MINIMUM_COVERAGE_THRESHOLD) "alert" "active")
            }))
        
        ;; Record in history
        (map-set region-history {region-id: region-id, block-number: stacks-block-height}
            {
                coverage: coverage-percentage,
                change-percentage: (to-int (- coverage-percentage previous-coverage)),
                alert-generated: (>= (calculate-coverage-change previous-coverage coverage-percentage) 
                                   ALERT_THRESHOLD_PERCENTAGE)
            })
        
        ;; Generate alert if significant deforestation detected
        (if (and (< coverage-percentage previous-coverage)
                 (>= (calculate-coverage-change previous-coverage coverage-percentage) 
                     ALERT_THRESHOLD_PERCENTAGE))
            (unwrap-panic (generate-deforestation-alert region-id previous-coverage coverage-percentage))
            u0)
        
        (print {event: "satellite-data-submitted", region-id: region-id, coverage: coverage-percentage})
        (ok timestamp)))

;; Generate deforestation alert
(define-public (generate-deforestation-alert 
    (region-id uint)
    (previous-coverage uint)
    (current-coverage uint))
    (let ((alert-id (var-get next-alert-id))
          (coverage-drop (calculate-coverage-change previous-coverage current-coverage))
          (current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1)))))
        
        (asserts! (is-some (map-get? forest-regions region-id)) ERR_REGION_NOT_FOUND)
        (asserts! (> coverage-drop u0) ERR_INVALID_COVERAGE)
        
        (map-set deforestation-alerts alert-id
            {
                region-id: region-id,
                alert-timestamp: current-time,
                previous-coverage: previous-coverage,
                current-coverage: current-coverage,
                coverage-drop: coverage-drop,
                severity: (determine-alert-severity coverage-drop),
                reporter: tx-sender,
                verified: false,
                verifier: none,
                resolution-status: "pending"
            })
        
        (var-set next-alert-id (+ alert-id u1))
        (var-set total-alerts (+ (var-get total-alerts) u1))
        
        (print {event: "deforestation-alert-generated", alert-id: alert-id, region-id: region-id})
        (ok alert-id)))

;; Verify a deforestation alert
(define-public (verify-alert (alert-id uint) (is-valid bool))
    (let ((alert (unwrap! (map-get? deforestation-alerts alert-id) ERR_ALERT_NOT_FOUND)))
        (asserts! (not (get verified alert)) ERR_ALREADY_VERIFIED)
        
        (map-set deforestation-alerts alert-id
            (merge alert {
                verified: true,
                verifier: (some tx-sender),
                resolution-status: (if is-valid "verified" "false-alarm")
            }))
        
        ;; Update reporter reputation
        (update-user-reputation (get reporter alert) is-valid)
        
        ;; Handle rewards/penalties
        (if is-valid
            (begin
                (var-set contract-balance (- (var-get contract-balance) VERIFICATION_REWARD))
                (unwrap-panic (stx-transfer? VERIFICATION_REWARD (as-contract tx-sender) (get reporter alert))))
            (begin
                (var-set contract-balance (+ (var-get contract-balance) FALSE_REPORT_PENALTY))
                (unwrap-panic (stx-transfer? FALSE_REPORT_PENALTY (get reporter alert) (as-contract tx-sender)))))
        
        (print {event: "alert-verified", alert-id: alert-id, valid: is-valid, verifier: tx-sender})
        (ok is-valid)))

;; Authorize a reporter (only contract owner)
(define-public (authorize-reporter (reporter principal) (reporter-type (string-ascii 30)))
    (let ((current-time (unwrap-panic (get-stacks-block-info? time (- stacks-block-height u1)))))
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> (len reporter-type) u0) ERR_EMPTY_DATA_HASH)
        
        (map-set authorized-reporters reporter
            {
                authorized: true,
                authorization-time: current-time,
                reporter-type: reporter-type
            })
        
        (print {event: "reporter-authorized", reporter: reporter, type: reporter-type})
        (ok true)))

;; Fund contract with STX for rewards
(define-public (fund-contract (amount uint))
    (begin
        (unwrap-panic (stx-transfer? amount tx-sender (as-contract tx-sender)))
        (var-set contract-balance (+ (var-get contract-balance) amount))
        (print {event: "contract-funded", amount: amount, sender: tx-sender})
        (ok amount)))

;; =============================================================================
;; READ-ONLY FUNCTIONS
;; =============================================================================

;; Get forest region information
(define-read-only (get-forest-region (region-id uint))
    (map-get? forest-regions region-id))

;; Get satellite data for a specific region and timestamp
(define-read-only (get-satellite-data (region-id uint) (timestamp uint))
    (map-get? satellite-data {region-id: region-id, timestamp: timestamp}))

;; Get deforestation alert details
(define-read-only (get-deforestation-alert (alert-id uint))
    (map-get? deforestation-alerts alert-id))

;; Get user reputation
(define-read-only (get-user-reputation (user principal))
    (default-to 
        {reports-submitted: u0, verified-reports: u0, false-reports: u0, 
         rewards-earned: u0, penalties-paid: u0}
        (map-get? user-reputation user)))

;; Check if user is authorized reporter
(define-read-only (is-reporter-authorized (reporter principal))
    (is-authorized-reporter reporter))

;; Get region monitoring history
(define-read-only (get-region-history (region-id uint) (block-number uint))
    (map-get? region-history {region-id: region-id, block-number: block-number}))

;; Get contract statistics
(define-read-only (get-contract-stats)
    {
        total-regions: (var-get total-regions),
        total-alerts: (var-get total-alerts),
        contract-balance: (var-get contract-balance),
        next-region-id: (var-get next-region-id),
        next-alert-id: (var-get next-alert-id)
    })

;; Calculate forest health score for a region
(define-read-only (get-forest-health-score (region-id uint))
    (match (map-get? forest-regions region-id)
        region-data
        (let ((coverage (get current-coverage region-data)))
            (if (>= coverage u80)
                "excellent"
                (if (>= coverage u60)
                    "good"
                    (if (>= coverage u40)
                        "moderate"
                        (if (>= coverage u20)
                            "poor"
                            "critical")))))
        "unknown"))

;; Get all active alerts count
(define-read-only (get-active-alerts-count)
    (var-get total-alerts))

;; Check if region needs immediate attention
(define-read-only (needs-immediate-attention (region-id uint))
    (match (map-get? forest-regions region-id)
        region-data
        (or (< (get current-coverage region-data) MINIMUM_COVERAGE_THRESHOLD)
            (is-eq (get status region-data) "alert"))
        false))

;; title: forest-monitoring
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

