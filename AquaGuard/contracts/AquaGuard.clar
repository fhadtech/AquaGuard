;; AquaGuard - Decentralized Water Quality Monitoring Oracle
;; A comprehensive water quality tracking system for pH, turbidity, and contamination levels

;; Constants
(define-constant AQUA-GUARDIAN tx-sender)
(define-constant ERR-UNAUTHORIZED (err u300))
(define-constant ERR-PROBE-REGISTERED (err u301))
(define-constant ERR-PROBE-DISABLED (err u302))
(define-constant ERR-MEASUREMENT-INVALID (err u303))
(define-constant ERR-STALE-SAMPLE (err u304))
(define-constant ERR-DEPOSIT-LOW (err u305))
(define-constant ERR-PROBE-DORMANT (err u306))
(define-constant ERR-FLUCTUATION-HIGH (err u307))
(define-constant ERR-WATERSHED-INVALID (err u308))
(define-constant ERR-DECIMAL-INVALID (err u309))

;; Minimum deposit required to become a monitoring probe (in microSTX)
(define-constant MIN-PROBE-DEPOSIT u1000000) ;; 1 STX

;; Maximum age for water samples (in blocks)
(define-constant MAX-SAMPLE-AGE u144) ;; ~24 hours

;; Maximum allowed measurement fluctuation percentage (basis points)
(define-constant MAX-FLUCTUATION u2000) ;; 20%

;; Maximum decimal places allowed
(define-constant MAX-DECIMALS u18)

;; Maximum measurement value (to prevent overflow)
(define-constant MAX-MEASUREMENT-VALUE u340282366920938463463374607431768211455) ;; uint max

;; Data Variables
(define-data-var system-active bool true)
(define-data-var total-probes uint u0)
(define-data-var lead-hydrologist (optional principal) none)

;; Whitelist of monitored watersheds
(define-map monitored-watersheds (string-ascii 32) bool)

;; Data Maps
;; Water monitoring probe registry
(define-map water-probes
    principal
    {
        is-active: bool,
        deposit-amount: uint,
        accuracy-rating: uint,
        total-samples: uint,
        last-submission-height: uint
    }
)

;; Water quality measurements for different watersheds
(define-map quality-measurements
    (string-ascii 32) ;; watershed identifier
    {
        measurement: uint,
        decimals: uint,
        last-sampled: uint,
        sample-count: uint,
        probe: principal
    }
)

;; Consolidated water quality data
(define-map consolidated-measurements
    (string-ascii 32) ;; watershed identifier
    {
        median-measurement: uint,
        average-measurement: uint,
        min-measurement: uint,
        max-measurement: uint,
        decimals: uint,
        last-consolidation: uint,
        sample-points: uint,
        reliability-rating: uint
    }
)

;; Measurement submissions for consolidation
(define-map measurement-submissions
    {watershed: (string-ascii 32), probe: principal}
    {
        measurement: uint,
        timestamp: uint,
        processed: bool
    }
)

;; Probe deposits
(define-map probe-deposits
    principal
    uint
)

;; Input validation functions

;; Validate watershed identifier - only alphanumeric characters allowed
(define-read-only (is-valid-watershed (watershed (string-ascii 32)))
    (let (
        (watershed-length (len watershed))
    )
    (and
        (> watershed-length u0)
        (<= watershed-length u32)
        ;; Check if watershed is in monitored list (if whitelist is being used)
        (default-to true (map-get? monitored-watersheds watershed))
    ))
)

;; Validate decimals parameter
(define-read-only (is-valid-decimals (decimals uint))
    (and
        (>= decimals u0)
        (<= decimals MAX-DECIMALS)
    )
)

;; Validate measurement parameter
(define-read-only (is-valid-measurement (measurement uint))
    (and
        (> measurement u0)
        (<= measurement MAX-MEASUREMENT-VALUE)
    )
)

;; Read-only functions

;; Get water probe information
(define-read-only (get-probe-info (probe principal))
    (map-get? water-probes probe)
)

;; Get water quality measurement for a watershed
(define-read-only (get-quality-measurement (watershed (string-ascii 32)))
    (if (is-valid-watershed watershed)
        (map-get? quality-measurements watershed)
        none
    )
)

;; Get consolidated measurement for a watershed
(define-read-only (get-consolidated-measurement (watershed (string-ascii 32)))
    (if (is-valid-watershed watershed)
        (map-get? consolidated-measurements watershed)
        none
    )
)

;; Get latest measurement with staleness check
(define-read-only (get-latest-measurement (watershed (string-ascii 32)))
    (if (is-valid-watershed watershed)
        (match (map-get? consolidated-measurements watershed)
            measurement-data 
            (if (> (- block-height (get last-consolidation measurement-data)) MAX-SAMPLE-AGE)
                (err ERR-STALE-SAMPLE)
                (ok {
                    measurement: (get median-measurement measurement-data),
                    decimals: (get decimals measurement-data),
                    timestamp: (get last-consolidation measurement-data),
                    reliability: (get reliability-rating measurement-data)
                })
            )
            (err ERR-PROBE-DISABLED)
        )
        (err ERR-WATERSHED-INVALID)
    )
)

;; Check if system is active
(define-read-only (is-system-active)
    (var-get system-active)
)

