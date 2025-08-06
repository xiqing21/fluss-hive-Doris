# Fluss + Doris + Hive 架构改进项目

## 项目概述

本项目实现了基于 Fluss、Doris 和 Hive 的现代化数据处理架构，专为国网电力系统设计。该架构提供了从 PostgreSQL 源端到 Doris 分析数据库的完整数据流处理能力，支持实时 CDC、数据分析和监控可视化。

## 架构特点

- **实时数据处理**: 基于 Flink CDC 的实时数据同步
- **高性能分析**: Doris 分布式分析数据库
- **元数据管理**: Hive Metastore 统一元数据管理
- **流式存储**: Fluss 流式数据存储引擎
- **监控可视化**: Grafana 实时监控大屏
- **容器化部署**: Docker Compose 一键部署

## 系统架构

```
┌─────────────────┐    ┌─────────────────┐    ┌─────────────────┐
│  PostgreSQL     │    │     Flink       │    │     Doris       │
│   (源端数据)     │───▶│   (CDC处理)     │───▶│   (分析存储)     │
└─────────────────┘    └─────────────────┘    └─────────────────┘
         │                       │                       │
         │              ┌─────────────────┐              │
         │              │     Fluss       │              │
         └─────────────▶│   (流式存储)     │◀─────────────┘
                        └─────────────────┘
                                 │
                        ┌─────────────────┐
                        │ Hive Metastore  │
                        │   (元数据管理)   │
                        └─────────────────┘
                                 │
                        ┌─────────────────┐
                        │    Grafana      │
                        │   (监控可视化)   │
                        └─────────────────┘
```

## 快速开始

### 前置要求

- Docker >= 20.10
- Docker Compose >= 2.0
- 至少 8GB 可用内存
- 至少 20GB 可用磁盘空间

### 一键部署

```bash
# 1. 克隆项目
git clone <repository-url>
cd fluss-hive-Doris/fluss-docker

# 2. 执行一键部署
chmod +x deploy.sh
./deploy.sh
```

### 分步部署

```bash
# 1. 下载 JAR 包
chmod +x scripts/download_jars.sh
./scripts/download_jars.sh

# 2. 验证 JAR 包
chmod +x scripts/verify_jars.sh
./scripts/verify_jars.sh

# 3. 启动服务
docker-compose up -d

# 4. 验证部署
chmod +x scripts/verify_deployment.sh
./scripts/verify_deployment.sh
```

## 服务访问

| 服务 | 访问地址 | 用户名/密码 | 说明 |
|------|----------|-------------|------|
| Flink Web UI | http://localhost:8081 | - | Flink 作业管理 |
| Doris FE Web UI | http://localhost:8030 | root/- | Doris 集群管理 |
| Grafana | http://localhost:3000 | admin/admin | 监控大屏 |
| PostgreSQL 源端 | localhost:5432 | postgres/postgres | 源数据库 |
| PostgreSQL 目标端 | localhost:5433 | postgres/postgres | 目标数据库 |

## 目录结构

```
fluss-docker/
├── deploy.sh                    # 一键部署脚本
├── docker-compose.yml           # Docker Compose 配置
├── doris/                        # Doris 配置
│   ├── fe/conf/fe.conf          # Frontend 配置
│   └── be/conf/be.conf          # Backend 配置
├── doris_sink/init/             # Doris 初始化脚本
│   ├── 01_init_doris_database.sql
│   ├── 02_create_ads_tables.sql
│   └── 03_create_indexes_and_views.sql
├── flink_sql/                   # Flink SQL 脚本
│   ├── init_flink_catalogs.sql
│   ├── create_cdc_source_tables.sql
│   ├── create_doris_sink_tables.sql
│   └── cdc_to_doris_dataflow.sql
├── hive/                        # Hive 配置
│   ├── conf/hive-site.xml
│   └── init/01_init_hive_metastore.sql
├── hive_metastore/scripts/      # Hive Metastore 脚本
│   ├── start-metastore.sh
│   └── register_hive_catalog.sql
├── grafana/                     # Grafana 配置
│   ├── provisioning/datasources/doris.yml
│   ├── provisioning/dashboards/dashboard.yml
│   └── dashboards/sgcc_power_monitoring.json
├── fluss/jars/                  # JAR 包目录
└── scripts/                     # 管理脚本
    ├── download_jars.sh         # JAR 包下载
    ├── verify_jars.sh           # JAR 包验证
    ├── verify_deployment.sh     # 部署验证
    └── monitor.sh               # 系统监控
```

## 数据流处理

### 1. CDC 数据源

系统从 PostgreSQL 源端实时捕获以下表的变更：
- `equipment_info` - 设备信息
- `customer_info` - 客户信息
- `power_consumption` - 用电数据
- `equipment_status` - 设备状态
- `alert_records` - 告警记录

### 2. 数据处理

