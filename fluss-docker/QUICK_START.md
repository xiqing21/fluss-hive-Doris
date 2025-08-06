# 快速开始指南

## 🚀 5分钟快速部署

### 步骤 1: 环境检查

```bash
# 检查 Docker 版本
docker --version
# 要求: Docker >= 20.10

# 检查 Docker Compose 版本
docker-compose --version
# 要求: Docker Compose >= 2.0

# 检查可用内存
free -h
# 要求: 至少 8GB 可用内存

# 检查磁盘空间
df -h
# 要求: 至少 20GB 可用空间
```

### 步骤 2: 一键部署

```bash
# 进入项目目录
cd fluss-docker

# 执行一键部署脚本
chmod +x deploy.sh
./deploy.sh
```

### 步骤 3: 验证部署

```bash
# 验证所有服务状态
./scripts/verify_deployment.sh

# 查看服务状态
docker-compose ps
```

## 🌐 访问服务

部署完成后，可以通过以下地址访问各个服务：

| 服务 | 地址 | 用户名/密码 |
|------|------|-------------|
| **Flink Web UI** | http://localhost:8081 | 无需登录 |
| **Doris FE Web UI** | http://localhost:8030 | root (无密码) |
| **Grafana 监控大屏** | http://localhost:3000 | admin/admin |

## 📊 启动数据流作业

### 方法 1: 使用 SQL 客户端

```bash
# 进入 Flink SQL 客户端
docker-compose exec sql-client bash

# 在客户端中执行以下命令
sql-client.sh
```

在 SQL 客户端中执行：

```sql
-- 1. 初始化环境
source /opt/flink/sql/init_flink_catalogs.sql;

-- 2. 创建源表
source /opt/flink/sql/create_cdc_source_tables.sql;

-- 3. 创建目标表
source /opt/flink/sql/create_doris_sink_tables.sql;

-- 4. 启动数据流
source /opt/flink/sql/cdc_to_doris_dataflow.sql;
```

### 方法 2: 批量执行脚本

```bash
# 在宿主机执行
docker-compose exec sql-client bash -c "
  sql-client.sh -f /opt/flink/sql/init_flink_catalogs.sql && \
  sql-client.sh -f /opt/flink/sql/create_cdc_source_tables.sql && \
  sql-client.sh -f /opt/flink/sql/create_doris_sink_tables.sql && \
  sql-client.sh -f /opt/flink/sql/cdc_to_doris_dataflow.sql
"
```

## 📈 查看监控

### Flink 作业监控

1. 访问 http://localhost:8081
2. 查看 "Running Jobs" 标签页
3. 点击具体作业查看详细指标

### Doris 集群监控

1. 访问 http://localhost:8030
2. 查看集群状态和查询性能

### Grafana 业务监控

1. 访问 http://localhost:3000
2. 使用 admin/admin 登录
3. 查看 "SGCC Power Monitoring" 仪表板

## 🔧 常用命令

### 服务管理

```bash
# 查看所有服务状态
docker-compose ps

# 查看服务日志
docker-compose logs -f [service_name]

# 重启服务
docker-compose restart [service_name]

# 停止所有服务
docker-compose down

# 启动所有服务
docker-compose up -d
```

### 实时监控

```bash
# 启动实时监控
./scripts/monitor.sh

# 一次性状态检查
./scripts/monitor.sh --once
```

### 数据库操作

```bash
# 连接 PostgreSQL 源端
docker-compose exec postgres-sgcc-source psql -U postgres

# 连接 Doris
docker-compose exec doris-fe mysql -h127.0.0.1 -P9030 -uroot
```

## ⚠️ 故障排查

### 服务启动失败

```bash
# 检查端口占用
netstat -tulpn | grep -E '(8081|8030|3000|5432|5433)'

# 检查 Docker 资源
docker system df
docker system prune -f

# 重新部署
docker-compose down
./deploy.sh
```

### JAR 包问题

```bash
# 重新下载 JAR 包
./scripts/download_jars.sh

# 验证 JAR 包
./scripts/verify_jars.sh
```

### 数据流作业失败

1. 检查 Flink Web UI 中的异常信息
2. 查看 TaskManager 日志：`docker-compose logs taskmanager-1`
3. 验证数据库连接：`./scripts/verify_deployment.sh`

## 📝 测试数据

### 插入测试数据

```bash
# 连接到 PostgreSQL 源端
docker-compose exec postgres-sgcc-source psql -U postgres -d sgcc_source

# 插入设备信息
INSERT INTO equipment_info (equipment_id, equipment_name, equipment_type, location, installation_date, manufacturer, model, rated_capacity, status) 
VALUES 
('EQ001', '变压器-001', 'TRANSFORMER', '北京市朝阳区', '2023-01-15', '华为', 'HW-T-500', 500.0, 'NORMAL'),
('EQ002', '开关-001', 'SWITCH', '北京市海淀区', '2023-02-20', '施耐德', 'SE-S-220', 220.0, 'NORMAL');

# 插入用电数据
INSERT INTO power_consumption (consumption_id, customer_id, equipment_id, consumption_time, active_power, reactive_power, voltage, current, power_factor) 
VALUES 
('PC001', 'CUST001', 'EQ001', NOW(), 450.5, 120.3, 220.0, 2.05, 0.95),
('PC002', 'CUST002', 'EQ002', NOW(), 180.2, 45.8, 220.0, 0.82, 0.97);
```

### 验证数据流

```bash
# 查看 Doris 中的数据
docker-compose exec doris-fe mysql -h127.0.0.1 -P9030 -uroot -e "
  USE sgcc_dw;
  SELECT COUNT(*) FROM ads_equipment_health_analysis;
  SELECT COUNT(*) FROM ads_customer_power_behavior_analysis;
"
```

## 🎯 下一步

1. **自定义监控**: 修改 Grafana 仪表板以适应您的业务需求
2. **扩展数据源**: 添加更多的 CDC 源表
3. **性能优化**: 根据数据量调整 Flink 并行度和 Doris 配置
4. **生产部署**: 配置高可用和数据备份策略

## 📞 获取帮助

- 查看完整文档: [README.md](../README.md)
- 运行验证脚本: `./scripts/verify_deployment.sh`
- 查看监控状态: `./scripts/monitor.sh`
- 检查服务日志: `docker-compose logs [service_name]`

---

🎉 **恭喜！您已成功部署 Fluss + Doris + Hive 架构！**