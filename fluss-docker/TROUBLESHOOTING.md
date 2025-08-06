# 故障排查指南

## 🔍 常见问题诊断

### 1. 服务启动问题

#### 问题：容器启动失败

**症状**:
- `docker-compose ps` 显示服务状态为 `Exit`
- 服务无法访问

**诊断步骤**:

```bash
# 1. 查看服务状态
docker-compose ps

# 2. 查看失败服务的日志
docker-compose logs [service_name]

# 3. 检查端口占用
netstat -tulpn | grep -E '(8081|8030|3000|5432|5433|9083|2181)'

# 4. 检查系统资源
free -h
df -h
```

**解决方案**:

```bash
# 方案1: 重启服务
docker-compose restart [service_name]

# 方案2: 完全重新部署
docker-compose down
docker system prune -f
./deploy.sh

# 方案3: 释放端口（如果端口被占用）
sudo lsof -ti:[port] | xargs sudo kill -9
```

#### 问题：内存不足

**症状**:
- 服务启动后立即退出
- 日志显示 `OutOfMemoryError`

**解决方案**:

```bash
# 1. 检查可用内存
free -h

# 2. 调整服务内存配置（编辑 docker-compose.yml）
# 减少以下服务的内存分配：
# - jobmanager: JOB_MANAGER_RPC_ADDRESS
# - taskmanager: TASK_MANAGER_MEMORY_PROCESS_SIZE
# - doris-fe: JAVA_OPTS

# 3. 重启服务
docker-compose down
docker-compose up -d
```

### 2. JAR 包问题

#### 问题：连接器 JAR 包缺失

**症状**:
- Flink 作业提交失败
- 错误信息包含 `ClassNotFoundException`

**诊断步骤**:

```bash
# 1. 验证 JAR 包
./scripts/verify_jars.sh

# 2. 检查 JAR 包目录
ls -la ./fluss/jars/

# 3. 检查 JAR 包大小
du -sh ./fluss/jars/*
```

**解决方案**:

```bash
# 1. 重新下载 JAR 包
./scripts/download_jars.sh

# 2. 验证下载结果
./scripts/verify_jars.sh

# 3. 重启 Flink 服务
docker-compose restart jobmanager taskmanager-1 taskmanager-2
```

### 3. 数据库连接问题

#### 问题：PostgreSQL 连接失败

**症状**:
- CDC 作业无法启动
- 错误信息包含 `Connection refused`

**诊断步骤**:

```bash
# 1. 检查 PostgreSQL 服务状态
docker-compose ps postgres-sgcc-source postgres-sgcc-sink

# 2. 测试数据库连接
docker-compose exec postgres-sgcc-source pg_isready -U postgres
docker-compose exec postgres-sgcc-sink pg_isready -U postgres

# 3. 检查网络连通性
docker-compose exec jobmanager nc -z postgres-sgcc-source 5432
docker-compose exec jobmanager nc -z postgres-sgcc-sink 5432
```

**解决方案**:

```bash
# 1. 重启 PostgreSQL 服务
docker-compose restart postgres-sgcc-source postgres-sgcc-sink

# 2. 检查数据库初始化
docker-compose logs postgres-sgcc-source | grep -i "database system is ready"

# 3. 手动连接测试
docker-compose exec postgres-sgcc-source psql -U postgres -c "\l"
```

#### 问题：Doris 连接失败

**症状**:
- 数据无法写入 Doris
- Flink 作业显示 Sink 错误

**诊断步骤**:

```bash
# 1. 检查 Doris 服务状态
curl -s http://localhost:8030/api/show_proc?path=/

# 2. 检查 Doris 集群状态
curl -s http://localhost:8030/api/show_proc?path=/frontends
curl -s http://localhost:8030/api/show_proc?path=/backends

# 3. 测试 Doris 连接
docker-compose exec doris-fe mysql -h127.0.0.1 -P9030 -uroot -e "SHOW DATABASES;"
```

**解决方案**:

```bash
# 1. 重启 Doris 集群
docker-compose restart doris-fe doris-be-1 doris-be-2

# 2. 等待集群完全启动
sleep 60

# 3. 验证集群状态
curl -s http://localhost:8030/api/show_proc?path=/backends | grep "Alive"
```

### 4. Flink 作业问题

#### 问题：作业提交失败

**症状**:
- SQL 执行报错
- 作业状态显示 `FAILED`

**诊断步骤**:

```bash
# 1. 检查 Flink 集群状态
curl -s http://localhost:8081/overview

# 2. 查看 JobManager 日志
docker-compose logs jobmanager | tail -50

# 3. 查看 TaskManager 日志
docker-compose logs taskmanager-1 | tail -50

# 4. 检查 SQL 客户端
docker-compose exec sql-client bash -c "sql-client.sh -e 'SHOW CATALOGS;'"
```

**解决方案**:

```bash
# 1. 重启 Flink 集群
docker-compose restart jobmanager taskmanager-1 taskmanager-2

# 2. 等待集群启动
sleep 30

# 3. 重新提交作业
docker-compose exec sql-client bash
# 在客户端中重新执行 SQL 脚本
```

#### 问题：作业运行中断

**症状**:
- 作业状态从 `RUNNING` 变为 `FAILED`
- 数据处理停止

**诊断步骤**:

```bash
# 1. 查看作业异常信息
# 访问 http://localhost:8081，点击失败的作业查看详细错误

# 2. 检查检查点
docker-compose logs jobmanager | grep -i checkpoint

# 3. 检查资源使用
docker stats
```

**解决方案**:

