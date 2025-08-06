# Fluss 架构改进方案

## 1. 现有架构分析

### 1.1 当前架构概述

当前的 Fluss 架构是一个基于实时流处理的国网电力监控系统，采用了分层数据架构设计：

- **数据源层**：PostgreSQL 源数据库，包含 5 个核心业务表
- **流处理层**：Fluss + Flink 实时流处理引擎
- **数据湖层**：Paimon 数据湖存储
- **目标层**：PostgreSQL 目标数据库，存储 ADS 层分析结果
- **可视化层**：Grafana 监控大屏

### 1.2 核心组件分析

#### 数据源端 (PostgreSQL Source)
- **设备信息表** (equipment_info)：电力设备基础信息
- **客户信息表** (customer_info)：用电客户基本信息
- **用电数据表** (power_consumption)：实时用电量和电能质量数据
- **设备状态表** (equipment_status)：设备运行状态和健康监测
- **告警记录表** (alert_records)：系统告警和故障记录

#### 流处理层
- **Fluss Coordinator**：协调服务，管理元数据和集群状态
- **Fluss Tablet Server**：数据存储和处理节点
- **Flink JobManager**：作业管理和调度
- **Flink TaskManager**：任务执行节点

#### 目标端 (PostgreSQL Sink)
- **实时监控大屏指标表**：系统关键指标
- **设备健康度分析表**：设备状态分析结果
- **客户用电行为分析表**：用电模式分析
- **告警统计分析表**：告警趋势统计
- **电力质量分析表**：电能质量评估
- **风险评估汇总表**：综合风险分析
- **能效分析表**：能源效率评估

### 1.3 现有架构优势

1. **实时性强**：基于 Fluss 的流处理架构，支持毫秒级数据处理
2. **扩展性好**：分布式架构，支持水平扩展
3. **数据一致性**：Fluss 提供强一致性保证
4. **容错能力**：支持故障恢复和数据重放

### 1.4 现有架构痛点

1. **OLAP 性能限制**：PostgreSQL 作为目标端，在大规模分析查询场景下性能不足
2. **元数据管理问题**：Flink SQL CLI 会话关闭后，CDC 和 Sink Catalog 元数据丢失
3. **存储成本高**：PostgreSQL 存储成本相对较高，不适合大规模历史数据存储
4. **分析能力受限**：缺乏专业的 OLAP 引擎支持复杂分析查询

## 2. 改进架构设计

### 2.1 目标架构概述

改进后的架构将保持数据源端不变，引入 Apache Doris 作为新的目标端，并增加 Hive Metastore 来解决元数据管理问题：

```mermaid
graph TD
    A[PostgreSQL Source] --> B[Flink CDC Connector]
    B --> C[Fluss Stream Storage]
    C --> D[Flink Stream Processing]
    D --> E[Apache Doris]
    D --> F[Paimon Data Lake]
    
    G[Hive Metastore] --> H[Flink SQL CLI]
    H --> D
    
    E --> I[Grafana Dashboard]
    F --> I
    
    subgraph "数据源层"
        A
    end
    
    subgraph "流处理层"
        B
        C
        D
        H
    end
    
    subgraph "元数据管理"
        G
    end
    
    subgraph "存储层"
        E
        F
    end
    
    subgraph "应用层"
        I
    end
```

### 2.2 核心改进点

#### 2.2.1 目标端替换：PostgreSQL → Apache Doris

**选择 Doris 的原因：**
- **高性能 OLAP**：MPP 架构，支持复杂分析查询
- **实时写入**：支持高并发实时数据写入
- **列式存储**：压缩比高，查询性能优异
- **SQL 兼容**：完全兼容 MySQL 协议，迁移成本低
- **成本效益**：存储和计算成本相比传统数据库显著降低

#### 2.2.2 元数据管理：增加 Hive Metastore

**解决的问题：**
- Flink SQL CLI 会话关闭后元数据丢失
- CDC Catalog 和 Doris Sink Catalog 持久化存储
- 多会话间元数据共享

**实现方案：**
- 部署独立的 Hive Metastore 服务
- 配置 Flink 使用 Hive Catalog 作为默认 Catalog
- 在 Hive Catalog 中注册 CDC 源表和 Doris 目标表

#### 2.2.3 保持 Fluss Catalog 不变

**原因：**
- Fluss 自带元数据管理功能
- 负责管理 Fluss 内部表结构和分区信息
- 与 Hive Metastore 职责不重叠，各司其职

### 2.3 技术架构详细设计

#### 2.3.1 数据流架构

```mermaid
sequenceDiagram
    participant PG as PostgreSQL Source
    participant CDC as Flink CDC
    participant Fluss as Fluss Storage
    participant Flink as Flink Processing
    participant Doris as Apache Doris
    participant HMS as Hive Metastore
    
    PG->>CDC: WAL 日志变更
    CDC->>Fluss: 写入流数据
    Fluss->>Flink: 流数据处理
    HMS->>Flink: 提供元数据信息
    Flink->>Doris: 写入分析结果
    Flink->>HMS: 更新表元数据
```

#### 2.3.2 组件部署架构

**新增组件：**
1. **Apache Doris 集群**
   - Frontend (FE) 节点：元数据管理和查询协调
   - Backend (BE) 节点：数据存储和计算
   
2. **Hive Metastore 服务**
   - Metastore 服务进程
   - MySQL 元数据存储

**保持不变的组件：**
- PostgreSQL Source
- Fluss Coordinator & Tablet Server
- Flink JobManager & TaskManager
- ZooKeeper

## 3. 技术选型说明

### 3.1 Apache Doris 技术特性

