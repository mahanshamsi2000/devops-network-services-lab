#!/usr/bin/env bash
#==============================================================================
# dns_analyzer.sh - Query a list of domains and report IPs, TTL, DNS servers
#                   and response time in a table.
#
# Usage:   ./dns_analyzer.sh [domain ...]
#          (default: google.com github.com stackoverflow.com linkedin.com)
# Output:  terminal + dns_analysis_report.txt (next to this script)
# Needs:   bash, dig (package dnsutils), awk, paste
#
# Each domain is queried twice: the first answer is usually the uncached time (not guaranteed: an earlier run may have cached it), the
# second one usually comes from the resolver's cache and is much faster.
#==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPORT="${SCRIPT_DIR}/dns_analysis_report.txt"
LOW_TTL=10

DOMAINS=("$@")
if [[ ${#DOMAINS[@]} -eq 0 ]]; then
  DOMAINS=(google.com github.com stackoverflow.com linkedin.com)
fi

for tool in dig awk paste; do
  command -v "$tool" > /dev/null 2>&1 || { echo "ERROR: required tool '$tool' is missing (apt install dnsutils)." >&2; exit 1; }
done

# One A-record query; prints the dig answer + statistics, or nothing on failure.
query() { dig +noall +answer +stats +time=3 +tries=2 "$1" A 2> /dev/null || true; }

resolvers() {
  if command -v resolvectl > /dev/null 2>&1; then
    resolvectl status 2> /dev/null | awk '/DNS Servers|Current DNS Server/{for(i=1;i<=NF;i++) if ($i ~ /^[0-9a-f.:]+$/ && $i ~ /[.:]/) print $i}' | sort -u | paste -sd' ' -
  else
    awk '/^nameserver/{print $2}' /etc/resolv.conf | paste -sd' ' -
  fi
}

main() {
  echo "DNS analysis report"
  echo "Generated:        $(date '+%F %T')"
  echo "Local resolver:   $(awk '/^nameserver/{print $2}' /etc/resolv.conf | paste -sd' ' -)  (127.0.0.53 = systemd-resolved stub)"
  echo "Upstream servers: $(resolvers)"
  echo

  printf '%-20s %6s %9s %9s %5s  %s\n' DOMAIN TTL "1st(ms)" "2nd(ms)" "#IPs" "IPs (first 3)"
  printf '%-20s %6s %9s %9s %5s  %s\n' -------------------- ------ --------- --------- ----- -------------
  local d r1 r2 ttl t1 t2 n ips srv answered=0 lowttl=0
  local -a ns_lines=()
  for d in "${DOMAINS[@]}"; do
    r1="$(query "$d")"
    r2="$(query "$d")"
    ttl="$(echo "$r1" | awk '$4=="A" && !s {print $2; s=1}')"
    t1="$(echo "$r1" | awk '/Query time/{print $4}')"
    t2="$(echo "$r2" | awk '/Query time/{print $4}')"
    n="$(echo "$r1" | awk '$4=="A"{c++} END{print c+0}')"
    ips="$(echo "$r1" | awk '$4=="A"{a[++k]=$5} END{for(i=1;i<=k&&i<=3;i++) printf "%s%s", a[i], (i<k&&i<3?",":"")}')"
    srv="$(echo "$r1" | awk '/SERVER:/{print $3}')"
    printf '%-20s %6s %9s %9s %5s  %s\n' "$d" "${ttl:--}" "${t1:--}" "${t2:--}" "$n" "${ips:--}"
    if [[ -n "$ttl" ]]; then
      answered=$((answered + 1))
      if (( ttl <= LOW_TTL )); then lowttl=$((lowttl + 1)); fi
    fi
    ns_lines+=("$(printf '%-20s answered by %-18s authoritative NS: %s' "$d" "${srv:--}" "$(dig +short +time=3 +tries=2 NS "$d" 2> /dev/null | head -n 2 | paste -sd, - || true)")")
  done

  echo
  echo "DNS servers involved (resolver that answered / authoritative name servers):"
  printf '  %s\n' "${ns_lines[@]}"

  echo
  echo "Summary: ${answered}/${#DOMAINS[@]} domains resolved."
  if (( answered > 0 && lowttl == answered )); then
    echo "WARNING: every TTL is <= ${LOW_TTL}s. Large sites normally publish TTLs of minutes."
    echo "         The resolver or network on this path is probably rewriting TTLs"
    echo "         (also seen in Q4.1, where AAAA queries on port 53 were filtered)."
  fi
  echo
  echo "How to read this:"
  echo "  TTL      seconds a resolver may cache the answer (counts down on cached answers)."
  echo "  1st/2nd  response time of the first query versus the repeated one; a much lower"
  echo "           second value means the answer came from the resolver's cache."
  echo "  #IPs     several A records = DNS round-robin / load balancing across servers."
  echo "  SERVER   the resolver that answered; NS = servers that own the zone's data."
}

main 2>&1 | tee "$REPORT"
