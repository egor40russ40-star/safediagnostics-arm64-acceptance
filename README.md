Temporary, public test-only source for SafeDiagnostics 1.2.
Only three original read-only scripts and the dedicated workflow are included.
The job verifies exact source SHA-256 values, fetches original Smartmontools from its official release, verifies all hashes, and extracts only the required tools (no installation). No third-party binaries, host reports, customer records, accounts, API credentials, or other project files are published.
Free standard GitHub-hosted Windows 11 ARM64 runner. One job, eight-minute limit. GitHub provisions 16 GB in the cloud; no NucBox VM or memory reservation. No disk stress or SMART self-test.
This job only tests guest execution, not physical Kingston/SMART acceptance. A failed stage must not count as PASS.
