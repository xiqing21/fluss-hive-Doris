#!/bin/bash
# =====================================================
# Fluss + Doris + Hive 架构一键部署脚本
# 功能：自动部署完整的数据处理架构
# 版本：v1.0
# 创建时间：2024-01-15
# =====================================================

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

# 检查依赖
check_dependencies() {
    log_info "检查系统依赖..."
    
    # 检查 Docker
    if ! command -v docker &> /dev/null; then
        log_error "Docker 未安装，请先安装 Docker"
        exit 1
    fi
    
    # 检查 Docker Compose
    if ! command -v docker-compose &> /dev/null; then
        log_error "Docker Compose 未安装，请先安装 Docker Compose"
        exit 1
    fi
    
    # 检查 curl
    if ! command -v curl &> /dev/null; then
        log_error "curl 未安装，请先安装 curl"
        exit 1
    fi
    
    log_success "系统依赖检查通过"
}

# 下载 JAR 包
download_jars() {
    log_info "开始下载 JAR 包..."
    
    if [ -f "./scripts/download_jars.sh" ]; then
        chmod +x ./scripts/download_jars.sh
        ./scripts/download_jars.sh
    else
        log_error "JAR 包下载脚本不存在: ./scripts/download_jars.sh"
        exit 1
    fi
    
    log_success "JAR 包下载完成"
}

# 验证 JAR 包
verify_jars() {
    log_info "验证 JAR 包..."
    
    if [ -f "./scripts/verify_jars.sh" ]; then
        chmod +x ./scripts/verify_jars.sh
        if ./scripts/verify_jars.sh; then
            log_success "JAR 包验证通过"
        else
            log_error "JAR 包验证失败"
            exit 1
        fi
    else
        log_warning "JAR 包验证脚本不存在，跳过验证"
    fi
}

# 清理旧容器
cleanup_containers() {
    log_info "清理旧容器和网络..."
    
    # 停止并删除容器
    docker-compose down --remove-orphans || true
    
    # 清理未使用的网络
    docker network prune -f || true
    
    log_success "容器清理完成"
}

# 启动服务
start_services() {
    log_info "启动服务..."
    
    # 分阶段启动服务
    log_info "第一阶段：启动基础服务 (Zookeeper, MySQL, PostgreSQL)"
    docker-compose up -d zookeeper mysql-hive-metastore postgres-sgcc-source postgres-sgcc-sink
    
    # 等待基础服务启动
    log_info "等待基础服务启动..."
    sleep 30
    
    log_info "第二阶段：启动 Hive Metastore"
    docker-compose up -d hive-metastore
    
    # 等待 Hive Metastore 启动
    log_info "等待 Hive Metastore 启动..."
    sleep 20
    
    log_info "第三阶段：启动 Doris 集群"
    docker-compose up -d doris-fe doris-be-1 doris-be-2
    
    # 等待 Doris 集群启动
    log_info "等待 Doris 集群启动..."
    sleep 30
    
    log_info "第四阶段：启动 Fluss 集群"
    docker-compose up -d coordinator-server tablet-server
    
    # 等待 Fluss 集群启动
    log_info "等待 Fluss 集群启动..."
    sleep 20
    
    log_info "第五阶段：启动 Flink 集群"
    docker-compose up -d jobmanager taskmanager-1 taskmanager-2
    
    # 等待 Flink 集群启动
    log_info "等待 Flink 集群启动..."
    sleep 20
    
    log_info "第六阶段：启动监控和客户端服务"
    docker-compose up -d grafana sql-client
    
    log_success "所有服务启动完成"
}

# 等待服务就绪
wait_for_services() {
    log_info "等待服务就绪..."
    
    # 等待 PostgreSQL 就绪
    log_info "等待 PostgreSQL 源端就绪..."
    timeout=60
    while [ $timeout -gt 0 ]; do
        if docker-compose exec -T postgres-sgcc-source pg_isready -U postgres &> /dev/null; then
            log_success "PostgreSQL 源端就绪"
            break
        fi
        sleep 2
        ((timeout-=2))
    done
    
    # 等待 Doris FE 就绪
    log_info "等待 Doris FE 就绪..."
    timeout=120
    while [ $timeout -gt 0 ]; do
        if curl -s http://localhost:8030/api/show_proc?path=/ &> /dev/null; then
            log_success "Doris FE 就绪"
            break
        fi
        sleep 5
        ((timeout-=5))
    done
    
    # 等待 Flink JobManager 就绪
    log_info "等待 Flink JobManager 就绪..."
    timeout=60
    while [ $timeout -gt 0 ]; do
        if curl -s http://localhost:8081/overview &> /dev/null; then
            log_success "Flink JobManager 就绪"
            break
        fi
        sleep 3
        ((timeout-=3))
    done
    
    log_success "所有服务就绪"
}

