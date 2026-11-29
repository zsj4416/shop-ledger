# 部署说明（DEPLOY.md）

本文档描述如何从零把「小店账本」部署到一台只装了 JDK、Maven、MySQL 和 Tomcat 的机器上。
按顺序执行即可，不需要 IntelliJ IDEA。

---

## 1. 环境前提

| 组件 | 版本要求 | 本文验证环境 |
| --- | --- | --- |
| 操作系统 | macOS / Linux | macOS 15.8.1（Apple Silicon） |
| JDK | 8 或 11（必须带 javac） | Oracle JDK 1.8.0_503 |
| Maven | 3.8 及以上 | Apache Maven 3.9.16 |
| MySQL | 8.0 及以上 | MySQL 8.0.40 |
| Tomcat | 9.0.x（**不能用 10.x**） | Apache Tomcat 9.0.122 |

> ⚠️ 本项目使用 JavaEE8（`javax.servlet.*`），只能跑在 Tomcat 9 上。
> Tomcat 10 起改用 `jakarta.*` 命名空间，部署后会报
> `java.lang.NoClassDefFoundError: javax/servlet/...`。

检查命令：

```bash
java -version          # 输出 1.8.x 或 11.x
mvn -v                 # 输出 Apache Maven 3.8+，且 Java version: 1.8.x / 11.x
${CATALINA_HOME}/bin/version.sh   # 输出 Server version: Apache Tomcat/9.0.x
```

如果机器上有多个 JDK，请显式设置 `JAVA_HOME`，否则 Maven 可能选到高版本 JDK，
编译时 `source/target 1.8` 会报 `无效的目标发行版`：

```bash
export JAVA_HOME=/Library/Java/JavaVirtualMachines/jdk-1.8.jdk/Contents/Home
```

---

## 2. 获取代码

```bash
git clone https://github.com/zsj4416/shop-ledger.git
cd shop-ledger
```

---

## 3. 初始化数据库

`database/init.sql` 负责创建数据库、应用账号和授权。执行前先改密码：

```bash
# 1) 把文件里的 CHANGE_ME 换成你自己的密码（两处账号定义 + 授权语句前）
vim database/init.sql

# 2) 用 MySQL 管理员账号执行
mysql -uroot -p < database/init.sql
```

脚本会创建：

- 数据库 `shop_ledger`（`utf8mb4` / `utf8mb4_unicode_ci`）
- 账号 `shop_ledger_app`@`localhost` 与 `@127.0.0.1`
- 该账号对 `shop_ledger.*` 的增删改查与建表权限

表的 DDL 由应用启动时自动执行（`src/main/resources/schema.sql`），
也可以手动导入：

```bash
mysql -ushop_ledger_app -p shop_ledger < src/main/resources/schema.sql
```

首次启动会自动写入演示数据（默认管理员 `admin` / `admin123`）。

---

## 4. 配置数据库连接

复制模板并填入第 3 步设置的密码：

```bash
cp src/main/resources/db.properties.example src/main/resources/db.properties
vim src/main/resources/db.properties
```

```properties
jdbc.url=jdbc:mysql://localhost:3306/shop_ledger?useUnicode=true&characterEncoding=utf8&serverTimezone=Asia/Shanghai&useSSL=false&allowPublicKeyRetrieval=true
jdbc.username=shop_ledger_app
jdbc.password=你的密码
```

> `db.properties` 已被 `.gitignore` 排除，不要提交真实密码。
> MySQL 8 默认使用 `caching_sha2_password` 认证，连接串里的
> `allowPublicKeyRetrieval=true&useSSL=false` 是本地免 SSL 连接所必需的。

---

## 5. 构建 WAR

```bash
mvn clean package -DskipTests
```

产物：`target/shop-ledger.war`（约 5.3 MB）。

确认 `WEB-INF/lib` 里 **没有** `javax.servlet-api-*.jar`——它必须是 `provided`，
由 Tomcat 提供；打进去会导致类加载冲突。

