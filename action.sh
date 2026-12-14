#!/system/bin/sh

# ====================================================
# 一加12 CPU 指挥官 - 核心执行脚本 (临时Root适配版)
# ====================================================

MODDIR=${0%/*}
BACKUP_DIR="/data/local/tmp/cpu_commander_backup"
LOG_FILE="/data/local/tmp/cpu_commander.log"
TARGET_FREQ="3300000" # 骁龙8 Gen3 大核物理极值 3.3GHz

# 初始化目录
mkdir -p "$BACKUP_DIR"

# 核心节点（ColorOS 17 真实路径）
MSM_NODE="/sys/kernel/msm_performance/parameters/cpu_max_freq"
GAME_NODE="/proc/game_opt/disable_cpufreq_limit"

# 1. 备份原厂值（仅执行一次）
if [ ! -f "$BACKUP_DIR/msm_bak" ]; then
    cat "$MSM_NODE" > "$BACKUP_DIR/msm_bak" 2>/dev/null
fi

# 2. 提取动作指令
ACTION=$1

log_msg() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1" >> "$LOG_FILE"
}

# 3. 各种模式的预设
if [ "$ACTION" = "set_powersave" ]; then
    log_msg "切换至：省电模式"
    [ -f "$MSM_NODE" ] && echo "1800000" > "$MSM_NODE"
    [ -f "$GAME_NODE" ] && echo "0" > "$GAME_NODE"
    for i in 0 1 2 3 4 5 6 7; do
        echo "schedutil" > /sys/devices/system/cpu/cpu$i/cpufreq/scaling_governor 2>/dev/null
    done

elif [ "$ACTION" = "set_balanced" ]; then
    log_msg "切换至：均衡模式"
    [ -f "$MSM_NODE" ] && echo "2400000" > "$MSM_NODE"
    [ -f "$GAME_NODE" ] && echo "0" > "$GAME_NODE"
    for i in 0 1 2 3 4 5 6 7; do
        echo "walt" > /sys/devices/system/cpu/cpu$i/cpufreq/scaling_governor 2>/dev/null
    done

elif [ "$ACTION" = "set_gaming" ] || [ "$ACTION" = "set_benchmark" ]; then
    log_msg "切换至：电竞/跑分模式"
    # 解锁限制
    chmod 0664 "$MSM_NODE" 2>/dev/null
    chmod 0664 "$GAME_NODE" 2>/dev/null
    
    [ -f "$MSM_NODE" ] && echo "$TARGET_FREQ" > "$MSM_NODE"
    [ -f "$GAME_NODE" ] && echo "1" > "$GAME_NODE"
    
    for i in 0 1 2 3 4 5 6 7; do
        echo "performance" > /sys/devices/system/cpu/cpu$i/cpufreq/scaling_governor 2>/dev/null
    done

    # 启动智能温控守护进程
    kill $(pgrep -f "cpu_commander_thermal") 2>/dev/null
    (
        while true; do
            # 寻找机身温度节点
            TEMP=45000
            for zone in /sys/class/thermal/thermal_zone*; do
                TYPE=$(cat $zone/type 2>/dev/null)
                if [[ "$TYPE" == *"skin-msm-therm"* ]] || [[ "$TYPE" == *"cpu-0-0-usr"* ]]; then
                    TEMP=$(cat $zone/temp 2>/dev/null)
                    break
                fi
            done

            if [ "$TEMP" -gt 48000 ]; then
                # 超过48度，立刻降频保护
                [ -f "$MSM_NODE" ] && echo "2200000" > "$MSM_NODE"
            elif [ "$TEMP" -lt 44000 ]; then
                # 降到44度以下，恢复满血
                [ -f "$MSM_NODE" ] && echo "$TARGET_FREQ" > "$MSM_NODE"
            fi
            sleep 5
        done
    ) &> /dev/null &

elif [ "$ACTION" = "restore" ]; then
    log_msg "恢复系统默认"
    kill $(pgrep -f "cpu_commander_thermal") 2>/dev/null
    if [ -f "$BACKUP_DIR/msm_bak" ]; then
        cat "$BACKUP_DIR/msm_bak" > "$MSM_NODE" 2>/dev/null
    fi
    [ -f "$GAME_NODE" ] && echo "0" > "$GAME_NODE"
    for i in 0 1 2 3 4 5 6 7; do
        echo "walt" > /sys/devices/system/cpu/cpu$i/cpufreq/scaling_governor 2>/dev/null
    done
fi

exit 0
