# 国网电力监控系统 - Fluss 架构改进版

## 概述

本项目是基于 Apache Fluss 的国网电力监控系统的架构改进版本，主要改进包括：

- **目标端升级**：从 PostgreSQL 升级到 Apache Doris，提升 OLAP 查询性能
- **元数据管理**：新增 Hive Metastore 解决 Flink SQL CLI 元数据丢失问题
- **存储优化**：利用 Doris 的列式存储和压缩技术降低存储成本
- **查询性能**：支持向量化执行和 MPP 架构，提升复杂分析查询性能

## 架构组件

### 核心服务

| 服务 | 版本 | 端口 | 描述 |
|------|------|------|------|
| Apache Doris FE | 2.1.0 | 8030, 9020, 9030 | 分布式 OLAP 数据库前端 |
| Apache Doris BE | 2.1.0 | 8040, 9050, 8060 | 分布式 OLAP 数据库后端 |
| Hive Metastore | 3.1.3 | 9083 | 元数据管理服务 |
| Apache Flink | 1.18.0 | 8081, 6123 | 流处理引擎 |
| PostgreSQL | 13 | 5432 | 源数据库 |
| Apache ZooKeeper | 3.8.0 | 2181 | 分布式协调服务 |

### 监控服务

| 服务 | 版本 | 端口 | 描述 |
|------|------|------|------|
| Grafana | 9.5.0 | 3000 | 数据可视化平台 |
| Prometheus | 2.40.0 | 9090 | 监控数据收集 |

## 快速开始

### 前置条件

- Docker 20.10+
- Docker Compose 2.0+
- 至少 8GB 可用内存
- 至少 20GB 可用磁盘空间

### 启动系统

```bash
# 克隆项目
git clone <repository-url>
cd fluss-docker

# 启动改进版系统
./start-improved-system.sh
```

启动脚本将自动：
1. 检查系统环境
2. 清理旧容器
3. 创建必要目录
4. 按依赖顺序启动所有服务
5. 初始化数据库和表结构
6. 显示访问信息

### 配置数据流

系统启动后，需要手动配置 Flink CDC 数据流：

```bash
# 连接到 Flink SQL Client
docker exec -it $(docker-compose -f docker-compose-improved.yml ps -q sql-client) /opt/flink/bin/sql-client.sh
```

在 Flink SQL Client 中依次执行：

```sql
-- 1. 初始化 Hive Catalog
\i sql/improved/01_init_hive_catalog.sql

-- 2. 注册 CDC 源表
\i sql/improved/02_register_cdc_sources.sql

-- 3. 注册 Doris Sink 表
\i sql/improved/03_register_doris_sinks.sql

-- 4. 启动 ETL 数据流
\i sql/improved/04_etl_data_flow.sql
```

### 停止系统

```bash
# 正常停止
./stop-improved-system.sh

# 停止并清理数据
./stop-improved-system.sh --cleanup-data

# 强制停止
./stop-improved-system.sh --force
```

## 服务访问

### Web 界面

- **Doris FE Web UI**: http://localhost:8030
  - 用户名: `root`
  - 密码: 无

- **Flink Web UI**: http://localhost:8081
  - 查看作业状态、监控指标

- **Grafana**: http://localhost:3000
  - 用户名: `admin`
  - 密码: `admin`

- **Prometheus**: http://localhost:9090
  - 监控指标查询

### 数据库连接

- **PostgreSQL 源数据库**:
  ```
  Host: localhost
  Port: 5432
  Database: sgcc_source
  Username: postgres
  Password: postgres123
  ```

- **Doris 查询端口**:
  ```
  Host: localhost
  Port: 9030
  Username: root
  Password: (空)
  ```

## 数据模型

### 源表 (PostgreSQL)

- `equipment_info` - 设备基础信息
- `customer_info` - 客户基础信息
- `power_consumption` - 用电数据
- `equipment_status` - 设备状态数据
- `alert_records` - 告警记录

### 分析表 (Doris)

- `ads_realtime_dashboard` - 实时监控大屏指标
- `ads_equipment_health` - 设备健康度分析
- `ads_customer_behavior` - 客户用电行为分析
- `ads_alert_statistics` - 告警统计分析
- `ads_power_quality` - 电力质量分析
- `ads_risk_assessment` - 风险评估汇总
- `ads_energy_efficiency` - 能效分析

## 性能优化

### Doris 优化配置

- **存储格式**: 列式存储 + LZ4 压缩
- **分区策略**: 按日期分区，提升查询性能
- **副本配置**: 单副本（开发环境）
- **向量化执行**: 启用向量化查询引擎
- **Pipeline 引擎**: 启用 Pipeline 执行引擎

### Flink 优化配置

- **检查点**: 30秒间隔，EXACTLY_ONCE 语义
- **状态后端**: RocksDB
- **并行度**: 2（可根据资源调整）
- **空闲超时**: 30秒

## 监控指标

### 系统监控

- CPU、内存、磁盘使用率
- 网络 I/O 统计
- 容器健康状态

### 应用监控

- Flink 作业状态和延迟
- Doris 查询性能
- CDC 数据同步延迟
- 告警处理统计

## 故障排除

### 常见问题

1. **Doris FE 启动失败**
   ```bash
   # 检查日志
   docker logs fluss-docker-doris-fe-1
   
   # 检查端口占用
   netstat -tulpn | grep :8030
   ```

2. **Hive Metastore 连接失败**
   ```bash
   # 检查 MySQL 数据库状态
   docker logs fluss-docker-hive-metastore-db-1
   
   # 检查 Metastore 服务
   docker logs fluss-docker-hive-metastore-1
   ```

3. **Flink CDC 数据不同步**
   ```bash
   # 检查 Flink 作业状态
   curl http://localhost:8081/jobs
   
   # 检查 PostgreSQL 连接
   docker exec -it fluss-docker-postgres-sgcc-source-1 psql -U postgres -d sgcc_source
   ```

### 日志查看

```bash
# 查看所有服务日志
docker-compose -f docker-compose-improved.yml logs -f

# 查看特定服务日志
docker-compose -f docker-compose-improved.yml logs -f doris-fe
docker-compose -f docker-compose-improved.yml logs -f flink-jobmanager
```

## 开发指南

### 添加新的数据源

1. 在 `sql/improved/02_register_cdc_sources.sql` 中添加新的 CDC 源表
2. 在 `sql/improved/03_register_doris_sinks.sql` 中添加对应的 Sink 表
3. 在 `sql/improved/04_etl_data_flow.sql` 中添加数据转换逻辑

### 自定义 Doris 表结构

1. 修改 `doris/init/01_init_sgcc_doris_tables.sql`
2. 根据数据特征选择合适的表模型（Duplicate/Aggregate/Unique）
3. 配置分区和分桶策略

### 扩展监控指标

1. 在 Grafana 中创建新的仪表板
2. 配置 Prometheus 采集规则
3. 添加告警规则

## 版本历史

- **v2.0.0** - 架构改进版
  - 新增 Apache Doris 支持
  - 集成 Hive Metastore
  - 优化存储和查询性能
  - 完善监控体系

- **v1.0.0** - 基础版本
  - PostgreSQL + Flink + Grafana
  - 基础 CDC 数据同步

## 贡献指南

1. Fork 项目
2. 创建特性分支
3. 提交更改
4. 创建 Pull Request

## 许可证

Apache License 2.0

## 联系方式

- 项目维护者: [维护者信息]
- 问题反馈: [Issue 链接]
- 技术文档: [文档链接]