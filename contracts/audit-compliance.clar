;; Audit Trail and Compliance Contract
;; Provides comprehensive audit trails for regulatory compliance and safety standards

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-INVALID-INPUT (err u401))
(define-constant ERR-AUDIT-NOT-FOUND (err u402))
(define-constant ERR-COMPLIANCE-NOT-FOUND (err u403))
(define-constant ERR-REPORT-NOT-FOUND (err u404))
(define-constant ERR-INVALID-DATE-RANGE (err u405))
(define-constant ERR-COMPLIANCE-VIOLATION (err u406))

;; Data Variables
(define-data-var next-audit-id uint u1)
(define-data-var next-compliance-id uint u1)
(define-data-var next-report-id uint u1)
(define-data-var next-violation-id uint u1)

;; Authorization Maps
(define-map authorized-users principal bool)
(define-map compliance-officers principal bool)
(define-map auditors principal bool)
(define-map system-administrators principal bool)

;; Audit log data structure
(define-map audit-logs
  uint
  {
    audit-id: uint,
    contract-name: (string-ascii 50),
    function-name: (string-ascii 50),
    caller: principal,
    parameters: (string-ascii 500),
    result: (string-ascii 200),
    success: bool,
    timestamp: uint,
    block-height: uint,
    transaction-id: (string-ascii 100),
    event-type: (string-ascii 30),
    severity: (string-ascii 10)
  }
)

;; Compliance record data structure
(define-map compliance-records
  uint
  {
    compliance-id: uint,
    standard-name: (string-ascii 100),
    standard-version: (string-ascii 20),
    requirement-id: (string-ascii 50),
    description: (string-ascii 300),
    compliance-status: (string-ascii 20),
    last-checked: uint,
    next-check-due: uint,
    responsible-party: principal,
    evidence-reference: (string-ascii 200),
    notes: (string-ascii 400),
    created-at: uint,
    created-by: principal
  }
)

;; Compliance report data structure
(define-map compliance-reports
  uint
  {
    report-id: uint,
    report-type: (string-ascii 50),
    reporting-period-start: uint,
    reporting-period-end: uint,
    generated-at: uint,
    generated-by: principal,
    total-records: uint,
    compliant-records: uint,
    non-compliant-records: uint,
    pending-records: uint,
    report-summary: (string-ascii 500),
    status: (string-ascii 20)
  }
)

;; Compliance violation data structure
(define-map compliance-violations
  uint
  {
    violation-id: uint,
    compliance-id: uint,
    violation-type: (string-ascii 50),
    severity: (string-ascii 20),
    description: (string-ascii 400),
    detected-at: uint,
    detected-by: principal,
    corrective-action: (string-ascii 400),
    action-due-date: uint,
    resolved: bool,
    resolved-at: (optional uint),
    resolved-by: (optional principal)
  }
)

;; Lookup maps for efficient querying
(define-map user-audit-logs
  principal
  (list 100 uint)
)

(define-map contract-audit-logs
  (string-ascii 50)
  (list 200 uint)
)

(define-map compliance-violations-by-record
  uint
  (list 10 uint)
)

(define-map daily-audit-counts
  uint
  uint
)

;; Authorization functions
(define-public (authorize-user (user principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set authorized-users user true))
  )
)

(define-public (authorize-compliance-officer (officer principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set compliance-officers officer true))
  )
)

(define-public (authorize-auditor (auditor principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set auditors auditor true))
  )
)

