# Emergency Passport

iOS app. A patient-managed Sickle Cell Disease emergency profile and self-tracking tool.

Part of the [Red Cell Systems](../README.md) platform. This is the first app on the platform.

## Why

When a sickle cell patient arrives at an ER in crisis, the staff often has no context: no genotype, no baseline hemoglobin, no pain plan, no hematologist contact. The patient is in too much pain to recite their history. Care is delayed, under-treated, or mishandled.

Emergency Passport fixes the information gap with a portable, patient-controlled profile that can be shared in seconds via QR, PDF, or Apple Wallet.

## Positioning

Patient-managed personal health record. Low regulatory burden. Not a medical device. AI features are tightly bounded — summarize, organize, explain, draft. Never diagnose, prescribe, or tell the patient whether to go to the ER.

## MVP scope

### 1. Emergency Passport (free)

Portable SCD profile:

- Genotype
- Baseline hemoglobin
- Baseline oxygen saturation (if known)
- Hematologist / clinic contact
- Caregiver contacts
- Current medications
- Allergies
- Transfusion history
- History of acute chest syndrome, stroke, priapism, kidney disease, splenic issues
- Pain plan upload
- Preferred hospital
- Insurance card
- Pharmacy
- "What usually works for me"
- "What has not worked / adverse reactions"

Outputs:

- QR code
- Share link with expiration
- One-page PDF
- Apple Wallet-style emergency card (later)
- "ER mode" screen with the minimum critical data

### 2. Crisis Log

Logging during pain must take under 60 seconds. Big buttons, body map, voice note, "finish later."

Capture:

- Pain severity
- Pain location
- Start time
- Suspected trigger
- Meds taken
- Hydration
- Sleep
- Stress
- Illness / infection
- Temperature / cold exposure
- Menstruation (if relevant)
- ER visit yes/no
- Hospitalization yes/no
- Outcome
- Notes for doctor

### 3. Medication + Routine Tracker

- Medication list
- Hydroxyurea reminders
- Refill reminders
- Lab appointment reminders
- Side effect notes
- Missed-dose history

No dosing advice. Adherence nudges only — never "change your dose."

### 4. AI Care Brief

First AI feature. Generates:

- ER brief — "Here is what the ER should know."
- Clinic visit summary — crisis history since last appointment
- Medication summary — adherence / missed-dose pattern
- School / work letter draft
- Questions for hematologist
- Plain-English lab explanation
- Caregiver handoff summary

Bounded: summarize, organize, explain, draft. Never diagnose, prescribe, or triage.

### 5. Caregiver Sharing

- Caregiver invite
- Read-only emergency access
- Temporary share links
- Pediatric account mode
- "Notify caregiver I'm in crisis" button

Critical for pediatric, teen, and severe adult SCD workflows.

### 6. Apple Health / Wearable Import (passive)

- Heart rate
- Resting heart rate
- HRV
- Sleep duration
- Activity
- SpO₂ (if available)
- Wrist temperature (if available)

Labeled as **personal pattern tracking**, not medical crisis prediction. Builds the data foundation without taking on the regulatory weight of prediction.

## Status

Xcode project scaffolded for the Emergency Passport MVP. The native iOS pass includes local SwiftData profile storage, mocked expiring share links, QR output, a one-page PDF export path, ER Mode, the first Crisis Log workflow with big-tap pain capture, body map, finish-later drafts, optional voice notes, the first Medication + Routine Tracker with medication records, hydroxyurea reminders, refill/lab reminders, side-effect notes, missed-dose history, and the first bounded AI Care Brief surface with local mock drafting plus chat.
