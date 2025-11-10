;; Childcare Coordination Hub Contract
;; Manages caregiver verification, parent-caregiver matching, emergency protocols, and cooperative childcare

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-not-verified (err u104))
(define-constant err-invalid-status (err u105))
(define-constant err-invalid-data (err u106))
(define-constant err-insufficient-funds (err u107))

;; User types
(define-constant type-parent u1)
(define-constant type-caregiver u2)

;; Booking status
(define-constant status-pending u1)
(define-constant status-confirmed u2)
(define-constant status-active u3)
(define-constant status-completed u4)
(define-constant status-cancelled u5)

;; Data Variables
(define-data-var next-user-id uint u1)
(define-data-var next-booking-id uint u1)
(define-data-var next-coop-id uint u1)
(define-data-var next-emergency-id uint u1)

;; Data Maps
(define-map users
  principal
  {
    user-id: uint,
    user-type: uint,
    name: (string-ascii 100),
    location: (string-ascii 200),
    phone: (string-ascii 20),
    verified: bool,
    active: bool,
    rating-sum: uint,
    rating-count: uint,
    registered-at: uint
  }
)

(define-map caregivers
  principal
  {
    experience-years: uint,
    certifications: (string-ascii 300),
    background-check: bool,
    license-verified: bool,
    specializations: (string-ascii 200),
    hourly-rate: uint,
    availability-hours: uint,
    total-bookings: uint,
    bio: (string-ascii 500)
  }
)

(define-map parents
  principal
  {
    children-count: uint,
    ages: (string-ascii 50),
    special-needs: (string-ascii 300),
    preferred-hours: (string-ascii 100),
    neighborhood: (string-ascii 100),
    requirements: (string-ascii 300)
  }
)

(define-map bookings
  uint
  {
    booking-id: uint,
    parent: principal,
    caregiver: principal,
    start-date: uint,
    end-date: uint,
    hours-per-day: uint,
    total-cost: uint,
    payment-escrowed: uint,
    status: uint,
    created-at: uint,
    confirmed-at: uint,
    completed-at: uint
  }
)

(define-map emergency-contacts
  { user: principal, contact-id: uint }
  {
    name: (string-ascii 100),
    relationship: (string-ascii 50),
    phone: (string-ascii 20),
    address: (string-ascii 200),
    priority: uint
  }
)

(define-map medical-info
  principal
  {
    allergies: (string-ascii 300),
    medications: (string-ascii 300),
    conditions: (string-ascii 300),
    doctor-name: (string-ascii 100),
    doctor-phone: (string-ascii 20),
    insurance-info: (string-ascii 200)
  }
)

(define-map cooperatives
  uint
  {
    coop-id: uint,
    name: (string-ascii 100),
    organizer: principal,
    member-count: uint,
    weekly-hours: uint,
    cost-per-family: uint,
    created-at: uint,
    active: bool
  }
)

(define-map coop-members
  { coop-id: uint, member: principal }
  {
    joined-at: uint,
    hours-contributed: uint,
    payment-current: bool
  }
)

(define-map caregiver-references
  { caregiver: principal, reference-id: uint }
  {
    reference-name: (string-ascii 100),
    relationship: (string-ascii 50),
    contact: (string-ascii 20),
    verified: bool,
    comments: (string-ascii 300)
  }
)

(define-map ratings
  { booking-id: uint, rater: principal }
  {
    rating: uint,
    comment: (string-ascii 300),
    rated-at: uint
  }
)

;; Private Functions
(define-private (calculate-average-rating (rating-sum uint) (rating-count uint))
  (if (> rating-count u0)
    (/ rating-sum rating-count)
    u0
  )
)

;; Public Functions - User Management
(define-public (register-user (user-type uint) (name (string-ascii 100)) 
                             (location (string-ascii 200)) (phone (string-ascii 20)))
  (let
    (
      (user-id (var-get next-user-id))
      (caller tx-sender)
    )
    (asserts! (is-none (map-get? users caller)) err-already-exists)
    (asserts! (or (is-eq user-type type-parent) (is-eq user-type type-caregiver)) (err u108))
    
    (map-set users caller {
      user-id: user-id,
      user-type: user-type,
      name: name,
      location: location,
      phone: phone,
      verified: false,
      active: true,
      rating-sum: u0,
      rating-count: u0,
      registered-at: stacks-block-height
    })
    
    (var-set next-user-id (+ user-id u1))
    (ok user-id)
  )
)