(define-public (authorize-system-administrator (admin principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (ok (map-set system-administrators admin true))
  )
)

;; Helper functions
(define-private (is-authorized-user (user principal))
  (default-to false (map-get? authorized-users user))
)

(define-private (is-compliance-officer (officer principal))
  (default-to false (map-get? compliance-officers officer))
)

(define-private (is-auditor (auditor principal))
  (default-to false (map-get? auditors auditor))
)

(define-private (is-system-administrator (admin principal))
  (default-to false (map-get? system-administrators admin))
)

;; Audit logging functions
(define-public (log-system-event
  (contract-name (string-ascii 50))
  (function-name (string-ascii 50))
  (caller principal)
  (parameters (string-ascii 500))
  (result (string-ascii 200))
  (success bool)
  (transaction-id (string-ascii 100))
  (event-type (string-ascii 30))
  (severity (string-ascii 10))
)
  (let
    (
      (audit-id (var-get next-audit-id))
      (today (/ block-height u144)) ;; Approximate daily blocks
    )
    (asserts! (or (is-system-administrator tx-sender) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len contract-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len function-name) u0) ERR-INVALID-INPUT)

    (map-set audit-logs audit-id
      {
        audit-id: audit-id,
        contract-name: contract-name,
        function-name: function-name,
        caller: caller,
        parameters: parameters,
        result: result,
        success: success,
        timestamp: block-height,
        block-height: block-height,
        transaction-id: transaction-id,
        event-type: event-type,
        severity: severity
      }
    )

    ;; Update lookup maps
    (let
      (
        (user-logs (default-to (list) (map-get? user-audit-logs caller)))
        (contract-logs (default-to (list) (map-get? contract-audit-logs contract-name)))
        (daily-count (default-to u0 (map-get? daily-audit-counts today)))
      )
      (map-set user-audit-logs caller
        (unwrap! (as-max-len? (append user-logs audit-id) u100) ERR-INVALID-INPUT))
      (map-set contract-audit-logs contract-name
        (unwrap! (as-max-len? (append contract-logs audit-id) u200) ERR-INVALID-INPUT))
      (map-set daily-audit-counts today (+ daily-count u1))
    )

    (var-set next-audit-id (+ audit-id u1))
    (print {
      event: "audit-logged",
      audit-id: audit-id,
      contract-name: contract-name,
      function-name: function-name,
      success: success,
      severity: severity
    })
    (ok audit-id)
  )
)

;; Compliance management functions
(define-public (create-compliance-record
  (standard-name (string-ascii 100))
  (standard-version (string-ascii 20))
  (requirement-id (string-ascii 50))
  (description (string-ascii 300))
  (check-interval uint)
  (responsible-party principal)
  (evidence-reference (string-ascii 200))
)
  (let
    (
      (compliance-id (var-get next-compliance-id))
    )
    (asserts! (or (is-compliance-officer tx-sender) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len standard-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len requirement-id) u0) ERR-INVALID-INPUT)
    (asserts! (> check-interval u0) ERR-INVALID-INPUT)

    (map-set compliance-records compliance-id
      {
        compliance-id: compliance-id,
        standard-name: standard-name,
        standard-version: standard-version,
        requirement-id: requirement-id,
        description: description,
        compliance-status: "pending",
        last-checked: block-height,
        next-check-due: (+ block-height check-interval),
        responsible-party: responsible-party,
        evidence-reference: evidence-reference,
        notes: "",
        created-at: block-height,
        created-by: tx-sender
      }
    )

    (var-set next-compliance-id (+ compliance-id u1))
    (print {
      event: "compliance-record-created",
      compliance-id: compliance-id,
      standard-name: standard-name,
      requirement-id: requirement-id
    })
    (ok compliance-id)
  )
)

(define-public (update-compliance-status
  (compliance-id uint)
  (new-status (string-ascii 20))
  (notes (string-ascii 400))
  (evidence-reference (string-ascii 200))
)
  (let
    (
      (compliance (unwrap! (map-get? compliance-records compliance-id) ERR-COMPLIANCE-NOT-FOUND))
    )
    (asserts! (or (is-compliance-officer tx-sender) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len new-status) u0) ERR-INVALID-INPUT)

    (map-set compliance-records compliance-id
      (merge compliance
        {
          compliance-status: new-status,
          last-checked: block-height,
          evidence-reference: evidence-reference,
          notes: notes
        }
      )
    )

    (print {
      event: "compliance-status-updated",
      compliance-id: compliance-id,
      status: new-status
    })
    (ok true)
  )
)

;; Compliance violation management
(define-public (record-compliance-violation
  (compliance-id uint)
  (violation-type (string-ascii 50))
  (severity (string-ascii 20))
  (description (string-ascii 400))
  (corrective-action (string-ascii 400))
  (action-due-date uint)
)
  (let
    (
      (violation-id (var-get next-violation-id))
      (compliance (unwrap! (map-get? compliance-records compliance-id) ERR-COMPLIANCE-NOT-FOUND))
    )
    (asserts! (or (is-compliance-officer tx-sender) (is-auditor tx-sender) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len violation-type) u0) ERR-INVALID-INPUT)
    (asserts! (> (len description) u0) ERR-INVALID-INPUT)
    (asserts! (> action-due-date block-height) ERR-INVALID-INPUT)

    (map-set compliance-violations violation-id
      {
        violation-id: violation-id,
        compliance-id: compliance-id,
        violation-type: violation-type,
        severity: severity,
        description: description,
        detected-at: block-height,
        detected-by: tx-sender,
        corrective-action: corrective-action,
        action-due-date: action-due-date,
        resolved: false,
        resolved-at: none,
        resolved-by: none
      }
    )

    ;; Update violation lookup
    (let
      (
        (current-violations (default-to (list) (map-get? compliance-violations-by-record compliance-id)))
      )
      (map-set compliance-violations-by-record compliance-id
        (unwrap! (as-max-len? (append current-violations violation-id) u10) ERR-INVALID-INPUT))
    )

    (var-set next-violation-id (+ violation-id u1))
    (print {
      event: "violation-recorded",
      violation-id: violation-id,
      compliance-id: compliance-id,
      severity: severity
    })
    (ok violation-id)
  )
)

