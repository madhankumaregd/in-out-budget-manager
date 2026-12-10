export const DEFAULT_PRIMARY_ADMIN = "egdmadhankumar@gmail.com";

/**
 * Normalizes and builds an immutable admin configuration snapshot from Firestore data.
 * Only root owners (defaultPrimaryAdmin / primaryAdmin) and entries present in adminEmails are authorized.
 */
export const normalizeAdminConfig = (data) => {
  if (!data || typeof data !== "object") {
    return {
      primaryAdmin: DEFAULT_PRIMARY_ADMIN,
      adminEmails: [DEFAULT_PRIMARY_ADMIN],
    };
  }

  const primary =
    (typeof data.primaryAdmin === "string"
      ? data.primaryAdmin.toLowerCase().trim()
      : "") || DEFAULT_PRIMARY_ADMIN;

  const list = Array.isArray(data.adminEmails)
    ? data.adminEmails
        .map((e) => (typeof e === "string" ? e.toLowerCase().trim() : ""))
        .filter(Boolean)
    : [];

  return {
    primaryAdmin: primary,
    adminEmails: Array.from(
      new Set([DEFAULT_PRIMARY_ADMIN, primary, ...list].filter(Boolean))
    ),
  };
};

/**
 * Returns true strictly when an authenticated, email-verified account matches
 * the root owner (DEFAULT_PRIMARY_ADMIN or primaryAdmin) or an active entry in authorizedAdmins.
 * Revoked users (absent from authorizedAdmins/primaryAdmin) always resolve to false.
 */
export const isVerifiedAdminAccount = ({
  email,
  uid,
  emailVerified,
  primaryAdmin = DEFAULT_PRIMARY_ADMIN,
  authorizedAdmins = [DEFAULT_PRIMARY_ADMIN],
}) => {
  if (!emailVerified) return false;
  const cleanEmail = (email || "").toLowerCase().trim();
  const cleanUid = (uid || "").toLowerCase().trim();
  if (!cleanEmail && !cleanUid) return false;
  if (cleanEmail === DEFAULT_PRIMARY_ADMIN) return true;

  const cleanPrimary = (primaryAdmin || DEFAULT_PRIMARY_ADMIN)
    .toLowerCase()
    .trim();
  if (
    cleanPrimary &&
    (cleanEmail === cleanPrimary || cleanUid === cleanPrimary)
  ) {
    return true;
  }

  return (
    Array.isArray(authorizedAdmins) &&
    authorizedAdmins.some((entry) => {
      const cleanEntry =
        typeof entry === "string" ? entry.toLowerCase().trim() : "";
      if (!cleanEntry) return false;
      return (
        (cleanEmail && cleanEntry === cleanEmail) ||
        (cleanUid && cleanEntry === cleanUid)
      );
    })
  );
};
