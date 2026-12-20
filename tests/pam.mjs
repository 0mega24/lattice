// The PAM service the lock picks (pam_service in scripts/lock-session), against a fake /etc/pam.d.
import { execFileSync } from "node:child_process";
import { mkdtempSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";

const script = fileURLToPath(new URL("../scripts/lock-session", import.meta.url));
const pick = (pamD) =>
    execFileSync(
        "python3",
        [
            "-c",
            `import importlib.machinery, importlib.util, sys
from pathlib import Path
loader = importlib.machinery.SourceFileLoader('lock_session', sys.argv[1])
m = importlib.util.module_from_spec(importlib.util.spec_from_loader(loader.name, loader))
loader.exec_module(m)
print(*m.pam_service(Path('/repo'), Path(sys.argv[2])))`,
            script,
            pamD,
        ],
        { encoding: "utf8" },
    ).trim();

const dir = mkdtempSync(join(tmpdir(), "lattice-pam-"));
try {
    // NixOS without a lattice service: no system-auth, so the system login service.
    writeFileSync(join(dir, "login"), "");
    assert.equal(pick(dir), `login ${dir}`);

    // Arch: system-auth is there, so the shipped file that includes it (as before).
    writeFileSync(join(dir, "system-auth"), "");
    assert.equal(pick(dir), "quickshell /repo/lock/pam");

    // A lattice service of the system (NixOS: security.pam.services.lattice = {}) wins.
    writeFileSync(join(dir, "lattice"), "");
    assert.equal(pick(dir), `lattice ${dir}`);
    rmSync(join(dir, "system-auth"));
    assert.equal(pick(dir), `lattice ${dir}`);
} finally {
    rmSync(dir, { recursive: true, force: true });
}
console.log("pam: ok");