# 初始化数据库
init_databases() {
    log_info "初始化数据库..."
    
    # 初始化 Doris 数据库
    log_info "初始化 Doris 数据库..."
    if [ -f "./doris_sink/init/01_init_doris_database.sql" ]; then
        docker-compose exec -T doris-fe mysql -h127.0.0.1 -P9030 -uroot < ./doris_sink/init/01_init_doris_database.sql || true
    fi
    
    # 创建 Doris 表
    log_info "创建 Doris 表结构..."
    if [ -f "./doris_sink/init/02_create_ads_tables.sql" ]; then
        docker-compose exec -T doris-fe mysql -h127.0.0.1 -P9030 -uroot < ./doris_sink/init/02_create_ads_tables.sql || true
    fi
    
    # 创建索引和视图
    log_info "创建 Doris 索引和视图..."
    if [ -f "./doris_sink/init/03_create_indexes_and_views.sql" ]; then
        docker-compose exec -T doris-fe mysql -h127.0.0.1 -P9030 -uroot < ./doris_sink/init/03_create_indexes_and_views.sql || true
    fi
    
    log_success "数据库初始化完成"
}

# 显示服务状态
show_status() {
    log_info "显示服务状态..."
    
    echo ""
    echo "=== 服务状态 ==="
    docker-compose ps
    
    echo ""
    echo "=== 服务访问地址 ==="
    echo "🌐 Flink Web UI:        http://localhost:8081"
    echo "🌐 Doris FE Web UI:     http://localhost:8030"
    echo "🌐 Grafana:             http://localhost:3000 (admin/admin)"
    echo "🌐 PostgreSQL 源端:     localhost:5432 (postgres/postgres)"
    echo "🌐 PostgreSQL 目标端:   localhost:5433 (postgres/postgres)"
    echo ""
    echo "=== 重要提示 ==="
    echo "1. 首次启动可能需要几分钟时间等待所有服务完全就绪"
    echo "2. 可以通过 'docker-compose logs [service_name]' 查看服务日志"
    echo "3. 使用 'docker-compose exec sql-client bash' 进入 Flink SQL 客户端"
    echo "4. 监控脚本位于 ./scripts/monitor.sh"
    echo "5. 验证脚本位于 ./scripts/verify_deployment.sh"
}

# 主函数
main() {
    echo "======================================"
    echo "  Fluss + Doris + Hive 架构部署脚本"
    echo "======================================"
    echo ""
    
    # 检查参数
    SKIP_JARS=false
    SKIP_CLEANUP=false
    
    while [[ $# -gt 0 ]]; do
        case $1 in
            --skip-jars)
                SKIP_JARS=true
                shift
                ;;
            --skip-cleanup)
                SKIP_CLEANUP=true
                shift
                ;;
            -h|--help)
                echo "用法: $0 [选项]"
                echo "选项:"
                echo "  --skip-jars     跳过 JAR 包下载"
                echo "  --skip-cleanup  跳过容器清理"
                echo "  -h, --help      显示帮助信息"
                exit 0
                ;;
            *)
                log_error "未知参数: $1"
                exit 1
                ;;
        esac
    done
    
    # 执行部署步骤
    check_dependencies
    
    if [ "$SKIP_JARS" = false ]; then
        download_jars
        verify_jars
    else
        log_warning "跳过 JAR 包下载和验证"
    fi
    
    if [ "$SKIP_CLEANUP" = false ]; then
        cleanup_containers
    else
        log_warning "跳过容器清理"
    fi
    
    start_services
    wait_for_services
    init_databases
    show_status
    
    echo ""
    log_success "🎉 部署完成！架构已成功启动。"
    echo "======================================"
}

# 捕获中断信号
trap 'log_error "部署被中断"; exit 1' INT TERM

# 执行主函数
main "$@"