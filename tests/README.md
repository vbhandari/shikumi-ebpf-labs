# Tests

`bash tests/test-unprivileged.sh` checks shell syntax, helper and evidence
checker behavior, compilation that does not require the running kernel's
BTF, and the Go unit tests. It does not load BPF, require sudo, start Docker,
or modify networking. CI is configured to run this suite in an Ubuntu 26.04
container; the hosted workflow has not yet been verified.

On the dedicated VM, after `sudo -v`, run
`bash tests/test-vm-smoke.sh` for a bounded, single-process CO-RE load and
trace. This is a local-kernel smoke test, not a portability test. The complete
privileged acceptance workflows are the individual lab instructions; they
include isolated networking, BPF LSM, link pinning, and an optional Docker
stage. Run them only on an authorized, recoverable VM.

After completing the exercises, `bash bin/shikumi-check all` validates the
recorded evidence. It intentionally fails when a planned feature, the second
kernel, Docker capstone evidence, or another required result is missing.
