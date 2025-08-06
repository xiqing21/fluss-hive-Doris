#!/bin/bash
# =====================================================
# 部署验证脚本
# 功能：验证 Fluss + Doris + Hive 架构部署状态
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

# 验证结果统计
TOTAL_CHECKS=0
PASSED_CHECKS=0
FAILED_CHECKS=0

# 验证函数
verify_check() {
    local description="$1"
    local command="$2"
    local expected_result="$3"
    
    ((TOTAL_CHECKS++))
    
    log_info "验证: $description"
    
    if eval "$command" &> /dev/null; then
        log_success "✅ $description"
        ((PASSED_CHECKS++))
        return 0
    else
        log_error "❌ $description"
        ((FAILED_CHECKS++))
        return 1
    fi
}

# 验证服务状态
verify_service_status() {
    local service_name="$1"
    local port="$2"
    local endpoint="$3"
    
    ((TOTAL_CHECKS++))
    
    log_info "验证服务: $service_name"
    
    # 检查容器状态
    if docker-compose ps | grep "$service_name" | grep -q "Up"; then
        # 检查端口连通性
        if [ -n "$port" ] && [ -n "$endpoint" ]; then
            if curl -s "$endpoint" &> /dev/null; then
                log_success "✅ $service_name (容器运行 + 端口可访问)"
                ((PASSED_CHECKS++))
                return 0
            else
                log_warning "⚠️  $service_name (容器运行但端口不可访问)"
                ((FAILED_CHECKS++))
                return 1
            fi
        else
            log_success "✅ $service_name (容器运行)"
            ((PASSED_CHECKS++))
            return 0
        fi
    else
        log_error "❌ $service_name (容器未运行)"
        ((FAILED_CHECKS++))
        return 1
    fi
}

# 验证数据库连接
verify_database_connection() {
    local db_name="$1"
    local connection_command="$2"
    
    ((TOTAL_CHECKS++))
    
    log_info "验证数据库连接: $db_name"
    
    if eval "$connection_command" &> /dev/null; then
        log_success "✅ $db_name 连接成功"
        ((PASSED_CHECKS++))
        return 0
    else
        log_error "❌ $db_name 连接失败"
        ((FAILED_CHECKS++))
        return 1
    fi
}

