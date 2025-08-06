# CLAUDE.md

本文件为 Claude Code (claude.ai/code) 提供在此代码仓库中工作的指导。

## 项目概述

这是一个**国网风控数仓分层架构**项目，使用 **Fluss**（流式数据仓库）和 **Flink** 实现完整的实时数据处理管道，用于电网监控和风险评估。

### 架构组件

- **Fluss**: 流式数据仓库（版本 0.7.0），使用 Paimon 数据湖格式
- **Flink**: 流处理引擎（版本 1.20），支持 CDC 功能
- **PostgreSQL**: 源数据库（CDC）和目标数据库（ADS层）
- **Grafana**: 实时监控仪表板
- **ZooKeeper**: 协调服务

## 服务架构

系统以 Docker Compose 堆栈方式运行，包含以下服务：

- **coordinator-server**: Fluss 协调器（端口 9123）
- **tablet-server**: Fluss 平板服务器（端口 9124）
- **jobmanager**: Flink 作业管理器（端口 8091）
- **taskmanager-1/2**: Flink 任务管理器
- **postgres-sgcc-source**: PostgreSQL 源数据库（端口 5442）
- **postgres-sgcc-sink**: PostgreSQL 目标数据库（端口 5443）
- **grafana**: 监控仪表板（端口 3000）
- **sql-client**: Flink SQL 客户端，用于交互式查询
- **zookeeper**: ZooKeeper 协调服务（端口 2181）

## 数据管道架构

### 四层数据仓库（ODS-DWD-DWS-ADS）

1. **ODS（操作数据存储）**: 来自 PostgreSQL 源的原始 CDC 数据
   - ods_equipment_info（设备信息）
   - ods_customer_info（客户信息）
   - ods_power_consumption（用电数据）
   - ods_equipment_status（设备状态）
   - ods_alert_records（告警记录）

2. **DWD（数据仓库明细）**: 清洗和标准化后的数据
   - dwd_dim_equipment: 增强的设备维度
   - dwd_dim_customer: 增强的客户维度
   - dwd_fact_power_consumption: 用电事实表
   - dwd_fact_equipment_status: 设备状态事实表
   - dwd_fact_alert: 告警事实表

3. **DWS（数据仓库汇总）**: 聚合数据
   - dws_equipment_hour_summary: 设备小时汇总
   - dws_customer_hour_power: 客户小时用电汇总
   - dws_alert_hour_stats: 告警小时统计

4. **ADS（应用数据存储）**: 面向业务的分析结果
   - ads_realtime_dashboard: 实时监控大屏指标
   - ads_equipment_health: 设备健康分析
   - ads_customer_behavior: 客户行为分析
   - ads_alert_statistics: 告警统计
   - ads_power_quality: 电能质量分析
   - ads_risk_assessment: 风险评估汇总
   - ads_energy_efficiency: 能效分析

## 关键命令

### 开发环境搭建

```bash
# 启动所有服务
docker-compose up -d

# 检查服务状态
docker-compose ps

# 查看日志
docker-compose logs -f [服务名称]

# 访问 SQL 客户端
docker exec -it sql-client-sgcc ./sql-client

# 访问 PostgreSQL 源数据库
docker exec -it postgres-sgcc-source psql -U sgcc_user -d sgcc_source_db

# 访问 PostgreSQL 目标数据库
docker exec -it postgres-sgcc-sink psql -U sgcc_user -d sgcc_dw_db
```

### 数据处理

```bash
# 运行完整的数据管道
# SQL 文件会自动按顺序执行：
# 1. /opt/sql/1_cdc_source_to_fluss.sql
# 2. /opt/sql/2_fluss_dwd_layer.sql
# 3. /opt/sql/3_fluss_dws_layer.sql
# 4. /opt/sql/4_fluss_ads_layer.sql
# 5. /opt/sql/5_sink_to_postgres.sql

# 从 SQL 客户端手动执行
USE CATALOG default_catalog;
SOURCE /opt/sql/fluss_all_chain.sql;
```

### 数据库访问

```bash
# 源数据库（CDC）
psql -h localhost -p 5442 -U sgcc_user -d sgcc_source_db

# 目标数据库（分析）
psql -h localhost -p 5443 -U sgcc_user -d sgcc_dw_db

# 常用查询
SELECT * FROM ads_realtime_dashboard ORDER BY update_time DESC;
SELECT * FROM ads_equipment_health ORDER BY health_score ASC LIMIT 10;
SELECT * FROM ads_risk_assessment ORDER BY assessment_time DESC LIMIT 1;
```

### 监控

```bash
# Grafana 仪表板
open http://localhost:3000 (admin/admin123)

# Flink 作业管理器
open http://localhost:8091

# 检查数据流
# 监控 Flink 作业和 Grafana 仪表板获取实时指标
```

## 文件结构

```
fluss-docker/
├── docker-compose.yml                 # 主编排文件
├── fluss/
│   ├── sql/
│   │   ├── check_source_tables.sql   # 验证源数据
│   │   ├── ddl_only.sql             # 创建 DDL 语句
│   │   ├── init_ddl.sql             # 初始化 Fluss 目录
│   │   └── insert_only.sql          # 数据插入语句
│   └── jars/                        # 连接器所需的 JAR 文件
├── postgres_source/
│   └── init/
│       ├── 01_init_sgcc_tables.sql   # 源数据库模式
│       └── 02_insert_sgcc_test_data.sql  # 测试数据
├── postgres_sink/
│   └── init/
│       └── 01_init_sink_tables.sql   # 目标数据库模式（ADS表）
├── fluss_all_chain.sql              # 完整数据管道
└── verify_sgcc_system.sql           # 系统验证
```

## 关键业务指标

系统计算并存储这些关键业务指标：

- **设备健康评分**: 基于温度、负载率、效率的 0-100 分制
- **风险评估**: 包含设备、电力、客户组件的整体系统风险
- **电能质量**: 电压稳定性、频率稳定性、功率因数分析
- **能效**: 输入/输出比、碳排放、成本分析
- **告警统计**: 实时和历史告警模式及解决率

## 配置说明

- **数据库凭据**: sgcc_user/sgcc_pass_2024
- **Fluss 协调器**: coordinator-server:9123
- **Paimon 仓库**: /tmp/paimon（共享 tmpfs）
- **检查点间隔**: 30 秒（可配置）
- **状态 TTL**: UPDATE/DELETE 操作 1 小时

## 验证与测试

```bash
# 运行系统验证
./scripts/sgcc_validation_test.sh

# 检查数据新鲜度
SELECT COUNT(*) FROM ads_realtime_dashboard WHERE update_time > NOW() - INTERVAL '5 minutes';

# 验证 CDC 复制
SELECT COUNT(*) FROM ods_equipment_info;
SELECT COUNT(*) FROM equipment_info;  -- 应该匹配
```