Flink 实时处理 CDC 数据，生成以下分析表：
- `ads_equipment_health_analysis` - 设备健康度分析
- `ads_customer_power_behavior_analysis` - 客户用电行为分析
- `ads_realtime_monitoring_dashboard` - 实时监控大屏指标
- `ads_alert_statistics_analysis` - 告警统计分析
- `ads_power_quality_analysis` - 电力质量分析
- `ads_risk_assessment_summary` - 风险评估汇总
- `ads_energy_efficiency_analysis` - 能效分析

### 3. 数据存储

处理后的数据存储在 Doris 分析数据库中，支持：
- 高性能 OLAP 查询
- 实时数据更新
- 分布式存储
- 自动分区管理

## 监控和运维

### 系统监控

```bash
# 实时监控
./scripts/monitor.sh

# 一次性状态检查
./scripts/monitor.sh --once

# 自定义监控间隔
./scripts/monitor.sh --interval 10
```

### 日志查看

```bash
# 查看所有服务状态
docker-compose ps

# 查看特定服务日志
docker-compose logs -f [service_name]

# 查看最近的错误日志
docker-compose logs --tail=50 [service_name] | grep -i error
```

### 服务管理

```bash
# 启动所有服务
docker-compose up -d

# 停止所有服务
docker-compose down

# 重启特定服务
docker-compose restart [service_name]

# 查看服务资源使用
docker stats
```

## 数据流作业管理

### 进入 Flink SQL 客户端

```bash
docker-compose exec sql-client bash
```

### 执行 SQL 脚本

```sql
-- 1. 初始化 Flink Catalogs
source /opt/flink/sql/init_flink_catalogs.sql;

-- 2. 创建 CDC 源表
source /opt/flink/sql/create_cdc_source_tables.sql;

-- 3. 创建 Doris 目标表
source /opt/flink/sql/create_doris_sink_tables.sql;

-- 4. 启动数据流作业
source /opt/flink/sql/cdc_to_doris_dataflow.sql;
```

### 作业监控

- 访问 Flink Web UI: http://localhost:8081
- 查看作业状态、指标和日志
- 监控数据处理延迟和吞吐量

## 故障排查

### 常见问题

1. **服务启动失败**
   ```bash
   # 检查端口占用
   netstat -tulpn | grep [port]
   
   # 检查磁盘空间
   df -h
   
   # 检查内存使用
   free -h
   ```

2. **JAR 包问题**
   ```bash
   # 重新下载 JAR 包
   ./scripts/download_jars.sh
   
   # 验证 JAR 包
   ./scripts/verify_jars.sh
   ```

3. **数据库连接问题**
   ```bash
   # 检查 PostgreSQL 连接
   docker-compose exec postgres-sgcc-source pg_isready -U postgres
   
   # 检查 Doris 连接
   curl http://localhost:8030/api/show_proc?path=/
   ```

4. **Flink 作业失败**
   - 检查 Flink Web UI 中的异常信息
   - 查看 TaskManager 日志
   - 验证源表和目标表配置

### 日志位置

- Flink 日志: `docker-compose logs jobmanager taskmanager-1 taskmanager-2`
- Doris 日志: `docker-compose logs doris-fe doris-be-1 doris-be-2`
- PostgreSQL 日志: `docker-compose logs postgres-sgcc-source postgres-sgcc-sink`

## 性能优化

### Flink 优化

- 调整并行度: 修改 `docker-compose.yml` 中的 `parallelism.default`
- 内存配置: 调整 JobManager 和 TaskManager 的内存设置
- 检查点配置: 优化检查点间隔和超时时间

### Doris 优化

- 分区策略: 根据查询模式调整分区键
- 副本数量: 根据数据重要性调整副本数
- 压缩算法: 选择合适的压缩算法

### 系统优化

- 磁盘 I/O: 使用 SSD 存储
- 网络带宽: 确保充足的网络带宽
- 内存配置: 为各服务分配足够内存

## 扩展和定制

### 添加新的数据源

1. 在 `flink_sql/create_cdc_source_tables.sql` 中添加新的源表定义
2. 在 `flink_sql/cdc_to_doris_dataflow.sql` 中添加相应的数据流处理逻辑
3. 在 Doris 中创建对应的目标表

### 自定义监控指标

1. 修改 `grafana/dashboards/sgcc_power_monitoring.json`
2. 添加新的查询和可视化组件
3. 重启 Grafana 服务加载新配置

### 集群扩展

1. 增加 Doris BE 节点: 在 `docker-compose.yml` 中添加新的 BE 服务
2. 增加 Flink TaskManager: 添加新的 TaskManager 服务
3. 调整资源配置以适应新的集群规模

## 安全考虑

- 修改默认密码
- 配置网络访问控制
- 启用 SSL/TLS 加密
- 定期更新组件版本
- 备份重要数据和配置

## 版本信息

- Flink: 1.20.0
- Doris: 2.4.0
- Hive: 3.1.3
- PostgreSQL: 13
- Grafana: 10.0.0
- MySQL: 8.0

## 支持和贡献

如有问题或建议，请提交 Issue 或 Pull Request。

## 许可证

本项目采用 MIT 许可证。详见 LICENSE 文件。