#!/bin/bash
# =====================================================
# Hive Metastore 启动脚本
# 功能：初始化和启动 Hive Metastore 服务
# 版本：v1.0
# 创建时间：2024-01-15
# =====================================================

set -e

echo "=== Hive Metastore 启动脚本开始执行 ==="

# 等待 MySQL 数据库启动
echo "等待 MySQL 数据库启动..."
while ! nc -z hive-metastore-db 3306; do
  echo "MySQL 数据库尚未就绪，等待 5 秒..."
  sleep 5
done
echo "MySQL 数据库已就绪！"

# 设置环境变量
export JAVA_HOME=${JAVA_HOME:-/usr/lib/jvm/java-8-openjdk-amd64}
export HIVE_HOME=${HIVE_HOME:-/opt/hive}
export HADOOP_HOME=${HADOOP_HOME:-/opt/hadoop}
export HADOOP_CONF_DIR=${HADOOP_CONF_DIR:-/opt/hadoop/etc/hadoop}
export HIVE_CONF_DIR=${HIVE_CONF_DIR:-/opt/hive/conf}

# 创建必要的目录
echo "创建必要的目录..."
mkdir -p /opt/hive/data/warehouse
mkdir -p /opt/hive/logs
mkdir -p /tmp/hive

# 设置权限
chmod 755 /opt/hive/data/warehouse
chmod 755 /opt/hive/logs
chmod 777 /tmp/hive

# 复制配置文件
echo "复制配置文件..."
if [ -f "/docker-entrypoint-initdb.d/hive-site.xml" ]; then
  cp /docker-entrypoint-initdb.d/hive-site.xml $HIVE_CONF_DIR/
  echo "hive-site.xml 配置文件已复制"
fi

# 初始化 Schema（如果需要）
echo "检查并初始化 Metastore Schema..."
if ! $HIVE_HOME/bin/schematool -dbType mysql -info > /dev/null 2>&1; then
  echo "初始化 Metastore Schema..."
  $HIVE_HOME/bin/schematool -dbType mysql -initSchema
  if [ $? -eq 0 ]; then
    echo "Metastore Schema 初始化成功！"
  else
    echo "Metastore Schema 初始化失败！"
    exit 1
  fi
else
  echo "Metastore Schema 已存在，跳过初始化"
fi

# 验证 Schema
echo "验证 Metastore Schema..."
$HIVE_HOME/bin/schematool -dbType mysql -info
if [ $? -eq 0 ]; then
  echo "Metastore Schema 验证成功！"
else
  echo "Metastore Schema 验证失败！"
  exit 1
fi

# 启动 Metastore 服务
echo "启动 Hive Metastore 服务..."
echo "服务将在端口 9083 上启动"
echo "日志文件位置: /opt/hive/logs/hive-metastore.log"

# 启动服务并输出日志
exec $HIVE_HOME/bin/hive --service metastore \
  --hiveconf hive.log.dir=/opt/hive/logs \
  --hiveconf hive.log.file=hive-metastore.log \
  --hiveconf hive.root.logger=INFO,console