# 主验证函数
main_verification() {
    echo "======================================"
    echo "  Fluss + Doris + Hive 架构验证脚本"
    echo "======================================"
    echo ""
    
    log_info "开始验证部署状态..."
    echo ""
    
    # 1. 验证 Docker Compose 服务状态
    echo "=== 1. 验证容器服务状态 ==="
    verify_service_status "zookeeper" "2181" "http://localhost:2181"
    verify_service_status "mysql-hive-metastore" "3306" ""
    verify_service_status "postgres-sgcc-source" "5432" ""
    verify_service_status "postgres-sgcc-sink" "5433" ""
    verify_service_status "hive-metastore" "9083" ""
    verify_service_status "doris-fe" "8030" "http://localhost:8030/api/show_proc?path=/"
    verify_service_status "doris-be-1" "8040" ""
    verify_service_status "doris-be-2" "8041" ""
    verify_service_status "coordinator-server" "9123" ""
    verify_service_status "tablet-server" "9124" ""
    verify_service_status "jobmanager" "8081" "http://localhost:8081/overview"
    verify_service_status "taskmanager-1" "8082" ""
    verify_service_status "taskmanager-2" "8083" ""
    verify_service_status "grafana" "3000" "http://localhost:3000/api/health"
    verify_service_status "sql-client" "" ""
    
    echo ""
    
    # 2. 验证数据库连接
    echo "=== 2. 验证数据库连接 ==="
    verify_database_connection "PostgreSQL 源端" "docker-compose exec -T postgres-sgcc-source pg_isready -U postgres"
    verify_database_connection "PostgreSQL 目标端" "docker-compose exec -T postgres-sgcc-sink pg_isready -U postgres"
    verify_database_connection "MySQL Hive Metastore" "docker-compose exec -T mysql-hive-metastore mysqladmin ping -h localhost -u root -proot"
    
    echo ""
    
    # 3. 验证 Doris 集群状态
    echo "=== 3. 验证 Doris 集群状态 ==="
    verify_check "Doris FE 状态" "curl -s http://localhost:8030/api/show_proc?path=/ | grep -q 'frontends'"
    verify_check "Doris BE 节点" "curl -s http://localhost:8030/api/show_proc?path=/backends | grep -q 'Alive'"
    
    echo ""
    
    # 4. 验证 Flink 集群状态
    echo "=== 4. 验证 Flink 集群状态 ==="
    verify_check "Flink JobManager" "curl -s http://localhost:8081/overview | grep -q 'taskmanagers'"
    verify_check "Flink TaskManager 数量" "curl -s http://localhost:8081/taskmanagers | grep -q 'taskmanagers'"
    
    echo ""
    
    # 5. 验证 JAR 包
    echo "=== 5. 验证 JAR 包 ==="
    verify_check "PostgreSQL JDBC 驱动" "[ -f './fluss/jars/postgresql-42.7.7.jar' ]"
    verify_check "Flink PostgreSQL CDC 连接器" "[ -f './fluss/jars/flink-sql-connector-postgres-cdc-3.1.1.jar' ]"
    verify_check "Flink Doris 连接器" "[ -f './fluss/jars/flink-doris-connector-1.20-24.0.1.jar' ]"
    verify_check "Flink Hive 连接器" "[ -f './fluss/jars/flink-sql-connector-hive-3.1.3_2.12-1.20.0.jar' ]"
    verify_check "MySQL JDBC 驱动" "[ -f './fluss/jars/mysql-connector-java-8.0.33.jar' ]"
    
    echo ""
    
    # 6. 验证配置文件
    echo "=== 6. 验证配置文件 ==="
    verify_check "Doris FE 配置" "[ -f './doris/fe/conf/fe.conf' ]"
    verify_check "Doris BE 配置" "[ -f './doris/be/conf/be.conf' ]"
    verify_check "Hive Metastore 配置" "[ -f './hive/conf/hive-site.xml' ]"
    verify_check "Grafana 数据源配置" "[ -f './grafana/provisioning/datasources/doris.yml' ]"
    verify_check "Grafana 仪表板配置" "[ -f './grafana/provisioning/dashboards/dashboard.yml' ]"
    
    echo ""
    
    # 7. 验证 SQL 脚本
    echo "=== 7. 验证 SQL 脚本 ==="
    verify_check "Doris 数据库初始化脚本" "[ -f './doris_sink/init/01_init_doris_database.sql' ]"
    verify_check "Doris 表结构脚本" "[ -f './doris_sink/init/02_create_ads_tables.sql' ]"
    verify_check "Doris 索引和视图脚本" "[ -f './doris_sink/init/03_create_indexes_and_views.sql' ]"
    verify_check "Flink Catalog 初始化脚本" "[ -f './flink_sql/init_flink_catalogs.sql' ]"
    verify_check "Flink CDC 源表脚本" "[ -f './flink_sql/create_cdc_source_tables.sql' ]"
    verify_check "Flink Doris 目标表脚本" "[ -f './flink_sql/create_doris_sink_tables.sql' ]"
    verify_check "Flink 数据流脚本" "[ -f './flink_sql/cdc_to_doris_dataflow.sql' ]"
    
    echo ""
    
    # 8. 验证网络连通性
    echo "=== 8. 验证网络连通性 ==="
    verify_check "Flink 到 PostgreSQL 源端" "docker-compose exec -T jobmanager nc -z postgres-sgcc-source 5432"
    verify_check "Flink 到 PostgreSQL 目标端" "docker-compose exec -T jobmanager nc -z postgres-sgcc-sink 5432"
    verify_check "Flink 到 Doris FE" "docker-compose exec -T jobmanager nc -z doris-fe 8030"
    verify_check "Flink 到 Hive Metastore" "docker-compose exec -T jobmanager nc -z hive-metastore 9083"
    
    echo ""
    
    # 9. 验证数据库表结构
    echo "=== 9. 验证数据库表结构 ==="
    verify_check "Doris 数据库存在" "docker-compose exec -T doris-fe mysql -h127.0.0.1 -P9030 -uroot -e 'SHOW DATABASES' | grep -q 'sgcc_dw'"
    
    echo ""
}

