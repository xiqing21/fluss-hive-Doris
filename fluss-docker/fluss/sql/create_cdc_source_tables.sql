-- =====================================================
-- PostgreSQL CDC 源表注册脚本
-- 功能：在 Hive Catalog 中注册 PostgreSQL CDC 源表
-- 版本：v1.0
-- 创建时间：2024-01-15
-- =====================================================

-- 确保使用 Hive Catalog
USE CATALOG hive_catalog;
USE sgcc_dw;

-- =====================================================
-- 1. 设备信息表 CDC 源
-- =====================================================
CREATE TABLE IF NOT EXISTS equipment_info_cdc (
    equipment_id STRING COMMENT '设备编号',
    equipment_name STRING COMMENT '设备名称',
    equipment_type STRING COMMENT '设备类型',
    location STRING COMMENT '设备位置',
    voltage_level INT COMMENT '电压等级',
    capacity DECIMAL(10,2) COMMENT '设备容量',
    manufacturer STRING COMMENT '制造商',
    install_date DATE COMMENT '安装日期',
    status STRING COMMENT '设备状态',
    created_at TIMESTAMP(3) COMMENT '创建时间',
    updated_at TIMESTAMP(3) COMMENT '更新时间',
    PRIMARY KEY (equipment_id) NOT ENFORCED
) WITH (
    'connector' = 'postgres-cdc',
    'hostname' = 'postgres-sgcc-source',
    'port' = '5432',
    'username' = 'sgcc_user',
    'password' = 'sgcc_pass_2024',
    'database-name' = 'sgcc_source_db',
    'schema-name' = 'public',
    'table-name' = 'equipment_info',
    'slot.name' = 'equipment_info_slot',
    'scan.startup.mode' = 'initial',
    'debezium.snapshot.mode' = 'initial',
    'debezium.slot.drop.on.stop' = 'false'
);

-- =====================================================
-- 2. 客户信息表 CDC 源
-- =====================================================
CREATE TABLE IF NOT EXISTS customer_info_cdc (
    customer_id STRING COMMENT '客户编号',
    customer_name STRING COMMENT '客户名称',
    customer_type STRING COMMENT '客户类型',
    contact_person STRING COMMENT '联系人',
    contact_phone STRING COMMENT '联系电话',
    address STRING COMMENT '客户地址',
    contract_capacity DECIMAL(10,2) COMMENT '合同容量',
    voltage_level INT COMMENT '电压等级',
    tariff_type STRING COMMENT '电价类型',
    status STRING COMMENT '客户状态',
    created_at TIMESTAMP(3) COMMENT '创建时间',
    updated_at TIMESTAMP(3) COMMENT '更新时间',
    PRIMARY KEY (customer_id) NOT ENFORCED
) WITH (
    'connector' = 'postgres-cdc',
    'hostname' = 'postgres-sgcc-source',
    'port' = '5432',
    'username' = 'sgcc_user',
    'password' = 'sgcc_pass_2024',
    'database-name' = 'sgcc_source_db',
    'schema-name' = 'public',
    'table-name' = 'customer_info',
    'slot.name' = 'customer_info_slot',
    'scan.startup.mode' = 'initial',
    'debezium.snapshot.mode' = 'initial',
    'debezium.slot.drop.on.stop' = 'false'
);

-- =====================================================
-- 3. 用电数据表 CDC 源
-- =====================================================
CREATE TABLE IF NOT EXISTS power_consumption_cdc (
    consumption_id BIGINT COMMENT '用电记录ID',
    customer_id STRING COMMENT '客户编号',
    equipment_id STRING COMMENT '设备编号',
    record_time TIMESTAMP(3) COMMENT '记录时间',
    active_power DECIMAL(10,4) COMMENT '有功功率',
    reactive_power DECIMAL(10,4) COMMENT '无功功率',
    voltage_a DECIMAL(8,2) COMMENT 'A相电压',
    voltage_b DECIMAL(8,2) COMMENT 'B相电压',
    voltage_c DECIMAL(8,2) COMMENT 'C相电压',
    current_a DECIMAL(8,2) COMMENT 'A相电流',
    current_b DECIMAL(8,2) COMMENT 'B相电流',
    current_c DECIMAL(8,2) COMMENT 'C相电流',
    power_factor DECIMAL(4,3) COMMENT '功率因数',
    frequency DECIMAL(5,2) COMMENT '频率',
    energy_consumption DECIMAL(12,4) COMMENT '累计电量',
    created_at TIMESTAMP(3) COMMENT '创建时间',
    PRIMARY KEY (consumption_id) NOT ENFORCED
) WITH (
    'connector' = 'postgres-cdc',
    'hostname' = 'postgres-sgcc-source',
    'port' = '5432',
    'username' = 'sgcc_user',
    'password' = 'sgcc_pass_2024',
    'database-name' = 'sgcc_source_db',
    'schema-name' = 'public',
    'table-name' = 'power_consumption',
    'slot.name' = 'power_consumption_slot',
    'scan.startup.mode' = 'initial',
    'debezium.snapshot.mode' = 'initial',
    'debezium.slot.drop.on.stop' = 'false'
);

