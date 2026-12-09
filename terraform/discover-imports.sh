#!/usr/bin/env bash
# Usage: ./discover-imports.sh <compartment-ocid> > imports.tf
set -euo pipefail
C="$1"
live='select((."lifecycle-state" // "") | test("TERMINAT|DELET") | not)'
emit() {  # $1 = terraform resource type; stdin = JSON lines {"n":name,"id":ocid}
  jq -r --arg t "$1" '"import {\n  to = \($t).r_\(.n | ascii_downcase | gsub("[^a-z0-9]";"_"))_\(.id[-6:])\n  id = \"\(.id)\"\n}\n"'
}
oci network vcn list -c "$C" --all | jq -c ".data[]? | $live | {n:.\"display-name\",id:.id}" | emit oci_core_vcn
for V in $(oci network vcn list -c "$C" --all | jq -r ".data[]? | $live | .id"); do
  for pair in "subnet:oci_core_subnet" "internet-gateway:oci_core_internet_gateway" \
              "nat-gateway:oci_core_nat_gateway" "service-gateway:oci_core_service_gateway" \
              "route-table:oci_core_route_table" "security-list:oci_core_security_list"; do
    cli="${pair%%:*}"; tf="${pair##*:}"
    oci network "$cli" list -c "$C" --vcn-id "$V" --all | jq -c ".data[]? | $live | {n:.\"display-name\",id:.id}" | emit "$tf"
  done
done
oci ce cluster list   -c "$C" --all | jq -c ".data[]? | $live | {n:.name,id:.id}" | emit oci_containerengine_cluster
oci ce node-pool list -c "$C" --all | jq -c ".data[]? | $live | {n:.name,id:.id}" | emit oci_containerengine_node_pool
