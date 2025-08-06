#!/bin/bash

# 国网电力监控系统 - Fluss 架构改进版启动脚本
# 自动化部署和初始化 Apache Doris + Hive Metastore + Flink CDC 数据流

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

# 检查 Docker 和 Docker Compose
check_prerequisites() {
    log_info "检查系统环境..."
    
    if ! command -v docker &> /dev/null; then
        log_error "Docker 未安装，请先安装 Docker"
        exit 1
    fi
    
    if ! command -v docker-compose &> /dev/null; then
        log_error "Docker Compose 未安装，请先安装 Docker Compose"
        exit 1
    fi
    
    log_success "系统环境检查通过"
}

# 清理旧容器和网络
cleanup_old_containers() {
    log_info "清理旧容器和网络..."
    
    # 停止并删除旧容器
    docker-compose -f docker-compose-improved.yml down --remove-orphans 2>/dev/null || true
    
    # 清理未使用的网络
    docker network prune -f 2>/dev/null || true
    
    log_success "清理完成"
}

# 创建必要的目录
create_directories() {
    log_info "创建必要的目录结构..."
    
    # 创建数据目录
    mkdir -p data/doris/fe/{meta,log}
    mkdir -p data/doris/be/{storage,log}
    mkdir -p data/hive/metastore
    mkdir -p data/mysql/hive
    mkdir -p data/flink/checkpoints
    mkdir -p data/prometheus
    mkdir -p data/grafana
    
    # 设置权限
    chmod -R 755 data/
    
    log_success "目录结构创建完成"
}

# 启动基础服务
start_infrastructure() {
    log_info "启动基础设施服务..."
    
    # 启动 ZooKeeper
    docker-compose -f docker-compose-improved.yml up -d zookeeper
    log_info "等待 ZooKeeper 启动..."
    sleep 10
    
    # 启动 PostgreSQL 源数据库
    docker-compose -f docker-compose-improved.yml up -d postgres-sgcc-source
    log_info "等待 PostgreSQL 源数据库启动..."
    sleep 15
    
    # 启动 Hive Metastore 数据库
    docker-compose -f docker-compose-improved.yml up -d hive-metastore-db
    log_info "等待 Hive Metastore 数据库启动..."
    sleep 15
    
    log_success "基础设施服务启动完成"
}

# 启动 Doris 集群
start_doris_cluster() {
    log_info "启动 Apache Doris 集群..."
    
    # 启动 Doris FE
    docker-compose -f docker-compose-improved.yml up -d doris-fe
    log_info "等待 Doris FE 启动..."
    sleep 30
    
    # 启动 Doris BE
    docker-compose -f docker-compose-improved.yml up -d doris-be
    log_info "等待 Doris BE 启动..."
    sleep 20
    
    # 检查 Doris 集群状态
    log_info "检查 Doris 集群状态..."
    for i in {1..10}; do
        if curl -s http://localhost:8030/api/show_proc?path=/ > /dev/null 2>&1; then
            log_success "Doris FE 已就绪"
            break
        fi
        log_info "等待 Doris FE 就绪... ($i/10)"
        sleep 10
    done
    
    log_success "Doris 集群启动完成"
}

# 启动 Hive Metastore
start_hive_metastore() {
    log_info "启动 Hive Metastore 服务..."
    
    # 启动 Hive Metastore
    docker-compose -f docker-compose-improved.yml up -d hive-metastore
    log_info "等待 Hive Metastore 启动..."
    sleep 20
    
    log_success "Hive Metastore 启动完成"
}

# 启动 Flink 集群
start_flink_cluster() {
    log_info "启动 Flink 集群..."
    
    # 启动 Flink JobManager
    docker-compose -f docker-compose-improved.yml up -d jobmanager
    log_info "等待 Flink JobManager 启动..."
    sleep 15
    
    # 启动 Flink TaskManager
    docker-compose -f docker-compose-improved.yml up -d taskmanager-1 taskmanager-2
    log_info "等待 Flink TaskManager 启动..."
    sleep 15
    
    # 启动 Flink SQL Client
    docker-compose -f docker-compose-improved.yml up -d sql-client
    log_info "等待 Flink SQL Client 启动..."
    sleep 10
    
    log_success "Flink 集群启动完成"
}

