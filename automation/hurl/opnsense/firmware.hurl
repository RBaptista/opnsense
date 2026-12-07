# Smoke test: the API is reachable and our key works.
# Needs privilege: System: Firmware
GET https://{{host}}/api/core/firmware/status
[Options]
insecure: true              # lab webGUI uses a self-signed cert
[BasicAuth]
{{KEY}}: {{SECRET}}
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.product.product_name" == "OPNsense"
jsonpath "$.product.product_series" exists
duration < 3000             # ms: catches a slow/unhealthy firewall