-- =====================================================
-- 4. 设备状态表 CDC 源
-- =====================================================
CREATE TABLE IF NOT EXISTS equipment_status_cdc (
    status_id BIGINT COMMENT '状态记录ID',
    equipment_id STRING COMMENT '设备编号',
    status_time TIMESTAMP(3) COMMENT '状态时间',
    operating_status STRING COMMENT '运行状态',
    temperature DECIMAL(5,2) COMMENT '温度',
    pressure DECIMAL(8,2) COMMENT '压力',
    vibration DECIMAL(6,2) COMMENT '振动',
    oil_level DECIMAL(5,2) COMMENT '油位',
    insulation_resistance DECIMAL(8,2) COMMENT '绝缘电阻',
    load_rate DECIMAL(5,2) COMMENT '负载率',
    efficiency DECIMAL(5,2) COMMENT '效率',
    health_score DECIMAL(5,2) COMMENT '健康度评分',
    risk_level STRING COMMENT '风险等级',
    created_at TIMESTAMP(3) COMMENT '创建时间',
    PRIMARY KEY (status_id) NOT ENFORCED
) WITH (
    'connector' = 'postgres-cdc',
    'hostname' = 'postgres-sgcc-source',
    'port' = '5432',
    'username' = 'sgcc_user',
    'password' = 'sgcc_pass_2024',
    'database-name' = 'sgcc_source_db',
    'schema-name' = 'public',
    'table-name' = 'equipment_status',
    'slot.name' = 'equipment_status_slot',
    'scan.startup.mode' = 'initial',
    'debezium.snapshot.mode' = 'initial',
    'debezium.slot.drop.on.stop' = 'false'
);

-- =====================================================
-- 5. 告警记录表 CDC 源
-- =====================================================
CREATE TABLE IF NOT EXISTS alert_records_cdc (
    alert_id BIGINT COMMENT '告警ID',
    equipment_id STRING COMMENT '设备编号',
    customer_id STRING COMMENT '客户编号',
    alert_type STRING COMMENT '告警类型',
    alert_level STRING COMMENT '告警级别',
    alert_title STRING COMMENT '告警标题',
    alert_description STRING COMMENT '告警描述',
    alert_time TIMESTAMP(3) COMMENT '告警时间',
    alert_value DECIMAL(10,4) COMMENT '告警数值',
    threshold_value DECIMAL(10,4) COMMENT '阈值',
    status STRING COMMENT '处理状态',
    acknowledged_by STRING COMMENT '确认人',
    acknowledged_at TIMESTAMP(3) COMMENT '确认时间',
    resolved_by STRING COMMENT '解决人',
    resolved_at TIMESTAMP(3) COMMENT '解决时间',
    resolution_notes STRING COMMENT '解决备注',
    created_at TIMESTAMP(3) COMMENT '创建时间',
    updated_at TIMESTAMP(3) COMMENT '更新时间',
    PRIMARY KEY (alert_id) NOT ENFORCED
) WITH (
    'connector' = 'postgres-cdc',
    'hostname' = 'postgres-sgcc-source',
    'port' = '5432',
    'username' = 'sgcc_user',
    'password' = 'sgcc_pass_2024',
    'database-name' = 'sgcc_source_db',
    'schema-name' = 'public',
    'table-name' = 'alert_records',
    'slot.name' = 'alert_records_slot',
    'scan.startup.mode' = 'initial',
    'debezium.snapshot.mode' = 'initial',
    'debezium.slot.drop.on.stop' = 'false'
);

-- =====================================================
-- 6. 显示创建结果
-- =====================================================

-- 显示所有表
SHOW TABLES;

-- 显示表结构
DESCRIBE equipment_info_cdc;
DESCRIBE customer_info_cdc;
DESCRIBE power_consumption_cdc;
DESCRIBE equipment_status_cdc;
DESCRIBE alert_records_cdc;

SELECT 'PostgreSQL CDC 源表注册完成！' as result;