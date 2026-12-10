import test from "node:test";
import assert from "node:assert/strict";
import {
  DEFAULT_PRIMARY_ADMIN,
  isVerifiedAdminAccount,
  normalizeAdminConfig,
} from "./adminAuth.js";

test("normalizeAdminConfig always preserves root owner and strips blank entries", () => {
  const cfg = normalizeAdminConfig({
    primaryAdmin: " NewRoot@Example.com ",
    adminEmails: ["Staff@Example.com", "", "   ", null],
  });

  assert.equal(cfg.primaryAdmin, "newroot@example.com");
  assert.ok(cfg.adminEmails.includes(DEFAULT_PRIMARY_ADMIN));
  assert.ok(cfg.adminEmails.includes("newroot@example.com"));
  assert.ok(cfg.adminEmails.includes("staff@example.com"));
  assert.equal(cfg.adminEmails.includes(""), false);
});

test("root owners always retain verified admin access", () => {
  assert.equal(
    isVerifiedAdminAccount({
      email: "EGDMADHANKUMAR@GMAIL.COM",
      uid: "root-uid",
      emailVerified: true,
      primaryAdmin: "other-root@example.com",
      authorizedAdmins: ["other-root@example.com"],
    }),
    true
  );

  assert.equal(
    isVerifiedAdminAccount({
      email: "Owner2@Example.com",
      uid: "owner-2-uid",
      emailVerified: true,
      primaryAdmin: "owner2@example.com",
      authorizedAdmins: [DEFAULT_PRIMARY_ADMIN],
    }),
    true
  );
});

test("granted email/UID passes and immediately returns false when revoked", () => {
  const activeAdmins = [
    DEFAULT_PRIMARY_ADMIN,
    "delegated@example.com",
    "uid-granted-77",
  ];

  assert.equal(
    isVerifiedAdminAccount({
      email: "Delegated@Example.com",
      uid: "uid-user-1",
      emailVerified: true,
      authorizedAdmins: activeAdmins,
    }),
    true
  );

  assert.equal(
    isVerifiedAdminAccount({
      email: "ordinary@example.com",
      uid: "UID-GRANTED-77",
      emailVerified: true,
      authorizedAdmins: activeAdmins,
    }),
    true
  );

  const revokedAdmins = [DEFAULT_PRIMARY_ADMIN];
  assert.equal(
    isVerifiedAdminAccount({
      email: "delegated@example.com",
      uid: "uid-user-1",
      emailVerified: true,
      authorizedAdmins: revokedAdmins,
    }),
    false
  );
  assert.equal(
    isVerifiedAdminAccount({
      email: "ordinary@example.com",
      uid: "uid-granted-77",
      emailVerified: true,
      authorizedAdmins: revokedAdmins,
    }),
    false
  );
});

test("general users, unverified accounts, and empty inputs are always denied", () => {
  assert.equal(
    isVerifiedAdminAccount({
      email: "general@example.com",
      uid: "uid-general",
      emailVerified: true,
      authorizedAdmins: [DEFAULT_PRIMARY_ADMIN, ""],
    }),
    false
  );

  assert.equal(
    isVerifiedAdminAccount({
      email: DEFAULT_PRIMARY_ADMIN,
      uid: "root-uid",
      emailVerified: false,
      authorizedAdmins: [DEFAULT_PRIMARY_ADMIN],
    }),
    false
  );

  assert.equal(
    isVerifiedAdminAccount({
      email: "",
      uid: "",
      emailVerified: true,
      primaryAdmin: "",
      authorizedAdmins: ["", DEFAULT_PRIMARY_ADMIN],
    }),
    false
  );
});
