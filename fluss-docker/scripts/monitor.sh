#!/bin/bash
# =====================================================
# 系统监控脚本
# 功能：实时监控 Fluss + Doris + Hive 架构状态
# 版本：v1.0
# 创建时间：2024-01-15
# =====================================================

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# 监控间隔（秒）
MONITOR_INTERVAL=5

# 日志函数
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 清屏函数
clear_screen() {
    clear
    echo -e "${CYAN}======================================${NC}"
    echo -e "${CYAN}  Fluss + Doris + Hive 架构监控${NC}"
    echo -e "${CYAN}  更新时间: $(date)${NC}"
    echo -e "${CYAN}======================================${NC}"
    echo ""
}

# 获取容器状态
get_container_status() {
    local service_name="$1"
    local status=$(docker-compose ps -q "$service_name" 2>/dev/null | xargs docker inspect --format='{{.State.Status}}' 2>/dev/null || echo "not_found")
    
    case $status in
        "running")
            echo -e "${GREEN}●${NC} 运行中"
            ;;
        "exited")
            echo -e "${RED}●${NC} 已停止"
            ;;
        "restarting")
            echo -e "${YELLOW}●${NC} 重启中"
            ;;
        "not_found")
            echo -e "${RED}●${NC} 未找到"
            ;;
        *)
            echo -e "${YELLOW}●${NC} $status"
            ;;
    esac
}

# 获取容器资源使用情况
get_container_resources() {
    local service_name="$1"
    local container_id=$(docker-compose ps -q "$service_name" 2>/dev/null)
    
    if [ -n "$container_id" ]; then
        local stats=$(docker stats --no-stream --format "table {{.CPUPerc}}\t{{.MemUsage}}" "$container_id" 2>/dev/null | tail -n 1)
        if [ -n "$stats" ]; then
            echo "$stats"
        else
            echo "N/A\tN/A"
        fi
    else
        echo "N/A\tN/A"
    fi
}

# 检查端口连通性
check_port_connectivity() {
    local host="$1"
    local port="$2"
    
    if nc -z "$host" "$port" 2>/dev/null; then
        echo -e "${GREEN}✓${NC}"
    else
        echo -e "${RED}✗${NC}"
    fi
}

# 检查 HTTP 服务
check_http_service() {
    local url="$1"
    
    if curl -s "$url" &> /dev/null; then
        echo -e "${GREEN}✓${NC}"
    else
        echo -e "${RED}✗${NC}"
    fi
}