(define-public (resolve-compliance-violation
  (violation-id uint)
  (resolution-notes (string-ascii 400))
)
  (let
    (
      (violation (unwrap! (map-get? compliance-violations violation-id) ERR-COMPLIANCE-NOT-FOUND))
    )
    (asserts! (or (is-compliance-officer tx-sender) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (asserts! (not (get resolved violation)) ERR-INVALID-INPUT)

    (map-set compliance-violations violation-id
      (merge violation
        {
          resolved: true,
          resolved-at: (some block-height),
          resolved-by: (some tx-sender)
        }
      )
    )

    (print {
      event: "violation-resolved",
      violation-id: violation-id
    })
    (ok true)
  )
)

;; Compliance reporting functions
(define-public (generate-compliance-report
  (report-type (string-ascii 50))
  (period-start uint)
  (period-end uint)
  (report-summary (string-ascii 500))
)
  (let
    (
      (report-id (var-get next-report-id))
    )
    (asserts! (or (is-compliance-officer tx-sender) (is-auditor tx-sender) (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    (asserts! (> (len report-type) u0) ERR-INVALID-INPUT)
    (asserts! (< period-start period-end) ERR-INVALID-DATE-RANGE)
    (asserts! (<= period-end block-height) ERR-INVALID-INPUT)

    (map-set compliance-reports report-id
      {
        report-id: report-id,
        report-type: report-type,
        reporting-period-start: period-start,
        reporting-period-end: period-end,
        generated-at: block-height,
        generated-by: tx-sender,
        total-records: u0,
        compliant-records: u0,
        non-compliant-records: u0,
        pending-records: u0,
        report-summary: report-summary,
        status: "generated"
      }
    )

    (var-set next-report-id (+ report-id u1))
    (print {
      event: "compliance-report-generated",
      report-id: report-id,
      report-type: report-type,
      period-start: period-start,
      period-end: period-end
    })
    (ok report-id)
  )
)

;; Read-only functions
(define-read-only (get-audit-log (audit-id uint))
  (map-get? audit-logs audit-id)
)

(define-read-only (get-compliance-record (compliance-id uint))
  (map-get? compliance-records compliance-id)
)

(define-read-only (get-compliance-report (report-id uint))
  (map-get? compliance-reports report-id)
)

(define-read-only (get-compliance-violation (violation-id uint))
  (map-get? compliance-violations violation-id)
)

(define-read-only (get-user-audit-logs (user principal))
  (map-get? user-audit-logs user)
)

(define-read-only (get-contract-audit-logs (contract-name (string-ascii 50)))
  (map-get? contract-audit-logs contract-name)
)

(define-read-only (get-compliance-violations-by-record (compliance-id uint))
  (map-get? compliance-violations-by-record compliance-id)
)

(define-read-only (get-daily-audit-count (day uint))
  (default-to u0 (map-get? daily-audit-counts day))
)

(define-read-only (get-next-audit-id)
  (var-get next-audit-id)
)

(define-read-only (get-next-compliance-id)
  (var-get next-compliance-id)
)

(define-read-only (get-next-report-id)
  (var-get next-report-id)
)

(define-read-only (get-next-violation-id)
  (var-get next-violation-id)
)

(define-read-only (is-user-authorized (user principal))
  (is-authorized-user user)
)

(define-read-only (is-user-compliance-officer (user principal))
  (is-compliance-officer user)
)

(define-read-only (is-user-auditor (user principal))
  (is-auditor user)
)

(define-read-only (is-user-system-administrator (user principal))
  (is-system-administrator user)
)

;; Initialize contract
(begin
  (map-set authorized-users CONTRACT-OWNER true)
  (map-set compliance-officers CONTRACT-OWNER true)
  (map-set auditors CONTRACT-OWNER true)
  (map-set system-administrators CONTRACT-OWNER true)
)