```bash
# 1. 从最近的检查点恢复作业
# 在 Flink Web UI 中点击 "Restart" 按钮

# 2. 如果无法恢复，重新提交作业
docker-compose exec sql-client bash -c "
  sql-client.sh -f /opt/flink/sql/cdc_to_doris_dataflow.sql
"
```

### 5. 监控和可视化问题

#### 问题：Grafana 无法访问

**症状**:
- http://localhost:3000 无法打开
- 登录失败

**诊断步骤**:

```bash
# 1. 检查 Grafana 服务状态
docker-compose ps grafana

# 2. 查看 Grafana 日志
docker-compose logs grafana

# 3. 检查端口
netstat -tulpn | grep 3000
```

**解决方案**:

```bash
# 1. 重启 Grafana
docker-compose restart grafana

# 2. 重置 Grafana 配置
docker-compose down
docker volume rm fluss-docker_grafana-storage
docker-compose up -d grafana

# 3. 使用默认凭据登录
# 用户名: admin
# 密码: admin
```

#### 问题：监控数据不显示

**症状**:
- Grafana 仪表板显示 "No data"
- 数据源连接失败

**诊断步骤**:

```bash
# 1. 测试 Doris 连接
curl -s http://localhost:8030/api/show_proc?path=/

# 2. 检查 Doris 数据
docker-compose exec doris-fe mysql -h127.0.0.1 -P9030 -uroot -e "
  USE sgcc_dw;
  SHOW TABLES;
  SELECT COUNT(*) FROM ads_equipment_health_analysis;
"

# 3. 验证数据源配置
# 在 Grafana 中检查数据源设置
```

**解决方案**:

```bash
# 1. 重新配置数据源
# 在 Grafana 中删除并重新添加 Doris 数据源

# 2. 确保数据流正常运行
./scripts/verify_deployment.sh

# 3. 重新导入仪表板
# 删除现有仪表板，重新导入配置文件
```

## 🛠️ 高级故障排查

### 网络问题诊断

```bash
# 1. 检查 Docker 网络
docker network ls
docker network inspect fluss-sgcc-network

# 2. 测试容器间连通性
docker-compose exec jobmanager ping postgres-sgcc-source
docker-compose exec jobmanager ping doris-fe
docker-compose exec jobmanager ping hive-metastore

# 3. 检查端口映射
docker-compose port jobmanager 8081
docker-compose port doris-fe 8030
```

### 性能问题诊断

```bash
# 1. 检查资源使用
docker stats --no-stream

# 2. 检查磁盘 I/O
iostat -x 1 5

# 3. 检查网络流量
iftop -i docker0

# 4. 分析 Flink 指标
# 访问 http://localhost:8081/metrics
```

### 数据一致性检查

```bash
# 1. 比较源端和目标端数据量
echo "源端数据量:"
docker-compose exec postgres-sgcc-source psql -U postgres -d sgcc_source -c "
  SELECT 'equipment_info' as table_name, COUNT(*) as count FROM equipment_info
  UNION ALL
  SELECT 'power_consumption', COUNT(*) FROM power_consumption;
"

echo "目标端数据量:"
docker-compose exec doris-fe mysql -h127.0.0.1 -P9030 -uroot -e "
  USE sgcc_dw;
  SELECT 'ads_equipment_health_analysis' as table_name, COUNT(*) as count FROM ads_equipment_health_analysis
  UNION ALL
  SELECT 'ads_customer_power_behavior_analysis', COUNT(*) FROM ads_customer_power_behavior_analysis;
"

# 2. 检查数据延迟
# 在 Flink Web UI 中查看作业的 Lag 指标
```

## 📋 故障排查清单

### 部署前检查

- [ ] Docker 版本 >= 20.10
- [ ] Docker Compose 版本 >= 2.0
- [ ] 可用内存 >= 8GB
- [ ] 可用磁盘空间 >= 20GB
- [ ] 端口 8081, 8030, 3000, 5432, 5433 未被占用

### 部署后检查

- [ ] 所有容器状态为 "Up"
- [ ] JAR 包验证通过
- [ ] 数据库连接正常
- [ ] Flink 集群状态正常
- [ ] Doris 集群状态正常
- [ ] Web UI 可以访问

### 作业运行检查

- [ ] CDC 源表创建成功
- [ ] Doris 目标表创建成功
- [ ] 数据流作业提交成功
- [ ] 作业状态为 "RUNNING"
- [ ] 数据正常流转
- [ ] 监控指标正常

## 🆘 获取帮助

### 收集诊断信息

```bash
# 生成完整的诊断报告
./scripts/verify_deployment.sh > diagnosis_report.txt

# 收集所有服务日志
mkdir -p logs
docker-compose logs > logs/all_services.log
docker-compose logs jobmanager > logs/jobmanager.log
docker-compose logs doris-fe > logs/doris-fe.log
docker-compose logs postgres-sgcc-source > logs/postgres-source.log

# 收集系统信息
echo "=== System Info ===" > logs/system_info.txt
uname -a >> logs/system_info.txt
docker --version >> logs/system_info.txt
docker-compose --version >> logs/system_info.txt
free -h >> logs/system_info.txt
df -h >> logs/system_info.txt
```

### 联系支持

在寻求帮助时，请提供：

1. 问题的详细描述
2. 错误信息和日志
3. 系统环境信息
4. 已尝试的解决方案
5. 诊断报告文件

---

💡 **提示**: 大多数问题可以通过重启相关服务或重新部署来解决。如果问题持续存在，请按照上述步骤进行系统性的诊断。