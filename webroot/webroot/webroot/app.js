// 1. 初始化 8 根核心频率柱状图
const barChart = document.getElementById('bar-chart');
for (let i = 0; i < 8; i++) {
    barChart.innerHTML += `
        <div class="bar-wrapper">
            <div class="bar" id="bar-${i}" style="height: 4px;"></div>
            <div class="bar-label">${i}</div>
        </div>
    `;
}

// 2. 封装 KernelSU 执行命令的接口
function execShell(cmd) {
    if (typeof ksu !== 'undefined' && ksu.exec) {
        return ksu.exec(cmd);
    } else {
        // 兼容某些特殊环境
        return "0"; 
    }
}

// 3. 核心：实时读取频率和温度
function updateTelemetry() {
    // 读取温度 (自动遍历寻找合适的 thermal_zone)
    let tempCmd = "for z in /sys/class/thermal/thermal_zone*; do if grep -q -E 'skin|cpu' $z/type 2>/dev/null; then cat $z/temp; break; fi; done";
    let tempRes = execShell(tempCmd);
    
    if (tempRes && !isNaN(parseInt(tempRes))) {
        // 温度单位通常是千分之一度，需要除以 1000
        let tempC = (parseInt(tempRes) / 1000).toFixed(1);
        document.getElementById('current-temp').innerText = tempC;
    } else {
        document.getElementById('current-temp').innerText = "--";
    }

    // 读取 8 个核心的当前频率
    for (let i = 0; i < 8; i++) {
        let freqRes = execShell(`cat /sys/devices/system/cpu/cpu${i}/cpufreq/scaling_cur_freq 2>/dev/null`);
        let bar = document.getElementById(`bar-${i}`);
        
        if (freqRes && !isNaN(parseInt(freqRes))) {
            let ghz = parseInt(freqRes) / 1000000;
            // 最大按 3.3GHz 计算，高度最高 100%
            let heightPercent = Math.min((ghz / 3.3) * 100, 100);
            bar.style.height = `${heightPercent}%`;
            
            // 当频率超过 2.5GHz 时，高亮颜色变橙色，表示火力全开
            if (ghz > 2.5) {
                bar.style.background = "linear-gradient(to top, #FFB74D, #FF9800)";
            } else {
                bar.style.background = ""; // 恢复默认紫色
            }
        } else {
            bar.style.height = "4px"; // 读取失败时柱子缩到底部
        }
    }
}

// 页面加载后半秒开始刷新，之后每 2 秒刷新一次
setTimeout(updateTelemetry, 500); 
setInterval(updateTelemetry, 2000);

// 4. 切换性能模式
function applyProfile(mode, btnElement) {
    // 更新界面按钮的亮起状态
    document.querySelectorAll('.preset-btn').forEach(b => b.classList.remove('active'));
    btnElement.classList.add('active');

    // 调用我们之前写好的 action.sh 脚本
    let cmd = `sh /data/adb/modules/cpu_commander_op12/action.sh set_${mode}`;
    execShell(cmd);
}

// 5. 恢复系统默认配置
function confirmRestore() {
    // 二次确认，防止误触
    if (confirm("⚠️ 确定要恢复系统默认频率配置吗？\n这将停止温控并解除所有解锁。")) {
        execShell("sh /data/adb/modules/cpu_commander_op12/action.sh restore");
        
        // 界面恢复成“均衡”亮起
        document.querySelectorAll('.preset-btn').forEach(b => b.classList.remove('active'));
        document.querySelectorAll('.preset-btn')[1].classList.add('active');
        
        alert("已恢复系统默认。");
    }
}
