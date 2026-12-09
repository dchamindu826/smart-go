// Display labels and colour classes for enum values.
export const ROLE_LABEL = {
  SYSTEM_ADMIN: 'System admin',
  ADMIN: 'Admin',
  DRIVER: 'Driver',
  CONDUCTOR: 'Conductor',
} as const;

export const OPERATOR_LABEL = { CTB: 'CTB', PRIVATE: 'Private' } as const;

export const CLASS_LABEL = { NORMAL: 'Normal', SEMI_LUXURY: 'Semi-luxury', AC: 'AC' } as const;

export const STATUS_LABEL = { ACTIVE: 'Active', MAINTENANCE: 'Maintenance', INACTIVE: 'Inactive' } as const;

export const OPERATOR_TONE = { CTB: 'red', PRIVATE: 'blue' } as const;
export const CLASS_TONE = { NORMAL: 'gray', SEMI_LUXURY: 'violet', AC: 'cyan' } as const;
export const STATUS_TONE = { ACTIVE: 'green', MAINTENANCE: 'amber', INACTIVE: 'gray' } as const;
export const ROLE_TONE = { SYSTEM_ADMIN: 'violet', ADMIN: 'blue', DRIVER: 'amber', CONDUCTOR: 'green' } as const;

export const PROVINCES = [
  'Western', 'Central', 'Southern', 'Northern', 'Eastern',
  'North Western', 'North Central', 'Uva', 'Sabaragamuwa',
] as const;