```bash
unzip -l target/shop-ledger.war | grep -E "servlet-api|jstl|mysql|Hikari"
```

期望只看到 `jstl-1.2.jar`、`mysql-connector-j-8.0.33.jar`、`HikariCP-4.0.3.jar` 等。

---

## 6. 部署到 Tomcat 9

```bash
export CATALINA_HOME=/path/to/apache-tomcat-9.0.122

# 停掉旧实例（如果开着）
${CATALINA_HOME}/bin/shutdown.sh 2>/dev/null || true

# 拷贝 WAR
cp target/shop-ledger.war ${CATALINA_HOME}/webapps/

# 启动
${CATALINA_HOME}/bin/startup.sh

# 观察日志，等待出现部署完成
tail -f ${CATALINA_HOME}/logs/catalina.out
```

日志中应出现（毫秒数随机器不同）：

```
信息 [main] org.apache.catalina.startup.HostConfig.deployWAR
  web应用程序存档文件[.../webapps/shop-ledger.war]的部署已在[666]ms内完成
信息 [main] org.apache.catalina.startup.Catalina.start [862]毫秒后服务器启动
INFO com.zaxxer.hikari.HikariDataSource - shop-ledger-pool - Start completed.
```

Tomcat 会自动把 WAR 解压成 `webapps/shop-ledger/`，上下文路径就是 `/shop-ledger`。

---

## 7. 验证

```bash
# 应用根路径应 302 跳到登录页
curl -i http://localhost:8080/shop-ledger/

# 登录页应 200
curl -o /dev/null -w "%{http_code}\n" http://localhost:8080/shop-ledger/login

# 用演示账号登录，应 302 到 /dashboard
curl -i -X POST http://localhost:8080/shop-ledger/login \
     -d "username=admin&password=admin123"
```

浏览器访问：<http://localhost:8080/shop-ledger/login>，用 `admin` / `admin123` 登录，
进入经营总览页即部署成功。

局域网内其他设备访问时，把 `localhost` 换成部署机的内网 IP，例如
`http://192.168.1.20:8080/shop-ledger/login`，并确认防火墙放行 8080。

---

## 8. 常见问题

**Q1：访问 `http://localhost:8080/` 返回 404（页面是 Tomcat 的 404，不是应用的 404）。**
Tomcat 根路径下没有应用。必须带上下文路径：`/shop-ledger/login`。

**Q2：启动日志出现 `ClassNotFoundException: com.mysql.cj.jdbc.Driver`。**
`mysql-connector-j` 的 scope 写成了 `provided`，打进 WAR 的 `WEB-INF/lib` 里没有驱动。
改回默认的 `runtime` 后重新 `mvn clean package`。

**Q3：启动日志出现 `NoClassDefFoundError: javax/servlet/Servlet` 或页面全部 500。**
用成了 Tomcat 10.x。换回 Tomcat 9.0.x；不要通过升级 Tomcat 来解决，那会要求把
整个项目的 `javax.*` 改成 `jakarta.*`，违反本课程的技术基线。

**Q4：`Communications link failure` 或 `Access denied for user 'shop_ledger_app'@'localhost'`。**
- 确认 MySQL 已启动：`mysqladmin -uroot -p ping`
- 确认 `db.properties` 里的密码与 `init.sql` 里一致
- 确认账号对 `127.0.0.1` 和 `localhost` 都建过（MySQL 会把两者视为不同 host）

**Q5：端口 8080 被占用，启动报 `Address already in use`。**
```bash
lsof -i :8080          # 找到占用进程
kill -9 <PID>
```
或修改 `conf/server.xml` 里的 `<Connector port="8080" ...>` 换端口。

**Q6：页面中文显示为乱码。**
确认三处编码一致：数据库 `utf8mb4`、连接串 `characterEncoding=utf8`、
响应头 `Content-Type: text/html;charset=UTF-8`（由 `EncodingFilter` 统一设置）。