#### 3.1.1 架构优势
- **MPP 架构**：支持分布式并行计算
- **向量化执行**：SIMD 指令优化，查询性能提升 5-10 倍
- **智能物化视图**：自动维护，加速查询
- **多副本机制**：数据高可用保障

#### 3.1.2 数据模型支持
- **Aggregate 模型**：适合指标聚合场景
- **Unique 模型**：支持主键更新，适合维度表
- **Duplicate 模型**：适合明细数据存储

#### 3.1.3 实时写入能力
- **Stream Load**：支持高并发流式写入
- **Routine Load**：支持 Kafka 等消息队列接入
- **Flink Connector**：原生支持 Flink 写入

### 3.2 Hive Metastore 集成方案

#### 3.2.1 元数据管理范围
- **CDC 源表定义**：PostgreSQL 表结构映射
- **Doris 目标表定义**：分析表结构定义
- **表分区信息**：时间分区和业务分区
- **数据血缘关系**：表间依赖关系

#### 3.2.2 Flink Catalog 配置
```sql
-- 创建 Hive Catalog
CREATE CATALOG hive_catalog WITH (
    'type' = 'hive',
    'default-database' = 'sgcc_dw',
    'hive-conf-dir' = '/opt/hive/conf'
);

-- 设置为默认 Catalog
USE CATALOG hive_catalog;
```

## 4. 实施方案

### 4.1 实施阶段规划

#### 阶段一：环境准备 (1-2 周)
1. **Doris 集群部署**
   - 部署 3 个 FE 节点 (高可用)
   - 部署 6 个 BE 节点 (计算存储)
   - 配置负载均衡和监控

2. **Hive Metastore 部署**
   - 部署 MySQL 元数据库
   - 部署 Hive Metastore 服务
   - 配置高可用和备份

#### 阶段二：数据模型设计 (1 周)
1. **Doris 表结构设计**
   - 根据现有 ADS 层表结构设计 Doris 表
   - 选择合适的数据模型和分区策略
   - 设计索引和物化视图

2. **元数据注册**
   - 在 Hive Metastore 中注册源表和目标表
   - 配置表分区和数据类型映射

#### 阶段三：数据管道开发 (2-3 周)
1. **Flink 作业开发**
   - 开发 CDC 到 Doris 的数据管道
   - 实现数据转换和清洗逻辑
   - 添加数据质量检查

2. **配置管理**
   - 更新 Flink 配置使用 Hive Catalog
   - 配置 Doris Connector 参数
   - 设置检查点和容错机制

#### 阶段四：测试验证 (1-2 周)
1. **功能测试**
   - 数据写入测试
   - 查询性能测试
   - 故障恢复测试

2. **性能调优**
   - Doris 参数调优
   - Flink 并行度调整
   - 网络和存储优化

#### 阶段五：生产部署 (1 周)
1. **灰度发布**
   - 部分表先切换到新架构
   - 监控数据一致性和性能

2. **全量切换**
   - 所有表切换到 Doris
   - 下线旧的 PostgreSQL Sink

### 4.2 风险控制措施

#### 4.2.1 数据一致性保障
- **双写机制**：切换期间同时写入 PostgreSQL 和 Doris
- **数据校验**：定期对比两端数据一致性
- **回滚方案**：保留原有架构作为备用方案

#### 4.2.2 性能风险控制
- **压力测试**：提前进行大规模数据写入测试
- **监控告警**：设置关键指标监控和告警
- **容量规划**：预留足够的计算和存储资源

#### 4.2.3 运维风险控制
- **文档完善**：编写详细的运维手册
- **人员培训**：对运维人员进行 Doris 培训
- **应急预案**：制定故障应急处理流程

### 4.3 成本效益分析

#### 4.3.1 成本分析
**硬件成本：**
- Doris 集群：9 台服务器 (3 FE + 6 BE)
- Hive Metastore：2 台服务器 (主备)
- 总计：约 11 台服务器

**软件成本：**
- Apache Doris：开源免费
- Hive Metastore：开源免费
- 运维成本：需要额外的 Doris 运维技能

#### 4.3.2 效益分析
**性能提升：**
- 查询性能提升 5-10 倍
- 存储压缩比提升 3-5 倍
- 并发查询能力提升 10 倍以上

**运维效益：**
- 减少存储成本 60-70%
- 提升数据分析效率
- 支持更复杂的业务分析需求

## 5. 监控和运维

### 5.1 监控指标

#### 5.1.1 Doris 集群监控
- **系统指标**：CPU、内存、磁盘、网络使用率
- **服务指标**：查询 QPS、写入 TPS、查询延迟
- **数据指标**：数据量、压缩比、副本状态

#### 5.1.2 数据管道监控
- **Flink 作业状态**：作业运行状态、检查点成功率
- **数据延迟**：端到端数据延迟监控
- **数据质量**：数据完整性和准确性检查

### 5.2 运维自动化

#### 5.2.1 部署自动化
- 使用 Docker Compose 或 Kubernetes 部署
- 配置自动化脚本和模板
- 实现一键部署和扩容

#### 5.2.2 监控自动化
- 集成 Prometheus + Grafana 监控
- 配置自动告警和通知
- 实现故障自动恢复

## 6. 总结

本改进方案通过引入 Apache Doris 和 Hive Metastore，在保持现有架构稳定性的基础上，显著提升了系统的 OLAP 性能和元数据管理能力。主要改进包括：

1. **性能提升**：Doris 的 MPP 架构和列式存储大幅提升查询性能
2. **成本优化**：降低存储成本，提高资源利用率
3. **元数据管理**：Hive Metastore 解决会话丢失问题
4. **扩展性增强**：支持更大规模的数据处理和分析

该方案具有较高的技术可行性和业务价值，建议按照分阶段实施计划逐步推进。