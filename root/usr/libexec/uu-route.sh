#!/bin/sh
# uu-route.sh — LuCI-managed UU/OpenClash firewall compatibility helper.
# Lifecycle is owned by /etc/init.d/uuplugin (procd) and the LuCI UCI option
# "openclash_rule". No self-install / autostart / file-copy logic here.
# Commands: sync | cleanup | watch | status
LOG_FILE="/tmp/uu_route.log"
PID_FILE="/tmp/uu_route.pid"
MON_FILE="/tmp/uu_route.mon"
MON_PID_FILE="/tmp/uu_route.mon.pid"
GAME_SHA="/tmp/uu_route_game.sha"
TAG="UU-ROUTE"
OLD_TAGS="UU-FIX|UU-EXPRESS"
GAME_SET="uu_route_game4"
EXCLUDE="{ 10.0.0.0/8, 172.16.0.0/12, 192.168.0.0/16, 198.18.0.0/16, 224.0.0.0/4, 255.255.255.255/32 }"
CLASH_MARK=0x00000162
CLASH_TABLE=354

log() {
    if [ -f "$LOG_FILE" ] && [ "$(wc -c < "$LOG_FILE" 2>/dev/null)" -gt 524288 ]; then
        mv -f "$LOG_FILE" "$LOG_FILE.old" 2>/dev/null
    fi
    echo "$(date '+%F %T') - $*" | tee -a "$LOG_FILE"
}

detect_devices() {
    ip rule 2>/dev/null | sed -n 's/.*from \([0-9.]*\) lookup [0-9][0-9]*.*/\1/p' | sort -u
}

env_kind() {
    if nft list chain inet fw4 mangle_prerouting >/dev/null 2>&1 && \
       nft list chain inet fw4 dstnat 2>/dev/null | grep -q 'openclash'; then
        echo "nft"
    elif iptables -t mangle -L PREROUTING -n >/dev/null 2>&1 && \
         iptables -t nat -L PREROUTING -n 2>/dev/null | grep -q 'openclash'; then
        echo "iptables"
    else
        echo "none"
    fi
}

clash_tun_ok() {
    ip rule 2>/dev/null | grep -qE "fwmark 0x162" && \
    ip route show table $CLASH_TABLE 2>/dev/null | grep -q '^default'
}

# Build a dynamic nft set with destinations routed by UU for accelerated devices
# (from-IP policy tables such as 179: game CIDRs + UU fake-IP pool).
ensure_game_set() {
    local tables prefixes hash t
    tables=$(ip rule 2>/dev/null | sed -n 's/.*from \([0-9.]*\) lookup \([0-9][0-9]*\).*/\2/p' | sort -u | grep -vE '^(0|253|254|255)$')
    [ -n "$tables" ] || return 1
    prefixes=$(
        for t in $tables; do
            ip route show table "$t" 2>/dev/null | awk '$1 ~ /^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+(\/[0-9]+)?$/ {print $1}'
        done | sort -u
    )
    [ -n "$prefixes" ] || return 1
    hash=$(printf '%s\n' "$prefixes" | sha256sum | awk '{print $1}')
    if nft list set inet fw4 "$GAME_SET" >/dev/null 2>&1 && [ -f "$GAME_SHA" ] && [ "$(cat "$GAME_SHA" 2>/dev/null)" = "$hash" ]; then
        return 0
    fi
    if ! nft list set inet fw4 "$GAME_SET" >/dev/null 2>&1; then
        if ! nft add set inet fw4 "$GAME_SET" "{ type ipv4_addr; flags interval; auto-merge; }" 2>/dev/null; then
            nft add set inet fw4 "$GAME_SET" "{ type ipv4_addr; flags interval; }" 2>/dev/null || return 1
        fi
    fi
    {
        echo "flush set inet fw4 $GAME_SET"
        printf '%s\n' "$prefixes" | awk -v s="$GAME_SET" '
            BEGIN { n=0; line="add element inet fw4 " s " { " }
            {
                if (n>0) line=line ", "
                line=line $1; n++
                if (n>=256) { print line " }"; n=0; line="add element inet fw4 " s " { " }
            }
            END { if (n>0) print line " }" }
        '
    } | nft -f - 2>/dev/null || {
        nft delete set inet fw4 "$GAME_SET" 2>/dev/null || true
        return 1
    }
    printf '%s\n' "$hash" > "$GAME_SHA"
    return 0
}