---

## 9. 停止与清理

```bash
${CATALINA_HOME}/bin/shutdown.sh
rm -rf ${CATALINA_HOME}/webapps/shop-ledger ${CATALINA_HOME}/webapps/shop-ledger.war
```

重新部署时注意先删掉旧的解压目录，否则 Tomcat 可能继续使用缓存里的旧文件。
---

## 10. 健康检查与冒烟脚本

部署完成后不必打开浏览器，先打健康检查接口：

```bash
curl -s http://localhost:8080/shop-ledger/health
# {"status":"UP","db":"MySQL","context":"/shop-ledger","time":"2026-11-29 13:47:00"}
```

- `200` 表示应用与数据库都就绪；
- `503` 表示 Tomcat 起来了但数据库连不上，`db` 字段会给出异常类名与消息；
- 该接口已加入 `AuthFilter` 白名单，不需要登录。

也可以直接跑仓库里的冒烟脚本，它会依次检查健康检查、登录页和未登录跳转：

```bash
./scripts/smoke.sh
# PASS  健康检查  HTTP 200
# PASS  登录页    HTTP 200
# PASS  未登录跳转 HTTP 302
# 全部通过：http://localhost:8080/shop-ledger
```

换环境时把地址作为参数传入即可，例如部署在 Docker 里监听 8081：

```bash
./scripts/smoke.sh http://localhost:8081/shop-ledger
```

---

## 11. 用 Docker Compose 一键启动（可选）

仓库根目录提供 `Dockerfile` 与 `docker-compose.yml`，镜像基于 `tomcat:9.0-jdk8-temurin`，
MySQL 固定 `mysql:8.0`，应用端口映射到宿主机的 8081，数据库映射到 3307，避免与本机实例冲突。

```bash
mvn clean package -DskipTests          # 先构建 WAR，镜像只负责搬运
export SHOP_DB_PASSWORD='换成你自己的密码'
docker compose up -d --build
docker compose ps                      # 等 db 变成 healthy
./scripts/smoke.sh http://localhost:8081/shop-ledger
docker compose logs -f app             # 出问题时看这里
docker compose down -v                 # 连数据卷一起清掉
```

说明两点：

1. 容器里的数据库由 `mysql:8.0` 镜像首次启动时创建（`MYSQL_DATABASE` / `MYSQL_USER`），
   应用启动时会自己跑 `schema.sql`，因此**不需要**再执行 `database/init.sql`——
   那个脚本里写的是本地账号和密码，在容器里反而会冲突。
2. 连接参数通过 `SHOP_DB_URL` / `SHOP_DB_USERNAME` / `SHOP_DB_PASSWORD` 环境变量注入，
   镜像里没有明文密码；本地运行时这三个变量不存在，就退回读 `db.properties`。

---

## 12. 故障分支速查（F1–F5）

| 编号 | 现象 | 首查位置 | 处理 |
|---|---|---|---|
| F1 | 8080/8081 端口被占用，Tomcat 起不来或 compose 报 port is already allocated | `lsof -i :8080`、`docker ps` | 释放端口或改 `conf/server.xml` / compose 的端口映射 |
| F2 | `/health` 返回 503，`db` 字段是 `Communications link failure` | `docker compose ps`、`db.properties` 的 host | 数据库没起来或 host 写成了 `localhost`（容器里应为服务名 `db`） |
| F3 | 部署后 404，日志里没有应用名 | `${CATALINA_HOME}/webapps`、`logs/catalina.out` | WAR 名与上下文路径不一致；确认访问 `/shop-ledger/...` |
| F4 | 启动报 `NoClassDefFoundError: javax/servlet/Servlet` | Tomcat 版本 | 用了 Tomcat 10+，换回 9.0.x |
| F5 | WAR 放进 webapps 但目录没解压 | 文件权限、`logs/catalina.out` | 确认 WAR 完整、`webapps` 可写，必要时删除旧的解压目录 |
