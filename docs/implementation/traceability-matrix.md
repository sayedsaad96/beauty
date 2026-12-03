# Traceability Matrix — FR → Tasks → AT

Generated from the task files (`tasks/*.md` "Requirements"/"AT" fields) and PRD v1.4 §18 on 20 Nov 2026, then checked: **all 141 FRs (130 P0, 11 P1) map to ≥ 1 task, and all 63 ATs map to ≥ 1 task.** When a task's requirements change, regenerate this file (the generator logic is described in `tool/ci/at_coverage` once M0-13 lands) and keep it in the same commit.

Test location convention per AT (ADR-28): tests carry the AT id in their name and live in the layer of the implementing task — pgTAP `supabase/tests/database/**`, race `supabase/tests/concurrency/**`, Edge `supabase/functions/**/tests/**`, Flutter `test/**` and `integration_test/**`, Admin `admin/src/**/*.test.tsx` and `admin/e2e/**`. M10-12 adds the end-to-end layer for every P0 AT; P1 ATs are evidenced by their P1 task before the flag is enabled. Mapping and M0-13 source scanning identify intended coverage only. M0-13 release enforcement joins required AT/layer/case IDs to dated runner artifacts with environment, build and provider mode, rejecting missing, failed, skipped or mock-only results where a real provider is required. Gate evidence links these results and provider/domain handoffs; local or synthetic runs do not substitute for required real integrations.

Figma screen → task mapping is in `docs/design/screen-map.md`.

## 1. FR → implementation tasks → acceptance tests