# 生成验证报告
generate_report() {
    local report_file="./verification_report.txt"
    
    echo "# Fluss + Doris + Hive 架构验证报告" > "$report_file"
    echo "# 生成时间: $(date)" >> "$report_file"
    echo "" >> "$report_file"
    echo "## 验证结果汇总" >> "$report_file"
    echo "总计检查项: $TOTAL_CHECKS" >> "$report_file"
    echo "通过检查项: $PASSED_CHECKS" >> "$report_file"
    echo "失败检查项: $FAILED_CHECKS" >> "$report_file"
    echo "成功率: $(( PASSED_CHECKS * 100 / TOTAL_CHECKS ))%" >> "$report_file"
    echo "" >> "$report_file"
    echo "## 服务访问地址" >> "$report_file"
    echo "- Flink Web UI: http://localhost:8081" >> "$report_file"
    echo "- Doris FE Web UI: http://localhost:8030" >> "$report_file"
    echo "- Grafana: http://localhost:3000 (admin/admin)" >> "$report_file"
    echo "- PostgreSQL 源端: localhost:5432 (postgres/postgres)" >> "$report_file"
    echo "- PostgreSQL 目标端: localhost:5433 (postgres/postgres)" >> "$report_file"
    
    log_info "验证报告已保存到: $report_file"
}

# 显示验证结果
show_results() {
    echo "======================================"
    echo "           验证结果汇总"
    echo "======================================"
    echo "总计检查项: $TOTAL_CHECKS"
    echo "通过检查项: $PASSED_CHECKS"
    echo "失败检查项: $FAILED_CHECKS"
    echo "成功率: $(( PASSED_CHECKS * 100 / TOTAL_CHECKS ))%"
    echo ""
    
    if [ $FAILED_CHECKS -eq 0 ]; then
        log_success "🎉 所有验证项都通过！架构部署成功。"
        echo ""
        echo "=== 下一步操作建议 ==="
        echo "1. 访问 Flink Web UI: http://localhost:8081"
        echo "2. 访问 Doris FE Web UI: http://localhost:8030"
        echo "3. 访问 Grafana: http://localhost:3000 (admin/admin)"
        echo "4. 运行数据流作业: docker-compose exec sql-client bash"
        echo "5. 查看监控指标: ./scripts/monitor.sh"
    else
        log_warning "⚠️  有 $FAILED_CHECKS 个验证项失败，请检查相关服务。"
        echo ""
        echo "=== 故障排查建议 ==="
        echo "1. 查看服务日志: docker-compose logs [service_name]"
        echo "2. 检查服务状态: docker-compose ps"
        echo "3. 重启失败的服务: docker-compose restart [service_name]"
        echo "4. 查看详细错误: docker-compose logs --tail=50 [service_name]"
    fi
    
    echo "======================================"
}

# 主函数
main() {
    # 检查是否在正确的目录
    if [ ! -f "docker-compose.yml" ]; then
        log_error "请在包含 docker-compose.yml 的目录中运行此脚本"
        exit 1
    fi
    
    # 执行验证
    main_verification
    
    # 生成报告
    generate_report
    
    # 显示结果
    show_results
    
    # 返回适当的退出码
    if [ $FAILED_CHECKS -eq 0 ]; then
        exit 0
    else
        exit 1
    fi
}

# 执行主函数
main "$@"