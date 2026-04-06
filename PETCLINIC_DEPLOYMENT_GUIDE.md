# Spring Boot Pet Clinic - Azure DevOps CI/CD Deployment Guide

## Table of Contents
1. [Quick Start](#quick-start)
2. [Application Architecture](#application-architecture)
3. [Database Configuration](#database-configuration)
4. [Deployment Environments](#deployment-environments)
5. [Local Testing](#local-testing)
6. [Troubleshooting](#troubleshooting)
7. [Performance Tuning](#performance-tuning)

---

## Quick Start

### Prerequisites
- Java 17+
- Maven 3.6+
- Docker & Docker Compose
- Azure DevOps account with project
- Build agent running on Linux

### 1. Clone and Setup Repository

```bash
# Clone the Pet Clinic repository
git clone https://github.com/spring-projects/spring-petclinic.git
cd spring-petclinic

# Verify Java version
java -version  # Should be 17+

# Test Maven build locally
mvn clean package -DskipTests
```

### 2. Copy Pipeline Files

```bash
# Copy the pipeline YAML to repository root
cp petclinic-azure-pipeline.yml azure-pipelines.yml

# Copy Dockerfile
cp Dockerfile .

# Create application profiles
mkdir -p src/main/resources
cp application-staging.properties src/main/resources/
cp application-production.properties src/main/resources/
```

### 3. Create Application Profiles

**src/main/resources/application-staging.properties:**
```properties
# Staging configuration
spring.datasource.url=jdbc:mysql://staging-db:3306/petclinic
spring.datasource.username=petclinic
spring.datasource.password=${DB_PASSWORD}
spring.jpa.hibernate.ddl-auto=validate
spring.h2.console.enabled=true
server.port=8080
logging.level.root=INFO
logging.level.org.springframework.web=INFO
```

**src/main/resources/application-production.properties:**
```properties
# Production configuration
spring.datasource.url=jdbc:mysql://prod-db:3306/petclinic
spring.datasource.username=petclinic
spring.datasource.password=${DB_PASSWORD}
spring.jpa.hibernate.ddl-auto=validate
spring.h2.console.enabled=false
server.port=8080
logging.level.root=WARN
logging.level.org.springframework.web=INFO
management.endpoints.web.exposure.include=health,info,metrics
```

### 4. Configure Maven Settings

Create `maven-settings.xml` for Nexus/Artifactory:

```xml
<settings>
  <servers>
    <server>
      <id>central</id>
      <username>${NEXUS_USERNAME}</username>
      <password>${NEXUS_PASSWORD}</password>
    </server>
  </servers>
  
  <profiles>
    <profile>
      <id>nexus</id>
      <repositories>
        <repository>
          <id>central</id>
          <name>Nexus Repository</name>
          <url>http://nexus-server:8081/repository/maven-central/</url>
        </repository>
      </repositories>
    </profile>
  </profiles>
  
  <activeProfiles>
    <activeProfile>nexus</activeProfile>
  </activeProfiles>
</settings>
```

Upload to Azure DevOps Secure Files.

---

## Application Architecture

### Components

```
Spring Boot Pet Clinic Application
│
├─ Controllers (REST & MVC)
│  ├─ OwnerController
│  ├─ PetController
│  ├─ VisitController
│  └─ VetController
│
├─ Services (Business Logic)
│  └─ ClinicService
│
├─ Repositories (Data Access - JPA)
│  ├─ OwnerRepository
│  ├─ PetRepository
│  └─ VetRepository
│
├─ Database
│  ├─ H2 (Development - default)
│  ├─ MySQL (Staging/Production)
│  └─ PostgreSQL (Alternative)
│
├─ UI (Thymeleaf Templates)
│  └─ HTML Templates in src/main/resources/templates/
│
└─ Monitoring
   └─ Spring Actuator Endpoints
      ├─ /actuator/health
      ├─ /actuator/info
      └─ /actuator/metrics
```

### Key Technologies
- **Framework**: Spring Boot 3.4.0
- **Java**: OpenJDK 17
- **Build Tool**: Maven 3.6+
- **Web Framework**: Spring MVC
- **Data Access**: Spring Data JPA
- **Database**: H2 (dev), MySQL (staging/prod)
- **UI**: Thymeleaf, Bootstrap 5
- **Caching**: Caffeine Cache

---

## Database Configuration

### Development (H2 - Default)

**Automatic Setup**: Pet Clinic creates H2 database automatically on startup.

```bash
# Access H2 Console
curl http://localhost:8080/h2-console

# H2 Configuration (application.properties)
database=h2
spring.h2.console.enabled=true
spring.datasource.url=jdbc:h2:mem:testdb
spring.datasource.driverClassName=org.h2.Driver
```

### Staging/Production (MySQL)

**Database Setup**:

```bash
# SSH to database server
mysql -u root -p

# Create database and user
CREATE DATABASE petclinic;
CREATE USER 'petclinic'@'%' IDENTIFIED BY 'secure-password';
GRANT ALL PRIVILEGES ON petclinic.* TO 'petclinic'@'%';
FLUSH PRIVILEGES;

# Initialize schema
mysql -u petclinic -p petclinic < src/main/resources/db/mysql/schema.sql
mysql -u petclinic -p petclinic < src/main/resources/db/mysql/data.sql
```

**Environment Variables on VMs**:

```bash
# Set database connection environment variables
export DB_HOST=mysql.example.com
export DB_PORT=3306
export DB_NAME=petclinic
export DB_USERNAME=petclinic
export DB_PASSWORD=$(aws secretsmanager get-secret-value --secret-id petclinic-db-password --query SecretString --output text)
```

**Connection String in Application**:

```properties
# application-staging.properties
spring.datasource.url=jdbc:mysql://${DB_HOST}:${DB_PORT}/${DB_NAME}?useSSL=true&serverTimezone=UTC
spring.datasource.username=${DB_USERNAME}
spring.datasource.password=${DB_PASSWORD}
spring.datasource.driver-class-name=com.mysql.cj.jdbc.Driver

# Connection pooling
spring.datasource.hikari.maximum-pool-size=20
spring.datasource.hikari.minimum-idle=5
spring.datasource.hikari.connection-timeout=30000
```

### PostgreSQL Alternative

```properties
# application-postgres.properties
spring.datasource.url=jdbc:postgresql://${DB_HOST}:5432/${DB_NAME}
spring.datasource.username=${DB_USERNAME}
spring.datasource.password=${DB_PASSWORD}
spring.datasource.driver-class-name=org.postgresql.Driver
spring.jpa.database-platform=org.hibernate.dialect.PostgreSQLDialect
```

---

## Deployment Environments

### Staging Environment

**Staging VM Setup**:

```bash
# SSH to staging VM
ssh ubuntu@staging-vm

# Create application user
sudo useradd -m -s /bin/bash petclinic

# Setup directories
sudo mkdir -p /opt/petclinic
sudo mkdir -p /var/log/petclinic
sudo mkdir -p /opt/backups/petclinic
sudo chown -R petclinic:petclinic /opt/petclinic /var/log/petclinic /opt/backups/petclinic

# Install Java 17
sudo apt-get update
sudo apt-get install -y openjdk-17-jdk

# Create systemd service (optional)
sudo tee /etc/systemd/system/petclinic-staging.service > /dev/null <<EOF
[Unit]
Description=Spring Boot Pet Clinic Staging
After=network.target mysql.service

[Service]
Type=simple
User=petclinic
WorkingDirectory=/opt/petclinic
ExecStart=/usr/bin/java -Xmx1024m -jar petclinic.jar \
  --spring.profiles.active=staging \
  --spring.datasource.url=jdbc:mysql://staging-db:3306/petclinic
Restart=on-failure
RestartSec=10
StandardOutput=append:/var/log/petclinic/petclinic.log
StandardError=append:/var/log/petclinic/petclinic.log

[Install]
WantedBy=multi-user.target
EOF

# Enable service
sudo systemctl daemon-reload
sudo systemctl enable petclinic-staging
```

**Staging Verification**:

```bash
# Check if running
systemctl status petclinic-staging

# View logs
tail -50 /var/log/petclinic/petclinic.log

# Health check
curl http://localhost:8080/actuator/health

# Test endpoints
curl http://localhost:8080/
curl http://localhost:8080/vets.html
curl http://localhost:8080/owners/find.html
```

### Production Environment

**Production VM Setup** (Similar to Staging):

```bash
# Create production service
sudo tee /etc/systemd/system/petclinic-prod.service > /dev/null <<EOF
[Unit]
Description=Spring Boot Pet Clinic Production
After=network.target mysql.service

[Service]
Type=simple
User=petclinic
WorkingDirectory=/opt/petclinic
ExecStart=/usr/bin/java \
  -Xmx2048m \
  -Xms512m \
  -XX:+UseG1GC \
  -XX:MaxGCPauseMillis=200 \
  -jar petclinic.jar \
  --spring.profiles.active=production
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

# Start production
sudo systemctl daemon-reload
sudo systemctl enable petclinic-prod
sudo systemctl start petclinic-prod
```

**Production Monitoring**:

```bash
# Monitor health
watch -n 5 'curl -s http://localhost:8080/actuator/health | jq .'

# Monitor metrics
curl http://localhost:8080/actuator/metrics | jq .

# Monitor process
ps aux | grep java

# Monitor logs
tail -f /var/log/petclinic/petclinic.log
```

---

## Local Testing

### Build & Run Locally

```bash
# Build with Maven
mvn clean package

# Run with default H2 database
java -jar target/spring-petclinic-3.4.0-SNAPSHOT.jar

# Run with specific profile
java -jar target/spring-petclinic-3.4.0-SNAPSHOT.jar --spring.profiles.active=mysql

# Run on different port
java -jar target/spring-petclinic-3.4.0-SNAPSHOT.jar --server.port=9090
```

### Docker Local Testing

```bash
# Build Docker image locally
docker build -t petclinic:latest .

# Run container with H2 (for testing)
docker run -d \
  --name petclinic-test \
  -p 8080:8080 \
  petclinic:latest

# View logs
docker logs -f petclinic-test

# Health check
docker exec petclinic-test curl http://localhost:8080/actuator/health

# Stop container
docker stop petclinic-test
docker rm petclinic-test
```

### Docker Compose for Full Stack

```bash
# Create docker-compose.yml for testing
docker-compose -f docker-compose.yml up

# Verify services
docker-compose ps

# Access Pet Clinic
curl http://localhost:8080

# Stop services
docker-compose down
```

---

## Troubleshooting

### Build Failures

**Maven Compilation Error**:
```bash
# Clear Maven cache
rm -rf ~/.m2/repository

# Rebuild
mvn clean compile -X
```

**SonarQube Analysis Timeout**:
```bash
# Increase timeout in pipeline
# Change: pollingTimeoutSec: "300" to "600"

# Or run SonarQube locally
mvn sonar:sonar -Dsonar.login={TOKEN}
```

### Deployment Issues

**Application Won't Start**:
```bash
# Check logs
tail -100 /var/log/petclinic/petclinic.log

# Check port in use
sudo netstat -tlnp | grep 8080

# Check Java process
ps aux | grep java

# Test JAR manually
java -jar /path/to/petclinic.jar --debug
```

**Database Connection Fails**:
```bash
# Test database connectivity
mysql -u petclinic -p -h ${DB_HOST} -D petclinic -e "SELECT VERSION();"

# Check environment variables
echo $DB_HOST
echo $DB_USERNAME

# Verify schema
mysql -u petclinic -p -h ${DB_HOST} petclinic -e "SHOW TABLES;"
```

**Health Check Fails**:
```bash
# Check if application is listening
curl -v http://localhost:8080/actuator/health

# Check application logs for startup errors
grep -i error /var/log/petclinic/petclinic.log | tail -20

# Verify Spring Boot actuator is enabled
curl http://localhost:8080/actuator
```

### Performance Issues

**High CPU Usage**:
```bash
# Monitor process
top -p $(pgrep -f "java.*petclinic")

# Check GC logs
java -jar petclinic.jar \
  -Xloggc:/var/log/petclinic/gc.log \
  -XX:+PrintGCDetails \
  -XX:+PrintGCTimeStamps
```

**High Memory Usage**:
```bash
# Increase heap size
java -Xmx4096m -Xms2048m -jar petclinic.jar

# Monitor memory
curl http://localhost:8080/actuator/metrics/jvm.memory.usage | jq .
```

**Slow Database Queries**:
```properties
# Enable query logging
spring.jpa.show-sql=true
spring.jpa.properties.hibernate.generate_statistics=true
logging.level.org.hibernate.stat=DEBUG
```

---

## Performance Tuning

### JVM Settings

```bash
# Optimized for 2GB heap
java -Xmx2048m \
  -Xms512m \
  -XX:+UseG1GC \
  -XX:MaxGCPauseMillis=200 \
  -XX:+ParallelRefProcEnabled \
  -XX:G1NewCollectionPercentage=30 \
  -jar petclinic.jar

# For larger deployments (4GB heap)
java -Xmx4096m \
  -Xms2048m \
  -XX:+UseG1GC \
  -XX:MaxGCPauseMillis=200 \
  -XX:InitialHeapSize=2048M \
  -XX:+HeapDumpOnOutOfMemoryError \
  -XX:HeapDumpPath=/var/log/petclinic/heapdump.hprof \
  -jar petclinic.jar
```

### Database Optimization

```properties
# Connection pooling
spring.datasource.hikari.maximum-pool-size=30
spring.datasource.hikari.minimum-idle=10
spring.datasource.hikari.idle-timeout=600000
spring.datasource.hikari.max-lifetime=1800000

# Query optimization
spring.jpa.properties.hibernate.jdbc.batch_size=20
spring.jpa.properties.hibernate.order_inserts=true
spring.jpa.properties.hibernate.order_updates=true
```

### Caching Configuration

```properties
# Enable Spring Cache
spring.cache.type=caffeine
spring.cache.caffeine.spec=maximumSize=1000,expireAfterWrite=600s

# Cache warming (if needed)
spring.cache.cache-names=owners,pets,vets,specialties
```

### Monitoring & Metrics

```bash
# Access metrics endpoint
curl http://localhost:8080/actuator/metrics

# Specific metrics
curl http://localhost:8080/actuator/metrics/jvm.memory.usage
curl http://localhost:8080/actuator/metrics/http.server.requests
curl http://localhost:8080/actuator/metrics/db.connection.active

# Export to Prometheus format
curl http://localhost:8080/actuator/prometheus
```

---

## Kubernetes Deployment (Optional)

Pet Clinic can also be deployed to Kubernetes:

```bash
# Apply Pet Clinic manifests
kubectl apply -f k8s/

# Check deployment status
kubectl get deployment,pod,svc

# Access application
kubectl port-forward svc/petclinic 8080:8080

# View logs
kubectl logs -f deployment/petclinic
```

See `k8s/petclinic.yml` in repository for manifests.

---

## Support & Resources

- **Pet Clinic Repository**: https://github.com/spring-projects/spring-petclinic
- **Spring Boot Docs**: https://docs.spring.io/spring-boot/
- **Azure DevOps**: https://docs.microsoft.com/azure/devops/
- **Docker Docs**: https://docs.docker.com/
- **MySQL Docs**: https://dev.mysql.com/doc/

---

## Maintenance Schedule

| Task | Frequency | Notes |
|------|-----------|-------|
| Update Spring Boot | Quarterly | Test in staging first |
| Update Dependencies | Quarterly | Run SonarQube after |
| Backup Database | Daily | Automated via scripts |
| Review Logs | Weekly | Check for errors |
| Health Check | Continuous | Automated in pipeline |
| Performance Review | Monthly | Check metrics & GC |

---

**Last Updated**: 2024-04-06  
**Version**: 1.0  
**Maintained by**: DevOps Team
