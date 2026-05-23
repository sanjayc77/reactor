## opensrc

This project supports using `opensrc` to fetch and reference dependency source code for deeper context.

Rules:
- When you need to understand how an external dependency works, locate its source code using `opensrc path <spec>`.
- Supported package specifications:
  - npm: `opensrc path <package>` (e.g. `zod`)
  - PyPI: `opensrc path pypi:<package>` (e.g. `pypi:requests`)
  - Cargo: `opensrc path crates:<package>` (e.g. `crates:serde`)
  - GitHub: `opensrc path <owner>/<repo>` (e.g. `facebook/react`)
- Use the path returned by `opensrc path <spec>` to search, list, or view files in the dependency's codebase.
- Do not commit any fetched dependency source code located in `~/.opensrc/` to this repository.
