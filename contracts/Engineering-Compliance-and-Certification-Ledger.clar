;; Engineering Compliance and Certification Ledger

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))

(define-data-var next-project-id uint u1)
(define-data-var next-certification-id uint u1)

(define-map Projects 
    { project-id: uint }
    {
        name: (string-ascii 100),
        owner: principal,
        status: (string-ascii 20),
        created-at: uint,
        hash-proof: (string-ascii 64)
    }
)

(define-map Certifications
    { certification-id: uint }
    {
        project-id: uint,
        certifier: principal,
        certification-type: (string-ascii 50),
        timestamp: uint,
        hash: (string-ascii 64),
        status: (string-ascii 20)
    }
)

(define-map EngineerCredentials
    { engineer: principal }
    {
        license-number: (string-ascii 50),
        specialization: (string-ascii 50),
        valid-until: uint,
        reputation-score: uint
    }
)

(define-map ProjectApprovals
    { project-id: uint, approval-type: (string-ascii 50) }
    {
        approver: principal,
        timestamp: uint,
        status: (string-ascii 20)
    }
)

(define-public (register-engineer (license-number (string-ascii 50)) (specialization (string-ascii 50)) (valid-until uint))
    (let
        ((engineer tx-sender))
        (ok (map-insert EngineerCredentials
            { engineer: engineer }
            {
                license-number: license-number,
                specialization: specialization,
                valid-until: valid-until,
                reputation-score: u100
            }
        ))
    )
)

(define-public (create-project (name (string-ascii 100)) (hash-proof (string-ascii 64)))
    (let
        ((project-id (var-get next-project-id)))
        (map-insert Projects
            { project-id: project-id }
            {
                name: name,
                owner: tx-sender,
                status: "active",
                created-at: burn-block-height,
                hash-proof: hash-proof
            }
        )
        (var-set next-project-id (+ project-id u1))
        (ok project-id)
    )
)

(define-public (issue-certification 
    (project-id uint)
    (certification-type (string-ascii 50))
    (hash (string-ascii 64)))
    (let
        ((certification-id (var-get next-certification-id)))
        (asserts! (is-some (map-get? EngineerCredentials { engineer: tx-sender })) err-unauthorized)
        (map-insert Certifications
            { certification-id: certification-id }
            {
                project-id: project-id,
                certifier: tx-sender,
                certification-type: certification-type,
                timestamp: burn-block-height,
                hash: hash,
                status: "valid"
            }
        )
        (var-set next-certification-id (+ certification-id u1))
        (ok certification-id)
    )
)

(define-public (approve-project (project-id uint) (approval-type (string-ascii 50)))
    (let
        ((engineer-data (unwrap! (map-get? EngineerCredentials { engineer: tx-sender }) err-unauthorized)))
        (ok (map-insert ProjectApprovals
            { project-id: project-id, approval-type: approval-type }
            {
                approver: tx-sender,
                timestamp: burn-block-height,
                status: "approved"
            }
        ))
    )
)

(define-read-only (get-project (project-id uint))
    (map-get? Projects { project-id: project-id })
)

(define-read-only (get-certification (certification-id uint))
    (map-get? Certifications { certification-id: certification-id })
)

(define-read-only (get-engineer-credentials (engineer principal))
    (map-get? EngineerCredentials { engineer: engineer })
)

(define-read-only (get-project-approval (project-id uint) (approval-type (string-ascii 50)))
    (map-get? ProjectApprovals { project-id: project-id, approval-type: approval-type })
)