install_one() {
    local ip="$1" tag="$TAG-$ip" kind
    kind=$(env_kind)
    if [ "$kind" = "nft" ]; then
        if ! nft -a list chain inet fw4 mangle_prerouting 2>/dev/null | grep -q "$tag"; then
            nft insert rule inet fw4 mangle_prerouting \
                ip saddr "$ip" ip daddr @"$GAME_SET" udp dport 1025-65535 \
                counter accept comment "$tag" && log "insert mangle(UDP) $tag"
        fi
        if ! nft -a list chain inet fw4 dstnat 2>/dev/null | grep "$tag" | grep -q 'tcp dport 443'; then
            if nft list set inet fw4 "$GAME_SET" >/dev/null 2>&1; then
                if clash_tun_ok; then
                    nft insert rule inet fw4 dstnat \
                        ip saddr "$ip" ip daddr @"$GAME_SET" tcp dport 443 \
                        counter meta mark set $CLASH_MARK accept comment "$tag" && log "insert dstnat(TCP443,mark) $tag"
                else
                    nft insert rule inet fw4 dstnat \
                        ip saddr "$ip" ip daddr @"$GAME_SET" tcp dport 443 \
                        counter accept comment "$tag" && log "insert dstnat(TCP443,plain) $tag"
                fi
            fi
        fi
        if ! nft -a list chain inet fw4 dstnat 2>/dev/null | grep "$tag" | grep -q 'tcp dport 1025-65535'; then
            if clash_tun_ok; then
                nft insert rule inet fw4 dstnat \
                    ip saddr "$ip" ip daddr @"$GAME_SET" tcp dport 1025-65535 \
                    counter meta mark set $CLASH_MARK accept comment "$tag" && \
                    log "insert dstnat(TCP,mark) $tag"
            else
                nft insert rule inet fw4 dstnat \
                    ip saddr "$ip" ip daddr @"$GAME_SET" tcp dport 1025-65535 \
                    counter accept comment "$tag" && log "insert dstnat(TCP,plain) $tag"
            fi
        fi
    elif [ "$kind" = "iptables" ]; then
        iptables -t mangle -C PREROUTING -s "$ip" -p udp --dport 1025:65535 -j ACCEPT \
            -m comment --comment "$tag" 2>/dev/null || \
            iptables -t mangle -I PREROUTING -s "$ip" -p udp --dport 1025:65535 -j ACCEPT \
            -m comment --comment "$tag" && log "insert iptables mangle(UDP) $tag"
        iptables -t nat -C PREROUTING -s "$ip" -p tcp --dport 1025:65535 -j ACCEPT \
            -m comment --comment "$tag" 2>/dev/null || \
            iptables -t nat -I PREROUTING -s "$ip" -p tcp --dport 1025:65535 -j ACCEPT \
            -m comment --comment "$tag" && log "insert iptables nat(TCP) $tag"
    else
        return 1
    fi
}

uninstall_one() {
    local tag="$TAG-$1"
    local h
    for h in $(nft -a list chain inet fw4 mangle_prerouting 2>/dev/null | grep "$tag" | grep -oE 'handle [0-9]+' | awk '{print $2}'); do
        nft delete rule inet fw4 mangle_prerouting handle "$h" 2>/dev/null && log "remove mangle handle=$h ($tag)"
    done
    for h in $(nft -a list chain inet fw4 dstnat 2>/dev/null | grep "$tag" | grep -oE 'handle [0-9]+' | awk '{print $2}'); do
        nft delete rule inet fw4 dstnat handle "$h" 2>/dev/null && log "remove dstnat handle=$h ($tag)"
    done
    local line tbl
    for tbl in mangle nat; do
        iptables -t "$tbl" -S PREROUTING 2>/dev/null | grep -F -- "--comment \"$tag\"" | while IFS= read -r line; do
            line=$(printf '%s' "$line" | sed 's/^-A /-D /')
            eval iptables -t "$tbl" $line 2>/dev/null
        done
    done
}