| FR | Priority | Implementation tasks | Acceptance tests |
|---|---|---|---|
| FR-D01 | P0 | M1-01, M2-11, M4-02 | AT-01 |
| FR-D02 | P0 | M2-11, M4-01, M4-02 | AT-01 |
| FR-D03 | P0 | M4-04 | AT-01 |
| FR-D04 | P0 | M4-04 | AT-01 |
| FR-D05 | P0 | M4-03, M4-04 | AT-02 |
| FR-D06 | P0 | M2-11, M3-03, M4-02 | AT-02 |
| FR-D07 | P0 | M2-10, M4-07, M4-11 | AT-03, AT-51 |
| FR-D08 | P0 | M2-08, M2-18, M4-03, M4-08 | AT-04 |
| FR-D09 | P0 | M2-11, M2-20, M4-01, M4-03 | AT-04 |
| FR-D10 | P0 | M4-01, M4-03, M4-08 | AT-04 |
| FR-D11 | P1 | M2-20, P1-01 | AT-04 |
| FR-B01 | P0 | M2-01, M2-05, M2-12, M2-13 | AT-05 |
| FR-B02 | P0 | M2-02, M2-06, M2-12, M2-14, M2-16, M4-04 | AT-02, AT-05 |
| FR-B03 | P0 | M2-02, M2-06, M2-12, M2-14 | AT-05 |
| FR-B04 | P0 | M2-01, M2-07, M2-17, M5-08 | AT-05, AT-49 |
| FR-B05 | P0 | M2-02, M2-06, M2-12, M2-15 | AT-02, AT-06 |
| FR-B06 | P0 | M1-01, M2-02, M2-06, M2-14, M2-15, M4-04 | AT-06 |
| FR-B07 | P0 | M3-01, M3-03, M3-05, M4-05, M5-03 | AT-06, AT-09 |
| FR-B08 | P0 | M2-02, M2-06, M2-12, M2-13, M2-15, M3-05, M3-08, M4-05, M4-06 | AT-06 |
| FR-B09 | P0 | M2-04, M2-08, M2-18, P1-02 (video) | AT-07 |
| FR-B10 | P0 | M2-04, M6-01, M6-02, M7-12 | AT-07 |
| FR-B11 | P0 | M2-04, M2-08, M2-18 | AT-07 |
| FR-B12 | P0 | M2-04, M2-08, M2-18, M6-15 | AT-04, AT-08 |
| FR-B13 | P0 | M2-04, M2-08, M2-18, M4-03, M6-15 | AT-04, AT-08 |
| FR-B14 | P0 | M2-04, M2-08, M2-18, P1-02 (video) | AT-07 |
| FR-BO01 | P0 | M2-03, M3-01, M3-04 | AT-09, AT-10, AT-11 |
| FR-BO02 | P0 | M2-03, M3-04 | AT-09, AT-10, AT-11, AT-50 |
| FR-BO03 | P0 | M3-04, M3-05, M3-06, M3-11 | AT-12, AT-13 |
| FR-BO04 | P0 | M3-04, M3-06, M3-07, M4-06, M5-04 | AT-13 |
| FR-BO05 | P0 | M3-01, M3-05, M4-05 | AT-14 |
| FR-BO06 | P0 | M3-08, M4-06, M5-04 | AT-14 |
| FR-BO07 | P0 | M3-05, M5-03 | AT-15 |
| FR-BO08 | P0 | M3-08, M3-09, M4-06, M5-04, M9-06 | AT-16 |
| FR-BO09 | P0 | M1-08, M2-02, M3-03, M10-03 | AT-17 |
| FR-BO10 | P0 | M2-10, M3-01, M3-05, M4-09 | AT-18 |
| FR-BO11 | P0 | M2-10, M3-05, M4-05 | AT-18 |
| FR-BO12 | P1 | P1-04 | AT-19 |
| FR-BO13 | P0 | M3-03, M4-05 | AT-09 |
| FR-BO14 | P0 | M2-06, M2-15, M3-05, M3-06 | AT-12 |
| FR-C01 | P0 | M3-02, M5-05 | AT-15, AT-20, AT-34 |
| FR-C02 | P0 | M3-02, M3-05, M5-03, M5-05, P1-14 | AT-15, AT-20, AT-34 |
| FR-C03 | P0 | M5-01, M5-02 | AT-15, AT-20, AT-21, AT-34, AT-53 |
| FR-C04 | P0 | M4-04, M5-04 | AT-20, AT-34 |
| FR-C05 | P0 | M3-02, M5-05 | AT-20, AT-34 |
| FR-C06 | P0 | M2-12, M3-05, M5-02, M5-03, P1-14 (bulk) | AT-15, AT-21, AT-53 |
| FR-C07 | P0 | M5-01, M5-07 | AT-18, AT-21 |
| FR-CL01 | P0 | M6-03, M6-04, M7-01, M7-02 | AT-22 |
| FR-CL02 | P0 | M6-04, M7-02 | AT-22 |
| FR-CL03 | P0 | M6-05, M7-03, M7-08 | AT-23 |
| FR-CL04 | P0 | M6-02, M7-12 | AT-24 |
| FR-CL05 | P0 | M6-06, M6-08, M7-02, M7-04, M7-08, M7-09 | AT-25 |
| FR-CL06 | P0 | M6-05, M6-07, M7-05, M7-10 | AT-26, AT-49, AT-52 |
| FR-CL07 | P0 | M6-07, M6-08, M7-04, M7-05, M7-09, M7-10 | AT-25, AT-26 |
| FR-CL08 | P0 | M6-08, M6-11, M7-05, M7-09, M7-10 | AT-25, AT-26 |
| FR-CL09 | P0 | M6-06, M6-10, M7-05, M7-08, M7-10 | AT-10, AT-26 |
| FR-CL10 | P0 | M6-11, M7-05, M7-10 | AT-26 |
| FR-CL11 | P0 | M6-12, M7-05, M7-10 | AT-27 |
| FR-CL12 | P0 | M6-08, M6-13, M7-04, M7-05, M7-10 | AT-26, AT-28 |
| FR-CL13 | P0 | M6-13, M7-05, M7-10, M9-06 | AT-26, AT-28 |
| FR-CL14 | P0 | M6-13, M7-05, M7-10 | AT-26, AT-28 |
| FR-CL15 | P0 | M6-07, M6-08, M6-15, M7-04 | AT-08, AT-30, AT-52 |
| FR-CL16 | P0 | M6-07, M6-08, M6-15, M7-04 | AT-08, AT-30, AT-52 |
| FR-CL17 | P0 | M6-07, M6-15 | AT-08, AT-30 |
| FR-CL18 | P0 | M6-15 | AT-08, AT-30 |
| FR-CL19 | P0 | M6-13, M7-05, M7-10 | AT-29, AT-30 |
| FR-CL20 | P0 | M6-11, M6-13, M7-05, M7-10 | AT-29, AT-30 |
| FR-CL21 | P0 | M6-14, M7-05, M7-10, M9-06 | AT-29, AT-30 |
| FR-CL22 | P0 | M1-15, M6-13, M7-05, M7-10, M8-04, M8-05 | AT-30 |
| FR-S01 | P0 | M6-01, M7-07, M9-14 | AT-31 |
| FR-S02 | P0 | M6-01, M7-07 | AT-31 |
| FR-S03 | P0 | M6-01, M6-09, M7-07, M7-11 | AT-31 |
| FR-S04 | P0 | M6-01, M6-10 | AT-31 |
| FR-S05 | P0 | M2-01, M2-13, M6-03, M7-01, M9-05 | AT-22, AT-23, AT-32, AT-62 |
| FR-S06 | P0 | M6-05, M7-03 | AT-33 |
| FR-S07 | P0 | M6-04, M6-07, M6-12, M7-02 | AT-22, AT-27, AT-49, AT-62 |
| FR-S08 | P0 | M1-02, M1-15, M6-04, M7-02, M8-04, M8-05 | AT-33 |
| FR-S09 | P0 | M6-03, M6-10, M7-01, M7-05 | AT-32 |
| FR-S10 | P0 | M6-05, M7-03, M9-05 | AT-23, AT-32 |
| FR-S11 | P0 | M3-01, M4-05, M5-04, M8-06 | AT-33 |
| FR-S12 | P0 | M3-02, M5-05, M8-08, M10-07 | AT-34 |
| FR-S13 | P0 | M8-04, M8-05, M9-04, M9-14 | AT-35 |
| FR-V01 | P0 | M6-09, M6-10, M7-11 | AT-36 |
| FR-V02 | P0 | M2-04, M6-09, M7-11, M10-07 | AT-36 |
| FR-V03 | P0 | M6-09 (+ legal OD-02) | AT-36, AT-37 |
| FR-V04 | P0 | M6-01, M6-09 | AT-36 |
| FR-V05 | P0 | M6-09, M7-11 | AT-36 |
| FR-V06 | P0 | M6-01, M6-09 | AT-31, AT-37 |
| FR-V07 | P0 | M6-09, M7-11 | AT-37, AT-50 |
| FR-R01 | P0 | M4-10, M6-14 | AT-38, AT-39 |
| FR-R02 | P0 | M3-09, M4-10 | AT-38 |
| FR-R03 | P0 | M3-09, M4-06, M4-10 | AT-16, AT-38 |
| FR-R04 | P0 | M4-10, M5-06 | AT-38 |
| FR-R05 | P0 | M6-14, M7-10 | AT-29, AT-39 |
| FR-R06 | P0 | M4-04, M4-10, M6-14 | AT-38, AT-39 |
| FR-N01 | P0 | M1-07, M8-01, M8-02 | AT-40 |
| FR-N02 | P0 | M4-06, M8-01 | AT-40 |
| FR-N03 | P0 | M8-01 | AT-40 |
| FR-N04 | P0 | M4-04, M6-12 | AT-27, AT-41 |
| FR-N05 | P0 | M2-10, M2-13, M4-11 | AT-03, AT-41 |
| FR-N06 | P0 | M1-11, M2-10, M4-11 | AT-03, AT-41 |
| FR-A01 | P0 | M1-15, M8-04, M9-04 | AT-23, AT-35, AT-42 |
| FR-A02 | P0 | M1-02, M1-15, M8-04, M9-03, M9-04 | AT-30, AT-35, AT-42 |
| FR-A03 | P0 | M6-15, M9-04, M9-06 | AT-30, AT-35, AT-42 |
| FR-A04 | P0 | M1-03, M1-05, M1-14, M5-08, M9-12 | AT-42, AT-49 |
| FR-A05 | P0 | M3-11, M9-02, M9-12, M10-02, M10-09 | AT-42, AT-44, AT-50 |
| FR-A06 | P0 | M2-01, M8-09, M9-13 | AT-05, AT-42 |
| FR-A07 | P0 | M9-04 | AT-42 |
| FR-A08 | P0 | M2-09, M9-10 | AT-43, AT-46 |
| FR-A09 | P0 | M9-12 | AT-44 |
| FR-A10 | P0 | M1-05, M1-13, M6-05, M9-05, M9-15 | AT-32 |
| FR-A11 | P0 | M9-02 | AT-21, AT-54, AT-57 |
| FR-A12 | P0 | M1-14, M9-03 | AT-57 |
| FR-A13 | P0 | M2-20, M4-01, M9-07, P1-03 (scheduling) | AT-58 |
| FR-A14 | P0 | M9-04, M9-07 | AT-58 |
| FR-A15 | P0 | M9-08 | AT-59, AT-61 |
| FR-A16 | P0 | M2-09, M2-19, M9-09 | AT-59, AT-60 |
| FR-A17 | P0 | M2-09, M2-19, M9-09 | AT-59, AT-62 |
| FR-A18 | P0 | M2-09, M2-19, M9-09 | AT-59, AT-60 |
| FR-A19 | P0 | M1-05, M1-13, M1-14, M8-09, M9-01, M9-15, P1-13 (extra roles) | AT-57, AT-60 |
| FR-A20 | P1 | M9-08 (P0 counts), P1-12 | AT-61 |
| FR-A21 | P0 | M1-01, M1-12, M9-07, M9-10, M9-11 | AT-58 |
| FR-A22 | P1 | P1-10 | AT-55, AT-61 |
| FR-A23 | P1 | P1-11 | AT-56, AT-61 |
| FR-A24 | P0 | M2-09, M9-09 | AT-59, AT-60, AT-62 |
| FR-A25 | P0 | M0-12, M1-13, M9-13, M10-08 | AT-57 |
| FR-M01 | P0 | M2-09, M2-19, M9-10 | AT-43, AT-46 |
| FR-M02 | P1 | P1-05 | AT-45, AT-46 |
| FR-M03 | P1 | P1-04 | AT-19 |
| FR-M04 | P1 | P1-06 | AT-47 |
| FR-M05 | P1 | P1-07 | AT-48 |
| FR-RT01 | P0 | M4-09 | AT-51 |
| FR-RT02 | P0 | M6-16, M7-06 | AT-52 |
| FR-RT03 | P0 | M4-07, M4-08 | AT-51 |
| FR-RT04 | P0 | M5-01, M7-01 | AT-53 |
| FR-RT05 | P0 | M3-05, M5-01, M5-03 | AT-53 |
| FR-RT06 | P0 | M4-09, M6-16, M8-07 | AT-54 |
| FR-RT07 | P0 | M1-02, M8-01, M8-03, P1-10 (campaigns) | AT-55 |
| FR-RT08 | P1 | P1-08 | AT-56 |
| FR-RT09 | P1 | M8-03 (hidden toggle), P1-09 | AT-55 |
| FR-RT10 | P0 | M8-07 | AT-54 |
| FR-SC01 | P0 | M0-12, M10-11 | AT-63 |