# 获取 Flink 作业状态
get_flink_jobs() {
    local jobs=$(curl -s http://localhost:8081/jobs 2>/dev/null | jq -r '.jobs[] | "\(.name): \(.state)"' 2>/dev/null || echo "无法获取")
    if [ "$jobs" = "无法获取" ] || [ -z "$jobs" ]; then
        echo "暂无作业"
    else
        echo "$jobs"
    fi
}

# 获取 Doris 集群状态
get_doris_cluster_status() {
    local fe_status=$(curl -s http://localhost:8030/api/show_proc?path=/frontends 2>/dev/null | grep -o '"Alive"' | wc -l || echo "0")
    local be_status=$(curl -s http://localhost:8030/api/show_proc?path=/backends 2>/dev/null | grep -o '"Alive"' | wc -l || echo "0")
    
    echo "FE: $fe_status 活跃, BE: $be_status 活跃"
}

# 显示服务状态
show_service_status() {
    echo -e "${PURPLE}=== 服务状态 ===${NC}"
    printf "%-20s %-12s %-15s %-15s %-8s\n" "服务名称" "状态" "CPU使用率" "内存使用" "连通性"
    echo "────────────────────────────────────────────────────────────────────"
    
    # 基础服务
    local services=("zookeeper" "mysql-hive-metastore" "postgres-sgcc-source" "postgres-sgcc-sink" "hive-metastore")
    local ports=("2181" "3306" "5432" "5433" "9083")
    
    for i in "${!services[@]}"; do
        local service="${services[$i]}"
        local port="${ports[$i]}"
        local status=$(get_container_status "$service")
        local resources=$(get_container_resources "$service")
        local cpu=$(echo "$resources" | cut -f1)
        local mem=$(echo "$resources" | cut -f2)
        local connectivity=$(check_port_connectivity "localhost" "$port")
        
        printf "%-20s %-12s %-15s %-15s %-8s\n" "$service" "$status" "$cpu" "$mem" "$connectivity"
    done
    
    # Doris 服务
    local doris_services=("doris-fe" "doris-be-1" "doris-be-2")
    local doris_ports=("8030" "8040" "8041")
    
    for i in "${!doris_services[@]}"; do
        local service="${doris_services[$i]}"
        local port="${doris_ports[$i]}"
        local status=$(get_container_status "$service")
        local resources=$(get_container_resources "$service")
        local cpu=$(echo "$resources" | cut -f1)
        local mem=$(echo "$resources" | cut -f2)
        local connectivity=$(check_port_connectivity "localhost" "$port")
        
        printf "%-20s %-12s %-15s %-15s %-8s\n" "$service" "$status" "$cpu" "$mem" "$connectivity"
    done
    
    # Fluss 服务
    local fluss_services=("coordinator-server" "tablet-server")
    local fluss_ports=("9123" "9124")
    
    for i in "${!fluss_services[@]}"; do
        local service="${fluss_services[$i]}"
        local port="${fluss_ports[$i]}"
        local status=$(get_container_status "$service")
        local resources=$(get_container_resources "$service")
        local cpu=$(echo "$resources" | cut -f1)
        local mem=$(echo "$resources" | cut -f2)
        local connectivity=$(check_port_connectivity "localhost" "$port")
        
        printf "%-20s %-12s %-15s %-15s %-8s\n" "$service" "$status" "$cpu" "$mem" "$connectivity"
    done
    
    # Flink 服务
    local flink_services=("jobmanager" "taskmanager-1" "taskmanager-2")
    local flink_ports=("8081" "8082" "8083")
    
    for i in "${!flink_services[@]}"; do
        local service="${flink_services[$i]}"
        local port="${flink_ports[$i]}"
        local status=$(get_container_status "$service")
        local resources=$(get_container_resources "$service")
        local cpu=$(echo "$resources" | cut -f1)
        local mem=$(echo "$resources" | cut -f2)
        local connectivity=$(check_port_connectivity "localhost" "$port")
        
        printf "%-20s %-12s %-15s %-15s %-8s\n" "$service" "$status" "$cpu" "$mem" "$connectivity"
    done
    
    # 其他服务
    local other_services=("grafana" "sql-client")
    local other_ports=("3000" "")
    
    for i in "${!other_services[@]}"; do
        local service="${other_services[$i]}"
        local port="${other_ports[$i]}"
        local status=$(get_container_status "$service")
        local resources=$(get_container_resources "$service")
        local cpu=$(echo "$resources" | cut -f1)
        local mem=$(echo "$resources" | cut -f2)
        local connectivity="N/A"
        if [ -n "$port" ]; then
            connectivity=$(check_port_connectivity "localhost" "$port")
        fi
        
        printf "%-20s %-12s %-15s %-15s %-8s\n" "$service" "$status" "$cpu" "$mem" "$connectivity"
    done
    
    echo ""
}

# 显示集群状态
show_cluster_status() {
    echo -e "${PURPLE}=== 集群状态 ===${NC}"
    
    # Doris 集群状态
    echo -e "${BLUE}Doris 集群:${NC} $(get_doris_cluster_status)"
    
    # Flink 集群状态
    local flink_overview=$(curl -s http://localhost:8081/overview 2>/dev/null | jq -r '"TaskManagers: \(.taskmanagers), Slots: \(."slots-total"), Available: \(."slots-available")"' 2>/dev/null || echo "无法获取")
    echo -e "${BLUE}Flink 集群:${NC} $flink_overview"
    
    echo ""
}

# 显示作业状态
show_job_status() {
    echo -e "${PURPLE}=== 作业状态 ===${NC}"
    
    # Flink 作业
    echo -e "${BLUE}Flink 作业:${NC}"
    local jobs=$(get_flink_jobs)
    if [ "$jobs" = "暂无作业" ]; then
        echo "  暂无运行中的作业"
    else
        echo "$jobs" | while read -r line; do
            echo "  $line"
        done
    fi
    
    echo ""
}

# 显示 Web UI 访问地址
show_web_ui_status() {
    echo -e "${PURPLE}=== Web UI 状态 ===${NC}"
    printf "%-25s %-20s %-8s\n" "服务" "访问地址" "状态"
    echo "─────────────────────────────────────────────────────"
    
    local uis=(
        "Flink Web UI:http://localhost:8081"
        "Doris FE Web UI:http://localhost:8030"
        "Grafana:http://localhost:3000"
    )
    
    for ui in "${uis[@]}"; do
        local name=$(echo "$ui" | cut -d: -f1)
        local url=$(echo "$ui" | cut -d: -f2-)
        local status=$(check_http_service "$url")
        
        printf "%-25s %-20s %-8s\n" "$name" "$url" "$status"
    done
    
    echo ""
}

# 显示系统资源使用情况
show_system_resources() {
    echo -e "${PURPLE}=== 系统资源 ===${NC}"
    
    # Docker 系统信息
    local docker_info=$(docker system df --format "table {{.Type}}\t{{.Total}}\t{{.Active}}\t{{.Size}}" 2>/dev/null | tail -n +2)
    echo -e "${BLUE}Docker 资源使用:${NC}"
    echo "$docker_info"
    
    echo ""
    
    # 磁盘使用情况
    echo -e "${BLUE}磁盘使用情况:${NC}"
    df -h | grep -E '(Filesystem|/dev/)' | head -5
    
    echo ""
}

# 显示日志摘要
show_log_summary() {
    echo -e "${PURPLE}=== 最近日志 (错误/警告) ===${NC}"
    
    local services=("doris-fe" "doris-be-1" "jobmanager" "taskmanager-1")
    
    for service in "${services[@]}"; do
        echo -e "${BLUE}$service:${NC}"
        local logs=$(docker-compose logs --tail=3 "$service" 2>/dev/null | grep -i -E '(error|warn|exception|fail)' | tail -2 || echo "  无错误日志")
        if [ "$logs" = "  无错误日志" ]; then
            echo "$logs"
        else
            echo "$logs" | sed 's/^/  /'
        fi
        echo ""
    done
}

# 实时监控模式
real_time_monitor() {
    log_info "启动实时监控模式 (按 Ctrl+C 退出)"
    echo "监控间隔: ${MONITOR_INTERVAL}秒"
    echo ""
    
    while true; do
        clear_screen
        show_service_status
        show_cluster_status
        show_job_status
        show_web_ui_status
        
        echo -e "${CYAN}按 Ctrl+C 退出监控${NC}"
        sleep $MONITOR_INTERVAL
    done
}

# 一次性状态检查
once_status_check() {
    clear_screen
    show_service_status
    show_cluster_status
    show_job_status
    show_web_ui_status
    show_system_resources
    show_log_summary
}

# 显示帮助信息
show_help() {
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  -r, --real-time    实时监控模式 (默认)"
    echo "  -o, --once         一次性状态检查"
    echo "  -i, --interval N   设置监控间隔 (秒，默认5)"
    echo "  -h, --help         显示帮助信息"
    echo ""
    echo "示例:"
    echo "  $0                 # 启动实时监控"
    echo "  $0 --once         # 执行一次状态检查"
    echo "  $0 -i 10          # 10秒间隔的实时监控"
}

# 主函数
main() {
    local mode="real-time"
    
    # 解析参数
    while [[ $# -gt 0 ]]; do
        case $1 in
            -r|--real-time)
                mode="real-time"
                shift
                ;;
            -o|--once)
                mode="once"
                shift
                ;;
            -i|--interval)
                MONITOR_INTERVAL="$2"
                shift 2
                ;;
            -h|--help)
                show_help
                exit 0
                ;;
            *)
                log_error "未知参数: $1"
                show_help
                exit 1
                ;;
        esac
    done
    
    # 检查是否在正确的目录
    if [ ! -f "docker-compose.yml" ]; then
        log_error "请在包含 docker-compose.yml 的目录中运行此脚本"
        exit 1
    fi
    
    # 检查依赖
    if ! command -v jq &> /dev/null; then
        log_warning "jq 未安装，某些功能可能无法正常工作"
    fi
    
    if ! command -v nc &> /dev/null; then
        log_warning "nc (netcat) 未安装，端口检查功能可能无法正常工作"
    fi
    
    # 执行监控
    case $mode in
        "real-time")
            real_time_monitor
            ;;
        "once")
            once_status_check
            ;;
    esac
}

# 捕获中断信号
trap 'echo ""; log_info "监控已停止"; exit 0' INT TERM

# 执行主函数
main "$@"