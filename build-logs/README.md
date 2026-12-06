# Build logs

Real logs from the packaging session (Godot 4.5.1 headless, Linux x86_64).

| File | What it is |
|---|---|
| `ci-tests.log` | full console transcript of `tests/TestRunner.tscn` (43 PASS, 0 FAIL) |
| `test-report.log` | summary written by the test runner itself |
| `boot-smoke.log` | `Boot → MainMenu` real entry-point run (`--quit-after 400`), exit 0 |
| `level-forest-smoke.log` | forest theatre runtime (`--quit-after 700`), exit 0 |
| `menu-smoke.log` | every UI scene booted headlessly (8/8, 0 script errors) |
| `import.log` | headless asset import (created again by CI on every build) |
| `export.log` | Android export log — produced by GitHub Actions, not by this environment |

CI uploads the same folder as the `QANAS-PRO-build-logs` artifact.
