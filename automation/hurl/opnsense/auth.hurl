# Security checks: auth is enforced and the key is least-privilege.

# 1. Wrong credentials are rejected
GET https://{{host}}/api/core/firmware/status
[Options]
insecure: true
[BasicAuth]
bad: credentials
HTTP 401

# 2. Valid key, but the user has no privilege for this endpoint
#    (only "System: Firmware" was granted). If this ever returns 200,
#    someone widened the key's permissions.
GET https://{{host}}/api/core/system/status
[Options]
insecure: true
[BasicAuth]
{{KEY}}: {{SECRET}}
HTTP 403
