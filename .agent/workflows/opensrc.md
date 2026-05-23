---
description: Fetch dependency source code for deeper context
---

# Workflow: opensrc
**Command:** /opensrc
**Description:** Fetch dependency source code to give AI agents deeper implementation context.

## Steps
1. Identify the package or repository name you want to inspect (e.g., `zod`, `pypi:requests`, `crates:serde`, or `facebook/react`).
2. Run `opensrc path <package-spec>` to retrieve the local path to the cloned repository.
3. Use standard search/read tools on the printed path to inspect the source code.
