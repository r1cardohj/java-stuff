# Java-stuff

一个简化 Maven / Spring Boot 项目创建和运行的 Shell 脚本。

## 依赖

- `mvn` (Maven)
- `curl`（创建 Spring Boot 项目时需要）
- `unzip`（创建 Spring Boot 项目时需要）

## 安装

将 `maven.sh` 加入系统 `PATH`，或创建别名：

```bash
chmod +x maven.sh
sudo ln -s $(pwd)/maven.sh /usr/local/bin/maven
```

## 使用说明

### 创建普通 Maven 项目

```bash
$ maven start --quick
Detected Java version: 17
input your groupId(com.example): com.example
input your artifactId(my-first-app): first-app
```

会在当前目录下新建 `first-app/` 目录，内部包含完整的项目结构和 Maven Wrapper。

### 创建 Spring Boot 项目

```bash
$ maven start --spring
Detected Java version: 17

Select Spring Boot version:
  [1] Spring Boot 3 (3.5.14.RELEASE)
  [2] Spring Boot 4 (4.0.6.RELEASE) - default
input your choice [1/2]:

Select dependencies (press Enter for N / type y to include):
  Spring Web         - RESTful APIs / Web apps         [y/N]:
  Lombok             - Reduce boilerplate code         [y/N]: y
  MyBatis            - SQL persistence framework       [y/N]: y
  Spring Data JPA    - ORM data access                 [y/N]:
  MySQL Driver       - MySQL database driver           [y/N]:
  Spring Data Redis  - Redis data access               [y/N]:
  Spring Security    - Authentication / Authorization  [y/N]:
  Thymeleaf          - Server-side HTML templates      [y/N]:
```

支持交互式选择 Spring Boot 大版本（3 或 4）以及常用依赖，回车默认不选。

### 运行项目

```bash
$ cd first-app
$ maven run
```

- **Spring Boot 项目**：自动执行 `spring-boot:run`
- **普通 Maven 项目**：自动搜索 `src/main/java` 中的 `main` 方法，编译后运行；若存在多个 `main` 方法，会列出供你选择

### 指定 Java 版本

脚本默认自动检测系统当前的 Java 版本。如需覆盖，使用 `--java-version`：

```bash
$ maven start --quick --java-version 21
$ maven start --spring --java-version 11
```

## 参数说明

- `groupId` 和 `artifactId` 支持交互式输入，直接回车使用默认值 `com.example` / `my-first-app`
- `--java-version` 可手动指定项目 Java 版本（默认自动检测）
- Spring Boot 版本默认最新 4.x，可选 3.x
