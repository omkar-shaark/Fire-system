/**
 * Verifies a user ID and password against wherever identities live.
 *
 * This is the seam for a future move to Firebase or the BMS identity service:
 * sessions, memberships and guards only depend on the internal user id
 * returned here. See docs/ARCHITECTURE.md, "Identity provider".
 */
export abstract class AuthProvider {
  abstract readonly name: string;
  /** Returns the internal User.id, or null for any kind of failed login. */
  abstract verify(userId: string, password: string): Promise<string | null>;
}
