// The PAM service the lock picks (pam_service in helper/src/lock.rs), against a fake /etc/pam.d.
import { execFileSync } from "node:child_process";
import { mkdtempSync, writeFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import assert from "node:assert/strict";

const repo = fileURLToPath(new URL("..", import.meta.url)).replace(/\/$/, "");
const pick = pamD => execFileSync(join(repo, "bin/latticectl"), ["run", "pam", pamD], { encoding: "utf8" }).trim();

const dir = mkdtempSync(join(tmpdir(), "lattice-pam-"));
try {
    // NixOS without a lattice service: no system-auth, so the system login service.
    writeFileSync(join(dir, "login"), "");
    assert.equal(pick(dir), `login ${dir}`);

    // Arch: system-auth is there, so the shipped file that includes it (as before).
    writeFileSync(join(dir, "system-auth"), "");
    assert.equal(pick(dir), `quickshell ${repo}/lock/pam`);

    // A lattice service of the system (NixOS: security.pam.services.lattice = {}) wins.
    writeFileSync(join(dir, "lattice"), "");
    assert.equal(pick(dir), `lattice ${dir}`);
    rmSync(join(dir, "system-auth"));
    assert.equal(pick(dir), `lattice ${dir}`);
} finally {
    rmSync(dir, { recursive: true, force: true });
}
console.log("pam: ok");
