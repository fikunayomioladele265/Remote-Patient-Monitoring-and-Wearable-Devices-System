;; Remote Patient Monitoring - Emergency Response Contract
;; Handles automated health alerts, emergency contacts, and critical threshold monitoring

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-INVALID-THRESHOLD (err u401))
(define-constant ERR-PATIENT-NOT-FOUND (err u402))
(define-constant ERR-ALERT-NOT-FOUND (err u403))
(define-constant ERR-CONTACT-NOT-FOUND (err u404))
(define-constant ERR-INVALID-PRIORITY (err u405))
(define-constant ERR-ALREADY-RESPONDED (err u406))

;; Alert Priority Levels
(define-constant PRIORITY-LOW u1)
(define-constant PRIORITY-MEDIUM u2)
(define-constant PRIORITY-HIGH u3)
(define-constant PRIORITY-CRITICAL u4)

;; Data Variables
(define-data-var contract-admin principal CONTRACT-OWNER)
(define-data-var alert-counter uint u0)
(define-data-var response-counter uint u0)

;; Data Maps
(define-map health-thresholds
  { patient-id: principal, metric-type: (string-ascii 30) }
  {
    min-value: uint,
    max-value: uint,
    critical-min: uint,
    critical-max: uint,
    enabled: bool,
    last-updated: uint,
    updated-by: principal
  }
)

(define-map emergency-contacts
  { patient-id: principal, contact-id: uint }
  {
    name: (string-ascii 100),
    relationship: (string-ascii 50),
    phone: (string-ascii 20),
    email: (string-ascii 100),
    priority: uint,
    is-medical-professional: bool,
    notification-methods: (list 3 (string-ascii 20))
  }
)

(define-map emergency-alerts
  { alert-id: uint }
  {
    patient-id: principal,
    metric-type: (string-ascii 30),
    measured-value: uint,
    threshold-breached: (string-ascii 20),
    priority-level: uint,
    alert-time: uint,
    device-id: (string-ascii 50),
    location-data: (optional (string-ascii 100)),
    auto-resolved: bool,
    resolved-time: uint,
    notes: (string-ascii 300)
  }
)

(define-map response-teams
  { team-id: (string-ascii 20) }
  {
    name: (string-ascii 100),
    specialization: (string-ascii 100),
    coverage-area: (string-ascii 100),
    contact-info: (string-ascii 200),
    response-time-minutes: uint,
    is-active: bool
  }
)

(define-map emergency-responses
  { response-id: uint }
  {
    alert-id: uint,
    responder-id: principal,
    response-type: (string-ascii 50),
    response-time: uint,
    actions-taken: (string-ascii 500),
    outcome: (string-ascii 200),
    follow-up-required: bool
  }
)

(define-map patient-emergency-settings
  { patient-id: principal }
  {
    auto-alert-enabled: bool,
    emergency-override-enabled: bool,
    preferred-hospital: (string-ascii 100),
    medical-conditions: (list 10 (string-ascii 50)),
    medications: (list 20 (string-ascii 50)),
    allergies: (list 10 (string-ascii 50))
  }
)

;; Private Functions
(define-private (is-contract-admin (caller principal))
  (is-eq caller (var-get contract-admin))
)

(define-private (is-authorized-responder (caller principal))
  ;; In a real implementation, this would check against a registry of authorized responders
  (or
    (is-contract-admin caller)
    ;; Add logic to check if caller is a verified emergency responder
    true ;; Simplified for demo
  )
)

(define-private (increment-alert-counter)
  (let ((current-counter (var-get alert-counter)))
    (var-set alert-counter (+ current-counter u1))
    (+ current-counter u1)
  )
)

(define-private (increment-response-counter)
  (let ((current-counter (var-get response-counter)))
    (var-set response-counter (+ current-counter u1))
    (+ current-counter u1)
  )
)

(define-private (determine-alert-priority
  (metric-type (string-ascii 30))
  (measured-value uint)
  (patient-id principal)
)
  (match (map-get? health-thresholds { patient-id: patient-id, metric-type: metric-type })
    threshold (if (or
        (< measured-value (get critical-min threshold))
        (> measured-value (get critical-max threshold))
      )
      PRIORITY-CRITICAL
      (if (or
        (< measured-value (get min-value threshold))
        (> measured-value (get max-value threshold))
      )
      PRIORITY-HIGH
      PRIORITY-LOW)
    )
    PRIORITY-MEDIUM ;; Default if no threshold set
  )
)