sync() {
    local devs installed ip tag rules
    devs=$(detect_devices)
    if [ -n "$devs" ]; then
        ensure_game_set >/dev/null 2>&1 || true
    fi
    rules=$({ nft -a list chain inet fw4 mangle_prerouting 2>/dev/null; nft -a list chain inet fw4 dstnat 2>/dev/null; iptables -t mangle -S PREROUTING 2>/dev/null; iptables -t nat -S PREROUTING 2>/dev/null; })
    installed=$(printf '%s\n' "$rules" | grep -oE "$TAG-[0-9.]+" | sort -u)
    for tag in $installed; do
        ip=${tag#"$TAG-"}
        if ! echo "$devs" | grep -qx "$ip"; then
            uninstall_one "$ip"
        fi
    done
    for ip in $devs; do
        install_one "$ip"
    done
}

uninstall_all() {
    local h tag pat
    pat="$TAG|$OLD_TAGS"
    for tag in $( { nft -a list chain inet fw4 mangle_prerouting 2>/dev/null; nft -a list chain inet fw4 dstnat 2>/dev/null; } | grep -oE "($pat)-[0-9.]+" | sort -u); do
        uninstall_one "${tag##*-}"
    done
    for h in $(nft -a list chain inet fw4 mangle_prerouting 2>/dev/null | grep -E "$pat" | grep -oE 'handle [0-9]+' | awk '{print $2}'); do
        nft delete rule inet fw4 mangle_prerouting handle "$h" 2>/dev/null
    done
    for h in $(nft -a list chain inet fw4 dstnat 2>/dev/null | grep -E "$pat" | grep -oE 'handle [0-9]+' | awk '{print $2}'); do
        nft delete rule inet fw4 dstnat handle "$h" 2>/dev/null
    done
    local line tbl
    for tbl in mangle nat; do
        for tag in "$TAG" UU-FIX UU-EXPRESS; do
            iptables -t "$tbl" -S PREROUTING 2>/dev/null | grep -F -- "--comment \"$tag" | while IFS= read -r line; do
                line=$(printf '%s' "$line" | sed 's/^-A /-D /')
                eval iptables -t "$tbl" $line 2>/dev/null
            done
        done
    done
    nft delete set inet fw4 "$GAME_SET" 2>/dev/null || true
    rm -f "$GAME_SHA"
}

status() {
    echo "== 当前加速设备 (ip rule from-IP lookup) =="
    detect_devices | while read -r ip; do
        [ -n "$ip" ] && echo "  $ip"
    done
    echo
    echo "== 已安装的 $TAG 规则 =="
    nft -a list chain inet fw4 mangle_prerouting 2>/dev/null | grep "$TAG" || echo "  (无 mangle 规则)"
    nft -a list chain inet fw4 dstnat 2>/dev/null | grep "$TAG" || echo "  (无 dstnat 规则)"
    echo
    echo "== 注入环境 =="
    echo "  $(env_kind)"
    echo
    echo "== 守护状态 =="
    if [ -f "$PID_FILE" ] && kill -0 "$(cat "$PID_FILE" 2>/dev/null)" 2>/dev/null; then
        echo "  运行中 (PID $(cat "$PID_FILE"))"
    else
        echo "  未运行"
    fi
}

watch() {
    echo $$ > "$PID_FILE"
    WATCH_MON_PID=""
    trap 'kill "$WATCH_MON_PID" 2>/dev/null; rm -f "$MON_PID_FILE" "$PID_FILE"; uninstall_all >/dev/null 2>&1' EXIT
    trap 'exit 0' TERM INT
    sync >/dev/null 2>&1 || true
    if ! ip monitor help 2>&1 | grep -q 'rule'; then
        while true; do
            sync >/dev/null 2>&1 || true
            sleep 2
        done
    fi
    local last_lines elapsed lines
    while true; do
        ip monitor rule > "$MON_FILE" 2>/dev/null &
        WATCH_MON_PID=$!
        echo "$WATCH_MON_PID" > "$MON_PID_FILE"
        last_lines=0
        elapsed=0
        while true; do
            sleep 2
            if ! kill -0 "$WATCH_MON_PID" 2>/dev/null; then
                wait "$WATCH_MON_PID" 2>/dev/null
                sleep 3
                break
            fi
            lines=$(wc -l < "$MON_FILE" 2>/dev/null)
            [ -z "$lines" ] && lines=0
            elapsed=$((elapsed + 2))
            if [ "$lines" != "$last_lines" ]; then
                last_lines=$lines
                sleep 1
                sync >/dev/null 2>&1 || true
                elapsed=0
            elif [ "$elapsed" -ge 30 ]; then
                elapsed=0
                sync >/dev/null 2>&1 || true
            fi
        done
    done
}

case "$1" in
    sync) sync ;;
    cleanup|uninstall) uninstall_all ;;
    status) status ;;
    watch) watch ;;
    *) echo "usage: $0 sync|cleanup|watch|status" >&2; exit 2 ;;
esac