# 启动监控服务
start_monitoring() {
    log_info "启动监控服务..."
    
    # 启动 Prometheus
    docker-compose -f docker-compose-improved.yml up -d prometheus
    sleep 5
    
    # 启动 Grafana
    docker-compose -f docker-compose-improved.yml up -d grafana
    sleep 10
    
    log_success "监控服务启动完成"
}

# 初始化数据库和表
init_databases() {
    log_info "初始化数据库和表结构..."
    
    # 等待所有服务完全启动
    log_info "等待所有服务完全启动..."
    sleep 30
    
    # 初始化 Doris 数据库和表
    log_info "初始化 Doris 数据库和表..."
    docker exec -i $(docker-compose -f docker-compose-improved.yml ps -q doris-fe) mysql -h127.0.0.1 -P9030 -uroot < doris/init/01_init_sgcc_doris_tables.sql || {
        log_warning "Doris 表初始化失败，可能需要手动执行"
    }
    
    log_success "数据库初始化完成"
}

# 配置 Flink CDC 数据流
setup_data_pipeline() {
    log_info "配置 Flink CDC 数据流..."
    
    # 等待 Flink SQL Client 完全启动
    sleep 10
    
    log_info "请手动执行以下步骤来配置数据流："
    echo "1. 连接到 Flink SQL Client:"
    echo "   docker exec -it \$(docker-compose -f docker-compose-improved.yml ps -q sql-client) /opt/flink/bin/sql-client.sh"
    echo ""
    echo "2. 依次执行以下 SQL 脚本："
    echo "   - sql/improved/01_init_hive_catalog.sql"
    echo "   - sql/improved/02_register_cdc_sources.sql"
    echo "   - sql/improved/03_register_doris_sinks.sql"
    echo "   - sql/improved/04_etl_data_flow.sql"
    echo ""
    
    log_success "数据流配置说明已显示"
}

# 显示服务状态和访问信息
show_service_info() {
    log_info "服务状态和访问信息："
    echo ""
    echo "=== 服务访问地址 ==="
    echo "Doris FE Web UI:      http://localhost:8030 (root/无密码)"
    echo "Flink Web UI:         http://localhost:8081"
    echo "Grafana:              http://localhost:3000 (admin/admin)"
    echo "Prometheus:           http://localhost:9090"
    echo ""
    echo "=== 数据库连接信息 ==="
    echo "PostgreSQL 源数据库:   localhost:5432/sgcc_source (postgres/postgres123)"
    echo "Doris 查询端口:        localhost:9030 (root/无密码)"
    echo "Hive Metastore:       localhost:9083"
    echo ""
    echo "=== 容器状态 ==="
    docker-compose -f docker-compose-improved.yml ps
    echo ""
    
    log_success "系统部署完成！"
}

# 主函数
main() {
    echo "==========================================="
    echo "  国网电力监控系统 - Fluss 架构改进版"
    echo "  Apache Doris + Hive Metastore + Flink CDC"
    echo "==========================================="
    echo ""
    
    check_prerequisites
    cleanup_old_containers
    create_directories
    start_infrastructure
    start_doris_cluster
    start_hive_metastore
    start_flink_cluster
    start_monitoring
    init_databases
    setup_data_pipeline
    show_service_info
    
    echo ""
    log_success "部署完成！请按照上述说明配置数据流。"
    echo ""
    echo "停止系统: ./stop-improved-system.sh"
    echo "查看日志: docker-compose -f docker-compose-improved.yml logs -f [service_name]"
}

# 执行主函数
main "$@"