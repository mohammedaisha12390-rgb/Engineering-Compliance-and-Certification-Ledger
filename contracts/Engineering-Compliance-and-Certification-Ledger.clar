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

(define-data-var next-milestone-id uint u1)

(define-map ProjectMilestones
    { milestone-id: uint }
    {
        project-id: uint,
        title: (string-ascii 100),
        target-date: uint,
        completion-date: (optional uint),
        verifier: (optional principal),
        verified: bool,
        evidence-hash: (optional (string-ascii 64))
    }
)

(define-public (create-milestone (project-id uint) (title (string-ascii 100)) (target-date uint))
    (let
        ((milestone-id (var-get next-milestone-id))
         (project-data (unwrap! (map-get? Projects { project-id: project-id }) err-not-found)))
        (asserts! (is-eq tx-sender (get owner project-data)) err-unauthorized)
        (map-insert ProjectMilestones
            { milestone-id: milestone-id }
            {
                project-id: project-id,
                title: title,
                target-date: target-date,
                completion-date: none,
                verifier: none,
                verified: false,
                evidence-hash: none
            }
        )
        (var-set next-milestone-id (+ milestone-id u1))
        (ok milestone-id)
    )
)

(define-public (complete-milestone (milestone-id uint) (evidence-hash (string-ascii 64)))
    (let
        ((milestone-data (unwrap! (map-get? ProjectMilestones { milestone-id: milestone-id }) err-not-found))
         (project-data (unwrap! (map-get? Projects { project-id: (get project-id milestone-data) }) err-not-found)))
        (asserts! (is-eq tx-sender (get owner project-data)) err-unauthorized)
        (map-set ProjectMilestones
            { milestone-id: milestone-id }
            (merge milestone-data
                {
                    completion-date: (some burn-block-height),
                    evidence-hash: (some evidence-hash)
                }
            )
        )
        (ok true)
    )
)

(define-public (verify-milestone (milestone-id uint))
    (let
        ((milestone-data (unwrap! (map-get? ProjectMilestones { milestone-id: milestone-id }) err-not-found)))
        (asserts! (is-some (map-get? EngineerCredentials { engineer: tx-sender })) err-unauthorized)
        (asserts! (is-some (get completion-date milestone-data)) err-unauthorized)
        (map-set ProjectMilestones
            { milestone-id: milestone-id }
            (merge milestone-data
                {
                    verifier: (some tx-sender),
                    verified: true
                }
            )
        )
        (ok true)
    )
)

(define-read-only (get-milestone (milestone-id uint))
    (map-get? ProjectMilestones { milestone-id: milestone-id })
)

(define-read-only (get-milestone-progress (project-id uint))
    (let
        ((milestones-completed u0)
         (total-milestones u0))
        {
            project-id: project-id,
            completion-percentage: u0,
            verified-milestones: u0
        }
    )
)