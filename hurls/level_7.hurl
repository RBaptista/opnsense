GET {{url}}/api/core/firmware/status
[BasicAuth]
{{KEY}}:{{SECRET}}
HTTP *

###

GET {{url}}/api/firewall/alias/search_item
[BasicAuth]
{{KEY}}:{{SECRET}}
HTTP 200
[Captures]
uuid: jsonpath "$.rows[?(@.name == 'ADMIN_HOSTS')].uuid"

[Asserts]
jsonpath "$.rows" exists
jsonpath "$.rows[?(@.name == 'ADMIN_HOSTS')]" isObject

###

GET {{url}}/api/firewall/alias/getItem/{{uuid}}
[BasicAuth]
{{KEY}}:{{SECRET}}

###

POST {{url}}/api/firewall/alias/setItem/{{uuid}}
[BasicAuth]
{{KEY}}:{{SECRET}}
{
  "alias": {
    "content": "192.168.1.10\n192.168.1.250\n192.168.1.100"
  }
}
HTTP 200
[Asserts]
jsonpath "$.result" == "saved"

# Apply: push the saved config into pf
POST {{url}}/api/firewall/alias/reconfigure
[BasicAuth]
{{KEY}}:{{SECRET}}
{}
HTTP 200
[Asserts]
jsonpath "$.status" == "ok"
