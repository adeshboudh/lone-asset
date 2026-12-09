<!--
SPDX-FileCopyrightText: 2026 Lone Asset contributors
SPDX-License-Identifier: MIT
-->

# Parked retired-subject tests — do not delete

Suites for systems the sandbox-character rehost retired (old player, weapon framework, ballistics, inventory, pickups, old audio buses, old saves): they fail against the current tree by design and are excluded from both runners (`tools/ci/run_tests.sh` scans only `tests/unit` + `tests/scenarios`; `tests/sandbox/run_all_repo.sh` scans only `tests/sandbox/`). A passing suite here would mean the test no longer matches its retired subject. Keep parked as archaeology for future rewrites (several were re-verified red unmodified before parking); delete a file only when its subject is deliberately restored elsewhere, and record the restore in the handoff.
