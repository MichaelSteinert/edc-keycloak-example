#!/bin/sh

EDC_BASE_URL="${EDC_BASE_URL:-http://localhost:8081}"

# Function to create an asset
create_asset() {
    id=$1
    name=$2
    base_url=$3
    description=$4

    response=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$EDC_BASE_URL/management/v3/assets" \
        -H "Content-Type: application/json" \
        -d '{
      "@id": "'"$id"'",
      "properties": {
        "contenttype": "application/json",
        "name": "'"$name"'",
        "description": "'"$description"'"
      },
      "privateProperties": {
        "https://w3id.org/edc/v0.0.1/ns/tenantId": "default"
      },
      "dataAddress": {
        "type": "HttpData",
        "proxyPath": "false",
        "proxyQueryParams": "true",
        "proxyBody": "false",
        "proxyMethod": "false",
        "baseUrl": "'"$base_url"'"
      },
      "@context": {
        "@vocab": "https://w3id.org/edc/v0.0.1/ns/"
      }
    }')

    if [ "$response" -ne 200 ]; then
        echo "Failed to create asset: HTTP $response"
        return 1
    fi
    echo "Asset created successfully."
}

# Function to create a policy
create_policy() {
    id=$1
    name=$2
    role=$3
    region=$4
    response=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$EDC_BASE_URL/management/v3/policydefinitions" \
        -H "Content-Type: application/json" \
        -d '{
      "@id": "'"$id"'",
      "privateProperties": {
        "name": "'"$name"'",
        "https://w3id.org/edc/v0.0.1/ns/tenantId": "default"
      },
      "policy": {
        "@type": "odrl:Set",
        "odrl:permission": [
            {
                "odrl:action": {
                    "@id": "odrl:use"
                },
                "odrl:constraint": [
                    {
                        "@type": "AtomicConstraint",
                        "odrl:leftOperand": {
                            "@id": "edc:role"
                        },
                        "odrl:operator": {
                            "@id": "odrl:eq"
                        },
                        "odrl:rightOperand": "'"$role"'"
                    },
                    {
                        "@type": "AtomicConstraint",
                        "odrl:leftOperand": {
                            "@id": "edc:region"
                        },
                        "odrl:operator": {
                            "@id": "odrl:eq"
                        },
                        "odrl:rightOperand": "'"$region"'"
                    }
                ]
            }
        ]
    },
      "@context": {
        "@vocab": "https://w3id.org/edc/v0.0.1/ns/",
        "edc": "https://w3id.org/edc/v0.0.1/ns/",
        "odrl": "http://www.w3.org/ns/odrl/2/"
      }
    }')

    if [ "$response" -ne 200 ]; then
        echo "Failed to create policy: HTTP $response"
        return 1
    fi
    echo "Policy created successfully."
}

# Function to create a contract definition
create_contract_definition() {
    id=$1
    accessPolicyId=$2
    contractPolicyId=$3
    assetId=$4
    name=$5

    response=$(curl -s -o /dev/null -w "%{http_code}" -X POST "$EDC_BASE_URL/management/v3/contractdefinitions" \
        -H "Content-Type: application/json" \
        -d '{
      "@id": "'"$id"'",
      "privateProperties": {
        "name": "'"$name"'",
        "https://w3id.org/edc/v0.0.1/ns/tenantId": "default"
      },
      "accessPolicyId":  "'"$accessPolicyId"'",
      "contractPolicyId":  "'"$contractPolicyId"'",
      "@context": {
        "@vocab": "https://w3id.org/edc/v0.0.1/ns/"
      },
       "assetsSelector": [{
          "@type": "CriterionDto",
          "operandLeft": "https://w3id.org/edc/v0.0.1/ns/id",
          "operator": "=",
          "operandRight": "'"$assetId"'"
        }]
    }')

    if [ "$response" -ne 200 ]; then
        echo "Failed to create contract definition: HTTP $response"
        return 1
    fi
    echo "Contract definition created successfully."
}

ASSET_ID="asset-1"
ASSET_NAME="Generic API Asset"
ASSET_URL="https://jsonplaceholder.typicode.com/todos/1"
ASSET_DESCRIPTION="A sample JSON API asset requiring role and region claims."

POLICY_ID="policy-1"
POLICY_NAME="Partner EU Policy"
ROLE="partner"
REGION="EU"

CONTRACT_DEFINITION_ID="contract-def-1"
CONTRACT_NAME="Generic Contract for EU Partners"

echo "Creating Asset..."
create_asset "$ASSET_ID" "$ASSET_NAME" "$ASSET_URL" "$ASSET_DESCRIPTION"

echo "Creating Policy..."
create_policy "$POLICY_ID" "$POLICY_NAME" "$ROLE" "$REGION"

echo "Creating Contract Definition..."
create_contract_definition "$CONTRACT_DEFINITION_ID" "$POLICY_ID" "$POLICY_ID" "$ASSET_ID" "$CONTRACT_NAME"
