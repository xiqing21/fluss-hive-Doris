#!/bin/bash

# 国网电力监控系统 - Fluss 架构改进版停止脚本
# 优雅地停止所有服务

set -e

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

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

# 停止服务函数
stop_services() {
    log_info "正在停止国网电力监控系统..."
    
    # 检查 docker-compose 文件是否存在
    if [ ! -f "docker-compose-improved.yml" ]; then
        log_error "docker-compose-improved.yml 文件不存在"
        exit 1
    fi
    
    # 显示当前运行的容器
    log_info "当前运行的容器："
    docker-compose -f docker-compose-improved.yml ps
    echo ""
    
    # 优雅停止服务（按依赖关系逆序）
    log_info "停止应用服务..."
    docker-compose -f docker-compose-improved.yml stop sql-client grafana prometheus 2>/dev/null || true
    
    log_info "停止 Flink 集群..."
    docker-compose -f docker-compose-improved.yml stop taskmanager-1 taskmanager-2 jobmanager 2>/dev/null || true
    
    log_info "停止 Hive Metastore..."
    docker-compose -f docker-compose-improved.yml stop hive-metastore 2>/dev/null || true
    
    log_info "停止 Doris 集群..."
    docker-compose -f docker-compose-improved.yml stop doris-be doris-fe 2>/dev/null || true
    
    log_info "停止数据库服务..."
    docker-compose -f docker-compose-improved.yml stop hive-metastore-db postgres-sgcc-source 2>/dev/null || true
    
    log_info "停止基础设施服务..."
    docker-compose -f docker-compose-improved.yml stop zookeeper 2>/dev/null || true
    
    # 停止所有剩余容器
    log_info "停止所有剩余容器..."
    docker-compose -f docker-compose-improved.yml down --remove-orphans
    
    log_success "所有服务已停止"
}

# 清理资源函数
cleanup_resources() {
    local cleanup_data="$1"
    
    if [ "$cleanup_data" = "--cleanup-data" ] || [ "$cleanup_data" = "-c" ]; then
        log_warning "清理数据目录..."
        read -p "确定要删除所有数据吗？这将删除所有持久化数据 (y/N): " -n 1 -r
        echo ""
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            log_info "删除数据目录..."
            rm -rf data/ 2>/dev/null || true
            log_success "数据目录已清理"
        else
            log_info "跳过数据清理"
        fi
    fi
    
    # 清理未使用的 Docker 资源
    log_info "清理未使用的 Docker 资源..."
    docker system prune -f 2>/dev/null || true
    
    # 清理未使用的网络
    docker network prune -f 2>/dev/null || true
    
    log_success "资源清理完成"
}

# 显示停止后的状态
show_status() {
    log_info "检查容器状态..."
    
    # 检查是否还有相关容器在运行
    running_containers=$(docker ps --filter "name=fluss-docker" --format "table {{.Names}}\t{{.Status}}" 2>/dev/null || true)
    
    if [ -z "$running_containers" ] || [ "$running_containers" = "NAMES\tSTATUS" ]; then
        log_success "所有容器已成功停止"
    else
        log_warning "以下容器仍在运行："
        echo "$running_containers"
    fi
    
    echo ""
    log_info "如需重新启动系统，请运行: ./start-improved-system.sh"
}

# 显示帮助信息
show_help() {
    echo "国网电力监控系统 - Fluss 架构改进版停止脚本"
    echo ""
    echo "用法: $0 [选项]"
    echo ""
    echo "选项:"
    echo "  -h, --help          显示此帮助信息"
    echo "  -c, --cleanup-data  停止服务后清理所有数据目录"
    echo "  -f, --force         强制停止所有容器（不推荐）"
    echo ""
    echo "示例:"
    echo "  $0                  # 正常停止服务"
    echo "  $0 --cleanup-data   # 停止服务并清理数据"
    echo "  $0 --force          # 强制停止所有容器"
}

# 强制停止函数
force_stop() {
    log_warning "强制停止所有相关容器..."
    
    # 强制停止所有相关容器
    docker ps -a --filter "name=fluss-docker" -q | xargs -r docker stop 2>/dev/null || true
    docker ps -a --filter "name=fluss-docker" -q | xargs -r docker rm 2>/dev/null || true
    
    # 清理网络
    docker network ls --filter "name=fluss-docker" -q | xargs -r docker network rm 2>/dev/null || true
    
    log_success "强制停止完成"
}

# 主函数
main() {
    echo "==========================================="
    echo "  国网电力监控系统 - Fluss 架构改进版"
    echo "  系统停止脚本"
    echo "==========================================="
    echo ""
    
    case "$1" in
        -h|--help)
            show_help
            exit 0
            ;;
        -f|--force)
            force_stop
            cleanup_resources
            show_status
            ;;
        -c|--cleanup-data)
            stop_services
            cleanup_resources "--cleanup-data"
            show_status
            ;;
        "")
            stop_services
            cleanup_resources
            show_status
            ;;
        *)
            log_error "未知选项: $1"
            show_help
            exit 1
            ;;
    esac
    
    echo ""
    log_success "系统停止完成！"
}

# 执行主函数
main "$@"