NFRs: NFR-01/02 → M2-03, M3-04, M3-10, M6-10 · NFR-03 → M10-01 (+ every RLS task) · NFR-04 → M1-10, M5-03, M7-07 · NFR-05 → M10-04 · NFR-06 → M3-11, M10-02, M10-09 · NFR-07 → M1-06, M10-08 · NFR-08 → M0-11, M1-09, M10-05 · NFR-09 → M1-08, M10-03 · NFR-10 → M2-04, M2-08 · NFR-11 → ADR-17 (all command tasks) · NFR-12/15 → M10-07 + OD-02/04/07 · NFR-13 → M10-06 · NFR-14 → M1-06, M10-09 · NFR-16 → M8-07, M10-07 · NFR-17 → M10-12 (beta plan).

## 2. AT → implementing / evidencing tasks

| AT | Scope | FRs (PRD §18) | Tasks |
|---|---|---|---|
| AT-01 | P0 | FR-D01…D04 | M1-10, M2-11, M4-01, M4-02, M4-04, M4-05, M10-12 |
| AT-02 | P0 | FR-D05, D06, B02, B05 | M2-02, M2-06, M2-11, M2-15, M3-03, M4-02, M4-04, M10-12 |
| AT-03 | P0 | FR-D07, N05, N06 | M2-10, M2-13, M4-11, M10-12 |
| AT-04 | P0+P1 | FR-D08…D11, B12, B13 | M2-08, M2-18, M2-20, M4-01, M4-03, M10-12, P1-01 |
| AT-05 | P0 | FR-B01…B04, A06 | M2-01, M2-05, M2-07, M2-12, M2-13, M2-17, M5-08, M8-09, M10-12 |
| AT-06 | P0 | FR-B05…B08 | M2-02, M2-06, M2-12, M2-14, M2-15, M3-03, M4-04, M10-12 |
| AT-07 | P0 (video P1) | FR-B09, B10, B11, B14 | M2-04, M2-08, M2-18, M6-02, M7-12, M10-12, P1-02 |
| AT-08 | P0 | FR-B12, B13, CL15…CL18 | M2-04, M6-07, M6-08, M6-15, M7-04, M10-12 |
| AT-09 | P0 | FR-B07, BO01, BO02, BO13 | M3-01, M3-03, M3-05, M4-05, M10-12 |
| AT-10 | P0 | FR-BO01, BO02, CL09 | M2-03, M3-04, M3-10, M6-10, M10-12 |
| AT-11 | P0 | FR-BO01, BO02 | M2-03, M2-16, M3-04, M3-10, M10-12 |
| AT-12 | P0 | FR-BO03, BO14 | M3-05, M3-06, M3-10, M4-05, M10-12 |
| AT-13 | P0 | FR-BO03, BO04 | M3-04, M3-07, M3-10, M4-06, M5-04, M10-12 |
| AT-14 | P0 | FR-BO05, BO06 | M3-01, M3-08, M3-10, M4-06, M5-04, M10-12 |
| AT-15 | P0 | FR-BO07, C01, C02, C03, C06 | M3-02, M3-05, M5-02, M5-03, M5-05, M10-12 |
| AT-16 | P0 | FR-BO08, R03 | M3-08, M3-09, M4-06, M5-04, M9-06, M10-12 |
| AT-17 | P0 | FR-BO09 | M1-08, M3-03, M10-03, M10-12 |
| AT-18 | P0 | FR-BO10, BO11, C07 | M2-10, M3-01, M3-05, M4-05, M5-03, M10-12 |
| AT-19 | P1 | FR-BO12, M03 | P1-04 |
| AT-20 | P0 | FR-C01…C05 | M3-02, M5-04, M5-05, M10-01, M10-12 |
| AT-21 | P0 | FR-C03, C06, C07, A11 | M5-01, M5-02, M5-07, M9-02, M10-12 |
| AT-22 | P0 | FR-CL01, CL02, S05, S07 | M1-11, M6-01, M6-03, M6-04, M7-01, M7-02, M10-01, M10-12 |
| AT-23 | P0 | FR-CL03, S05, S10, A01 | M6-05, M7-03, M7-08, M9-05, M10-12 |
| AT-24 | P0 | FR-CL04 | M6-02, M6-04, M7-02, M7-12, M10-12 |
| AT-25 | P0 | FR-CL05, CL07, CL08 | M6-06, M6-08, M7-04, M7-08, M7-09, M10-12 |
| AT-26 | P0 | FR-CL06…CL10, CL12…CL14 | M6-07, M6-10, M6-11, M7-05, M7-10, M10-12 |
| AT-27 | P0 | FR-CL11, N04, S07 | M6-12, M7-05, M7-10, M10-01, M10-12 |
| AT-28 | P0 | FR-CL12…CL14 | M6-13, M7-05, M7-10, M10-12 |
| AT-29 | P0 | FR-CL19…CL21, R05 | M6-13, M7-05, M7-10, M9-06, M10-12 |
| AT-30 | P0 | FR-CL15…CL22, A02, A03 | M6-15, M8-04, M9-04, M10-12 |
| AT-31 | P0 | FR-S01…S04, V06 | M6-01, M6-10, M7-07, M9-14, M10-12 |
| AT-32 | P0 | FR-S05, S09, S10, A10 | M6-03, M6-10, M7-01, M9-05, M10-12 |
| AT-33 | P0 | FR-S06, S08, S11 | M8-04, M8-06, M10-12 |
| AT-34 | P0 | FR-S12, C01…C05 | M3-02, M5-05, M10-07, M10-12 |
| AT-35 | P0 | FR-S13, A01…A03 | M1-15, M8-04, M8-05, M9-04, M9-14, M10-12 |
| AT-36 | P0 | FR-V01…V05 | M6-09, M7-11, M10-07, M10-12 |
| AT-37 | P0 | FR-V07, V03, V06 | M6-09, M7-11, M10-12 |
| AT-38 | P0 | FR-R01…R04, R06 | M3-09, M4-10, M5-06, M10-12 |
| AT-39 | P0 | FR-R01, R05, R06 | M6-14, M7-05, M7-10, M9-06, M10-12 |
| AT-40 | P0 | FR-N01…N03 | M1-07, M8-01, M8-02, M10-12 |
| AT-41 | P0 | FR-N04…N06 | M1-11, M2-10, M4-11, M10-12 |
| AT-42 | P0 | FR-A01…A07 | M1-03, M1-06, M1-10, M8-08, M8-09, M9-03, M9-04, M9-12, M9-13, M10-12 |
| AT-43 | P0 | FR-A08, M01 | M2-09, M2-19, M9-10, M10-12 |
| AT-44 | P0 | FR-A05, A09 | M3-11, M9-12, M10-02, M10-09, M10-12 |
| AT-45 | P1 | FR-M02 | P1-05 |
| AT-46 | P0+P1 | FR-M01, M02, A08 | M2-09, M2-19, M9-10, M10-12, P1-05 |
| AT-47 | P1 | FR-M04 | P1-06 |
| AT-48 | P1 | FR-M05 | P1-07 |
| AT-49 | P0 | FR-B04, CL06, S07, A04 | M1-02, M2-01, M2-07, M3-01, M6-01, M6-07, M10-01, M10-12 |
| AT-50 | P0 | FR-BO02, A05, V07 | M1-03, M1-04, M1-08, M3-11, M10-02, M10-12 |
| AT-51 | P0 | FR-RT01, RT03, D07 | M4-07, M4-08, M4-09, M10-12 |
| AT-52 | P0 | FR-RT02, CL06, CL15, CL16 | M6-16, M7-06, M10-12 |
| AT-53 | P0 | FR-RT04, RT05, C03, C06 | M5-01, M5-03, M7-01, M10-12 |
| AT-54 | P0 | FR-RT06, RT10, A11 | M8-07, M10-12 |
| AT-55 | P0+P1 | FR-RT07, RT09, A22 | M8-03, M10-12, P1-09, P1-10 |
| AT-56 | P1 | FR-RT08, A23 | P1-08, P1-11 |
| AT-57 | P0 | FR-A11, A12, A19, A25 | M1-04, M1-05, M1-13, M1-14, M9-01, M9-02, M9-03, M9-13, M9-15, M10-08, M10-12 |
| AT-58 | P0 | FR-A13, A14, A21 | M1-01, M1-12, M2-20, M9-07, M9-11, M10-12, P1-03 |
| AT-59 | P0 | FR-A15…A18, A24 | M9-08, M9-09, M10-12 |
| AT-60 | P0 | FR-A16, A18, A19, A24 | M9-09, M10-12, P1-13 |
| AT-61 | P0+P1 | FR-A15, A20, A22, A23 | M9-08, M10-12, P1-10, P1-11, P1-12 |
| AT-62 | P0 | FR-A17, A24, S05, S07 | M2-09, M2-19, M9-09, M10-12 |
| AT-63 | P0 scope | FR-SC01 | M0-12, M10-11 |
