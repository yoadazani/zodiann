# ZOD-REL-007 - Final specification-coverage verification pass

## Metadata

- **ID:** ZOD-REL-007
- **Category:** [Release Preparation](../README.md#release-preparation) (`release-preparation/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Not Started
- **Scope:** MVP

## Description

Before release, re-verify every requirement ID in the spec traces to at least one completed task and its tests — the completeness check this document itself was built to satisfy (`TASKS.md` §8, "Specification coverage checklist").

## Implementation Details

- Walk the "Specification references" field of every task in this document against the spec's own ID lists (NAV-*, WH-*, SQ-*, EX-*, ARCH-*, L-*, DATA-*, NFR-*, T-*, CRS-A*, ACC-*, D-*, R-*) and confirm none were silently dropped.
- Cross-check against `TASKS.md` §8's "Specification coverage checklist."

## Design Reference

No direct design reference applies.

## Acceptance Criteria

- [ ] Every requirement ID in the spec is confirmed covered by at least one completed task.
- [ ] Any gap found is either closed with a new task or explicitly logged as a conscious scope decision.

## Dependencies

- Every task in this document

## Specification References

- "Completeness verification" (task-breakdown process requirement)

## Notes

- **From ZOD-TST-017 (2026-12-01):** the Gate 1 release checklist (the phone-only comparisons, [`docs/ci.md`](../../ci.md) section 9) is part of release verification and must pass on the release head. No pull request check runs it.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Release Preparation" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