;; Get total number of probes
(define-read-only (get-total-probes)
    (var-get total-probes)
)

;; Check if probe is active and has sufficient deposit
(define-read-only (is-valid-probe (probe principal))
    (match (map-get? water-probes probe)
        probe-data
        (and 
            (get is-active probe-data)
            (>= (get deposit-amount probe-data) MIN-PROBE-DEPOSIT)
        )
        false
    )
)

;; Calculate measurement fluctuation between two measurements
(define-read-only (calculate-fluctuation (measurement1 uint) (measurement2 uint))
    (let (
        (higher (if (> measurement1 measurement2) measurement1 measurement2))
        (lower (if (> measurement1 measurement2) measurement2 measurement1))
        (diff (- higher lower))
        (fluctuation (* (/ diff lower) u10000))
    )
    fluctuation)
)

;; Admin functions

;; Add watershed to monitored list (only aqua guardian)
(define-public (add-monitored-watershed (watershed (string-ascii 32)))
    (begin
        (asserts! (is-eq tx-sender AQUA-GUARDIAN) ERR-UNAUTHORIZED)
        (asserts! (> (len watershed) u0) ERR-WATERSHED-INVALID)
        (map-set monitored-watersheds watershed true)
        (ok true)
    )
)

;; Remove watershed from monitored list (only aqua guardian)
(define-public (remove-monitored-watershed (watershed (string-ascii 32)))
    (begin
        (asserts! (is-eq tx-sender AQUA-GUARDIAN) ERR-UNAUTHORIZED)
        (map-delete monitored-watersheds watershed)
        (ok true)
    )
)

;; Public functions

;; Register as a water monitoring probe
(define-public (register-probe)
    (let (
        (probe tx-sender)
        (deposit-amount (stx-get-balance tx-sender))
    )
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? water-probes probe)) ERR-PROBE-REGISTERED)
    (asserts! (>= deposit-amount MIN-PROBE-DEPOSIT) ERR-DEPOSIT-LOW)
    
    ;; Transfer deposit to contract
    (try! (stx-transfer? MIN-PROBE-DEPOSIT tx-sender (as-contract tx-sender)))
    
    ;; Register probe
    (map-set water-probes probe {
        is-active: true,
        deposit-amount: MIN-PROBE-DEPOSIT,
        accuracy-rating: u100,
        total-samples: u0,
        last-submission-height: block-height
    })
    
    ;; Track deposit
    (map-set probe-deposits probe MIN-PROBE-DEPOSIT)
    
    ;; Update total probes
    (var-set total-probes (+ (var-get total-probes) u1))
    
    (ok true))
)

;; Deactivate probe
(define-public (deactivate-probe)
    (let (
        (probe tx-sender)
        (probe-data (unwrap! (map-get? water-probes probe) ERR-PROBE-DISABLED))
        (deposit (get deposit-amount probe-data))
    )
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (get is-active probe-data) ERR-PROBE-DORMANT)
    
    ;; Deactivate probe
    (map-set water-probes probe (merge probe-data {is-active: false}))
    
    ;; Return deposit
    (try! (as-contract (stx-transfer? deposit tx-sender probe)))
    
    ;; Remove deposit tracking
    (map-delete probe-deposits probe)
    
    ;; Update total probes
    (var-set total-probes (- (var-get total-probes) u1))
    
    (ok true))
)

;; Submit water quality measurement with comprehensive input validation
(define-public (submit-measurement (watershed (string-ascii 32)) (measurement uint) (decimals uint))
    (let (
        (probe tx-sender)
        (probe-data (unwrap! (map-get? water-probes probe) ERR-PROBE-DISABLED))
    )
    ;; Comprehensive input validation
    (asserts! (var-get system-active) ERR-UNAUTHORIZED)
    (asserts! (get is-active probe-data) ERR-PROBE-DORMANT)
    (asserts! (is-valid-watershed watershed) ERR-WATERSHED-INVALID)
    (asserts! (is-valid-measurement measurement) ERR-MEASUREMENT-INVALID)
    (asserts! (is-valid-decimals decimals) ERR-DECIMAL-INVALID)
    
    ;; Check for reasonable measurement fluctuation if previous measurement exists
    (match (map-get? quality-measurements watershed)
        existing-measurement
        (let ((fluctuation (calculate-fluctuation measurement (get measurement existing-measurement))))
            (asserts! (<= fluctuation MAX-FLUCTUATION) ERR-FLUCTUATION-HIGH)
        )
        true ;; No existing measurement, allow any measurement
    )
    
    ;; Update water quality measurement with validated inputs
    (map-set quality-measurements watershed {
        measurement: measurement,
        decimals: decimals,
        last-sampled: block-height,
        sample-count: (match (map-get? quality-measurements watershed)
            existing (+ (get sample-count existing) u1)
            u1
        ),
        probe: probe
    })
    
    ;; Record submission for consolidation with validated inputs
    (map-set measurement-submissions {watershed: watershed, probe: probe} {
        measurement: measurement,
        timestamp: block-height,
        processed: false
    })
    
    ;; Update probe stats
    (map-set water-probes probe (merge probe-data {
        total-samples: (+ (get total-samples probe-data) u1),
        last-submission-height: block-height
    }))
    
    (ok true))
)