;; Threshold Management
(define-public (set-health-threshold
  (metric-type (string-ascii 30))
  (min-value uint)
  (max-value uint)
  (critical-min uint)
  (critical-max uint)
)
  (let ((patient-id tx-sender))
    (asserts! (< critical-min min-value) ERR-INVALID-THRESHOLD)
    (asserts! (< max-value critical-max) ERR-INVALID-THRESHOLD)
    (asserts! (< min-value max-value) ERR-INVALID-THRESHOLD)

    (map-set health-thresholds
      { patient-id: patient-id, metric-type: metric-type }
      {
        min-value: min-value,
        max-value: max-value,
        critical-min: critical-min,
        critical-max: critical-max,
        enabled: true,
        last-updated: block-height,
        updated-by: patient-id
      }
    )
    (ok true)
  )
)

(define-public (update-threshold-by-provider
  (patient-id principal)
  (metric-type (string-ascii 30))
  (min-value uint)
  (max-value uint)
  (critical-min uint)
  (critical-max uint)
)
  (begin
    ;; In a real implementation, verify provider authorization
    (asserts! (< critical-min min-value) ERR-INVALID-THRESHOLD)
    (asserts! (< max-value critical-max) ERR-INVALID-THRESHOLD)

    (map-set health-thresholds
      { patient-id: patient-id, metric-type: metric-type }
      {
        min-value: min-value,
        max-value: max-value,
        critical-min: critical-min,
        critical-max: critical-max,
        enabled: true,
        last-updated: block-height,
        updated-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Emergency Contact Management
(define-public (add-emergency-contact
  (contact-id uint)
  (name (string-ascii 100))
  (relationship (string-ascii 50))
  (phone (string-ascii 20))
  (email (string-ascii 100))
  (priority uint)
  (is-medical-professional bool)
  (notification-methods (list 3 (string-ascii 20)))
)
  (let ((patient-id tx-sender))
    (asserts! (and (>= priority u1) (<= priority u5)) ERR-INVALID-PRIORITY)
    (asserts! (> (len name) u0) ERR-INVALID-THRESHOLD)

    (map-set emergency-contacts
      { patient-id: patient-id, contact-id: contact-id }
      {
        name: name,
        relationship: relationship,
        phone: phone,
        email: email,
        priority: priority,
        is-medical-professional: is-medical-professional,
        notification-methods: notification-methods
      }
    )
    (ok true)
  )
)

(define-public (update-emergency-contact
  (contact-id uint)
  (name (string-ascii 100))
  (phone (string-ascii 20))
  (email (string-ascii 100))
)
  (let ((patient-id tx-sender))
    (match (map-get? emergency-contacts { patient-id: patient-id, contact-id: contact-id })
      contact (begin
        (map-set emergency-contacts
          { patient-id: patient-id, contact-id: contact-id }
          (merge contact {
            name: name,
            phone: phone,
            email: email
          })
        )
        (ok true)
      )
      ERR-CONTACT-NOT-FOUND
    )
  )
)

;; Alert Generation and Management
(define-public (trigger-health-alert
  (patient-id principal)
  (metric-type (string-ascii 30))
  (measured-value uint)
  (device-id (string-ascii 50))
  (location-data (optional (string-ascii 100)))
)
  (let (
    (alert-id (increment-alert-counter))
    (priority (determine-alert-priority metric-type measured-value patient-id))
    (threshold-info (map-get? health-thresholds { patient-id: patient-id, metric-type: metric-type }))
  )
    ;; In a real implementation, this would be called by authorized devices/systems
    (asserts! (> measured-value u0) ERR-INVALID-THRESHOLD)

    (let ((threshold-breached
      (match threshold-info
        threshold (if (< measured-value (get critical-min threshold))
          "critical-low"
          (if (> measured-value (get critical-max threshold))
            "critical-high"
            (if (< measured-value (get min-value threshold))
              "low"
              (if (> measured-value (get max-value threshold))
                "high"
                "normal"))))
        "unknown"
      )
    ))
      (map-set emergency-alerts
        { alert-id: alert-id }
        {
          patient-id: patient-id,
          metric-type: metric-type,
          measured-value: measured-value,
          threshold-breached: threshold-breached,
          priority-level: priority,
          alert-time: block-height,
          device-id: device-id,
          location-data: location-data,
          auto-resolved: false,
          resolved-time: u0,
          notes: ""
        }
      )
      (ok alert-id)
    )
  )
)

(define-public (resolve-alert
  (alert-id uint)
  (notes (string-ascii 300))
)
  (begin
    (asserts! (is-authorized-responder tx-sender) ERR-NOT-AUTHORIZED)

    (match (map-get? emergency-alerts { alert-id: alert-id })
      alert (begin
        (asserts! (not (get auto-resolved alert)) ERR-ALREADY-RESPONDED)

        (map-set emergency-alerts
          { alert-id: alert-id }
          (merge alert {
            auto-resolved: true,
            resolved-time: block-height,
            notes: notes
          })
        )
        (ok true)
      )
      ERR-ALERT-NOT-FOUND
    )
  )
)

;; Emergency Response Management
(define-public (register-response-team
  (team-id (string-ascii 20))
  (name (string-ascii 100))
  (specialization (string-ascii 100))
  (coverage-area (string-ascii 100))
  (contact-info (string-ascii 200))
  (response-time-minutes uint)
)
  (begin
    (asserts! (is-contract-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (> response-time-minutes u0) ERR-INVALID-THRESHOLD)

    (map-set response-teams
      { team-id: team-id }
      {
        name: name,
        specialization: specialization,
        coverage-area: coverage-area,
        contact-info: contact-info,
        response-time-minutes: response-time-minutes,
        is-active: true
      }
    )
    (ok true)
  )
)

(define-public (record-emergency-response
  (alert-id uint)
  (response-type (string-ascii 50))
  (actions-taken (string-ascii 500))
  (outcome (string-ascii 200))
  (follow-up-required bool)
)
  (let ((response-id (increment-response-counter)))
    (asserts! (is-authorized-responder tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-some (map-get? emergency-alerts { alert-id: alert-id })) ERR-ALERT-NOT-FOUND)

    (map-set emergency-responses
      { response-id: response-id }
      {
        alert-id: alert-id,
        responder-id: tx-sender,
        response-type: response-type,
        response-time: block-height,
        actions-taken: actions-taken,
        outcome: outcome,
        follow-up-required: follow-up-required
      }
    )
    (ok response-id)
  )
)

;; Patient Emergency Settings
(define-public (update-emergency-settings
  (auto-alert-enabled bool)
  (emergency-override-enabled bool)
  (preferred-hospital (string-ascii 100))
  (medical-conditions (list 10 (string-ascii 50)))
  (medications (list 20 (string-ascii 50)))
  (allergies (list 10 (string-ascii 50)))
)
  (let ((patient-id tx-sender))
    (map-set patient-emergency-settings
      { patient-id: patient-id }
      {
        auto-alert-enabled: auto-alert-enabled,
        emergency-override-enabled: emergency-override-enabled,
        preferred-hospital: preferred-hospital,
        medical-conditions: medical-conditions,
        medications: medications,
        allergies: allergies
      }
    )
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-health-threshold
  (patient-id principal)
  (metric-type (string-ascii 30))
)
  (map-get? health-thresholds { patient-id: patient-id, metric-type: metric-type })
)

(define-read-only (get-emergency-contact
  (patient-id principal)
  (contact-id uint)
)
  (map-get? emergency-contacts { patient-id: patient-id, contact-id: contact-id })
)

(define-read-only (get-emergency-alert (alert-id uint))
  (map-get? emergency-alerts { alert-id: alert-id })
)

(define-read-only (get-response-team (team-id (string-ascii 20)))
  (map-get? response-teams { team-id: team-id })
)

(define-read-only (get-emergency-response (response-id uint))
  (map-get? emergency-responses { response-id: response-id })
)

(define-read-only (get-patient-emergency-settings (patient-id principal))
  (map-get? patient-emergency-settings { patient-id: patient-id })
)

(define-read-only (is-critical-alert (alert-id uint))
  (match (map-get? emergency-alerts { alert-id: alert-id })
    alert (is-eq (get priority-level alert) PRIORITY-CRITICAL)
    false
  )
)

(define-read-only (get-active-alerts-count (patient-id principal))
  ;; In a real implementation, this would count unresolved alerts for the patient
  ;; Simplified for demo purposes
  u0
)

;; Admin Functions
(define-public (set-contract-admin (new-admin principal))
  (begin
    (asserts! (is-contract-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set contract-admin new-admin)
    (ok true)
  )
)

(define-public (emergency-override-access
  (patient-id principal)
  (reason (string-ascii 200))
)
  (begin
    (asserts! (is-authorized-responder tx-sender) ERR-NOT-AUTHORIZED)

    ;; Log the emergency override access
    ;; In a real implementation, this would provide temporary access to patient data
    ;; and log the access for audit purposes

    (ok true)
  )
)
