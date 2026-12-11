export const ALL_PERMISSIONS: readonly string[] = [
  'config:read',
  'config:write',
  'messages:read',
  'messages:write',
  'audit:read',
];

export function hasPermission(permissions: readonly string[], needed: string): boolean {
  return permissions.includes(needed);
}