(define-public (verify-user (user principal))
  (let
    (
      (user-data (unwrap! (map-get? users user) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set users user (merge user-data { verified: true }))
    (ok true)
  )
)

;; Public Functions - Caregiver Setup
(define-public (setup-caregiver-profile (experience uint) (certs (string-ascii 300))
                                        (specs (string-ascii 200)) (rate uint)
                                        (hours uint) (bio (string-ascii 500)))
  (let
    (
      (caller tx-sender)
      (user-data (unwrap! (map-get? users caller) err-not-found))
    )
    (asserts! (is-eq (get user-type user-data) type-caregiver) err-unauthorized)
    
    (map-set caregivers caller {
      experience-years: experience,
      certifications: certs,
      background-check: false,
      license-verified: false,
      specializations: specs,
      hourly-rate: rate,
      availability-hours: hours,
      total-bookings: u0,
      bio: bio
    })
    (ok true)
  )
)

(define-public (verify-background-check (caregiver principal))
  (let
    (
      (caregiver-data (unwrap! (map-get? caregivers caregiver) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set caregivers caregiver
      (merge caregiver-data { background-check: true }))
    (ok true)
  )
)

(define-public (verify-license (caregiver principal))
  (let
    (
      (caregiver-data (unwrap! (map-get? caregivers caregiver) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set caregivers caregiver
      (merge caregiver-data { license-verified: true }))
    (ok true)
  )
)

(define-public (add-reference (reference-id uint) (ref-name (string-ascii 100))
                              (relationship (string-ascii 50)) (contact (string-ascii 20))
                              (comments (string-ascii 300)))
  (let
    (
      (caller tx-sender)
    )
    (unwrap! (map-get? caregivers caller) err-not-found)
    
    (map-set caregiver-references { caregiver: caller, reference-id: reference-id } {
      reference-name: ref-name,
      relationship: relationship,
      contact: contact,
      verified: false,
      comments: comments
    })
    (ok true)
  )
)

;; Public Functions - Parent Setup
(define-public (setup-parent-profile (children uint) (ages (string-ascii 50))
                                     (special-needs (string-ascii 300)) (hours (string-ascii 100))
                                     (neighborhood (string-ascii 100)) (requirements (string-ascii 300)))
  (let
    (
      (caller tx-sender)
      (user-data (unwrap! (map-get? users caller) err-not-found))
    )
    (asserts! (is-eq (get user-type user-data) type-parent) err-unauthorized)
    
    (map-set parents caller {
      children-count: children,
      ages: ages,
      special-needs: special-needs,
      preferred-hours: hours,
      neighborhood: neighborhood,
      requirements: requirements
    })
    (ok true)
  )
)

;; Public Functions - Emergency & Medical
(define-public (add-emergency-contact (contact-id uint) (name (string-ascii 100))
                                      (relationship (string-ascii 50)) (phone (string-ascii 20))
                                      (address (string-ascii 200)) (priority uint))
  (begin
    (map-set emergency-contacts { user: tx-sender, contact-id: contact-id } {
      name: name,
      relationship: relationship,
      phone: phone,
      address: address,
      priority: priority
    })
    (ok true)
  )
)

(define-public (set-medical-info (allergies (string-ascii 300)) (medications (string-ascii 300))
                                 (conditions (string-ascii 300)) (doctor-name (string-ascii 100))
                                 (doctor-phone (string-ascii 20)) (insurance (string-ascii 200)))
  (begin
    (map-set medical-info tx-sender {
      allergies: allergies,
      medications: medications,
      conditions: conditions,
      doctor-name: doctor-name,
      doctor-phone: doctor-phone,
      insurance-info: insurance
    })
    (ok true)
  )
)

;; Public Functions - Booking
(define-public (create-booking (caregiver principal) (start-date uint) (end-date uint)
                               (hours-per-day uint))
  (let
    (
      (booking-id (var-get next-booking-id))
      (caller tx-sender)
      (parent-data (unwrap! (map-get? parents caller) err-not-found))
      (caregiver-data (unwrap! (map-get? caregivers caregiver) err-not-found))
      (caregiver-user (unwrap! (map-get? users caregiver) err-not-found))
      (days (- end-date start-date))
      (total-hours (* days hours-per-day))
      (total-cost (* total-hours (get hourly-rate caregiver-data)))
    )
    (asserts! (get verified caregiver-user) err-not-verified)
    (asserts! (get background-check caregiver-data) err-not-verified)
    (asserts! (> total-cost u0) err-invalid-data)
    
    (try! (stx-transfer? total-cost caller (as-contract tx-sender)))
    
    (map-set bookings booking-id {
      booking-id: booking-id,
      parent: caller,
      caregiver: caregiver,
      start-date: start-date,
      end-date: end-date,
      hours-per-day: hours-per-day,
      total-cost: total-cost,
      payment-escrowed: total-cost,
      status: status-pending,
      created-at: stacks-block-height,
      confirmed-at: u0,
      completed-at: u0
    })
    
    (var-set next-booking-id (+ booking-id u1))
    (ok booking-id)
  )
)

(define-public (confirm-booking (booking-id uint))
  (let
    (
      (booking (unwrap! (map-get? bookings booking-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get caregiver booking)) err-unauthorized)
    (asserts! (is-eq (get status booking) status-pending) err-invalid-status)
    
    (map-set bookings booking-id (merge booking {
      status: status-confirmed,
      confirmed-at: stacks-block-height
    }))
    (ok true)
  )
)

(define-public (complete-booking (booking-id uint))
  (let
    (
      (booking (unwrap! (map-get? bookings booking-id) err-not-found))
      (caregiver-data (unwrap! (map-get? caregivers (get caregiver booking)) err-not-found))
    )
    (asserts! (is-eq tx-sender (get parent booking)) err-unauthorized)
    (asserts! (is-eq (get status booking) status-confirmed) err-invalid-status)
    
    (try! (as-contract (stx-transfer? (get payment-escrowed booking) tx-sender (get caregiver booking))))
    
    (map-set bookings booking-id (merge booking {
      status: status-completed,
      completed-at: stacks-block-height
    }))
    
    (map-set caregivers (get caregiver booking)
      (merge caregiver-data {
        total-bookings: (+ (get total-bookings caregiver-data) u1)
      }))
    (ok true)
  )
)

;; Public Functions - Cooperatives
(define-public (create-cooperative (name (string-ascii 100)) (weekly-hours uint) (cost-per-family uint))
  (let
    (
      (coop-id (var-get next-coop-id))
      (caller tx-sender)
    )
    (unwrap! (map-get? parents caller) err-not-found)
    
    (map-set cooperatives coop-id {
      coop-id: coop-id,
      name: name,
      organizer: caller,
      member-count: u1,
      weekly-hours: weekly-hours,
      cost-per-family: cost-per-family,
      created-at: stacks-block-height,
      active: true
    })
    
    (map-set coop-members { coop-id: coop-id, member: caller } {
      joined-at: stacks-block-height,
      hours-contributed: u0,
      payment-current: true
    })
    
    (var-set next-coop-id (+ coop-id u1))
    (ok coop-id)
  )
)

(define-public (join-cooperative (coop-id uint))
  (let
    (
      (caller tx-sender)
      (coop (unwrap! (map-get? cooperatives coop-id) err-not-found))
    )
    (unwrap! (map-get? parents caller) err-not-found)
    (asserts! (get active coop) err-invalid-status)
    
    (try! (stx-transfer? (get cost-per-family coop) caller (as-contract tx-sender)))
    
    (map-set coop-members { coop-id: coop-id, member: caller } {
      joined-at: stacks-block-height,
      hours-contributed: u0,
      payment-current: true
    })
    
    (map-set cooperatives coop-id
      (merge coop { member-count: (+ (get member-count coop) u1) }))
    (ok true)
  )
)

;; Public Functions - Ratings
(define-public (rate-booking (booking-id uint) (rating uint) (comment (string-ascii 300)))
  (let
    (
      (caller tx-sender)
      (booking (unwrap! (map-get? bookings booking-id) err-not-found))
      (is-parent (is-eq caller (get parent booking)))
      (rated-user (if is-parent (get caregiver booking) (get parent booking)))
      (user-data (unwrap! (map-get? users rated-user) err-not-found))
    )
    (asserts! (is-eq (get status booking) status-completed) err-invalid-status)
    (asserts! (or is-parent (is-eq caller (get caregiver booking))) err-unauthorized)
    (asserts! (and (>= rating u10) (<= rating u50)) (err u109))
    
    (map-set ratings { booking-id: booking-id, rater: caller } {
      rating: rating,
      comment: comment,
      rated-at: stacks-block-height
    })
    
    (map-set users rated-user (merge user-data {
      rating-sum: (+ (get rating-sum user-data) rating),
      rating-count: (+ (get rating-count user-data) u1)
    }))
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-user (user principal))
  (map-get? users user)
)

(define-read-only (get-caregiver (caregiver principal))
  (map-get? caregivers caregiver)
)

(define-read-only (get-parent (parent principal))
  (map-get? parents parent)
)

(define-read-only (get-booking (booking-id uint))
  (map-get? bookings booking-id)
)

(define-read-only (get-cooperative (coop-id uint))
  (map-get? cooperatives coop-id)
)

(define-read-only (get-emergency-contact (user principal) (contact-id uint))
  (map-get? emergency-contacts { user: user, contact-id: contact-id })
)

(define-read-only (get-medical-info (user principal))
  (map-get? medical-info user)
)

(define-read-only (get-average-rating (user principal))
  (match (map-get? users user)
    user-data (ok (calculate-average-rating (get rating-sum user-data) (get rating-count user-data)))
    err-not-found
  )
)

;; title: childcare-coordination-hub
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

