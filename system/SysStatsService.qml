pragma Singleton

// SysStatsService.qml
// CPU clock, memory and swap use for the minimal bar. Polls only while a
// widget is showing it.

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    // Number of widgets currently on screen. The poller runs while it is > 0.
    property int users: 0

    property int cpuMhz: 0
    property int memPercent: 0
    property int swapPercent: 0

    Process {
        running: root.users > 0
        command: ["sh", "-c", `
while true; do
  f=$(cat /sys/devices/system/cpu/cpu[0-9]*/cpufreq/scaling_cur_freq 2>/dev/null | awk '{s+=$1; n++} END {printf "%d", n ? s/n/1000 : 0}')
  m=$(awk '/^MemTotal:/ {t=$2} /^MemAvailable:/ {a=$2} /^SwapTotal:/ {st=$2} /^SwapFree:/ {sf=$2} END {printf "%d %d", t ? 100-100*a/t : 0, st ? 100-100*sf/st : 0}' /proc/meminfo)
  echo "$f $m" || exit 0
  sleep 3
done
`]
        stdout: SplitParser {
            splitMarker: "\n"
            onRead: line => {
                const parts = line.trim().split(/\s+/);
                if (parts.length < 3) return;
                root.cpuMhz = parseInt(parts[0]) || 0;
                root.memPercent = parseInt(parts[1]) || 0;
                root.swapPercent = parseInt(parts[2]) || 0;
            }
        }
    }
}
