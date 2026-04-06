# Production-Grade Azure DevOps Pipeline Guide

## Overview

This pipeline implements a complete CI/CD workflow for a Spring Boot application with enterprise-grade security, testing, and deployment practices. It covers:

- **Source Code Analysis** → SonarQube SAST with quality gates
- **Build & Package** → Maven with artifact staging
- **Container Security** → Docker build + Trivy vulnerability scanning
- **Registry Push** → Azure ACR + Docker Hub
- **Artifact Distribution** → Azure Blob Storage + AWS S3
- **Staging Deployment** → VM-based JAR deployment + health checks
- **Security Testing** → OWASP ZAP DAST scanning
- **Production Deployment** → Multi-stage rollout with backup & verification

---

## Prerequisites & Setup

### 1. Azure DevOps Organization & Project

```bash
# Create a new project in Azure DevOps
# Go to: https://dev.azure.com/{organization}/{project}
```

### 2. Service Connections

You need to create the following service connections in Azure DevOps:

#### A. SonarQube Service Connection
```
Name: sonarqube-service-connection
Type: Generic Service Connection
Server URL: https://your-sonarqube-instance.com
Authentication: Personal Access Token (from SonarQube)
```

**Steps:**
1. In SonarQube, generate a token: Administration → Security → Users → Generate token
2. In Azure DevOps: Project Settings → Service Connections → New Service Connection → Generic
3. Paste the token as the password

#### B. Azure ACR Service Connection
```
Name: azure-acr-service-connection
Type: Docker Registry
Registry Type: Azure Container Registry
Azure Subscription: (select your subscription)
Azure Container Registry: devsecopsacrtest
```

#### C. Docker Hub Service Connection
```
Name: dockerhub-service-connection
Type: Docker Registry
Registry Type: Docker Hub
Docker ID: (your Docker Hub username)
Password: (Docker Hub PAT)
```

#### D. Azure Storage Service Connection
```
Name: azure-service-connection
Type: Azure Resource Manager
Subscription: (select your subscription)
Resource Group: (select your resource group)
```

#### E. AWS Credentials (OIDC - Recommended)

**Option 1: OIDC Authentication (No Secrets in Logs)**
```bash
# In AWS IAM, create a OIDC Identity Provider
# Provider URL: https://vstoken.dev.azure.com/{organization}/_apis/oidc

# Create an IAM Role that trusts Azure DevOps
# Trust Relationship:
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::{account}:oidc-provider/vstoken.dev.azure.com/{org}"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "vstoken.dev.azure.com/{org}:aud": "api://AzureADTokenExchange",
          "vstoken.dev.azure.com/{org}:sub": "sc://{org}/{project}/{service-connection-id}"
        }
      }
    }
  ]
}

# Attach S3 policy to the role
```

**Option 2: Static Credentials (Use Secret Management)**
- Store AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY as pipeline secrets
- Add to variable groups in Azure DevOps

### 3. Variable Groups

Create two variable groups in Azure DevOps:

#### Variable Group: `sonarqube-secrets`
```
SONARQUBE_HOST_URL: https://your-sonarqube.com
SONARQUBE_PROJECT_KEY: spring-boot-app
```

#### Variable Group: `aws-secrets`
```
AWS_ACCOUNT_ID: 123456789012
aws-s3-bucket: your-artifacts-bucket
AWS_ROLE_ARN: arn:aws:iam::123456789012:role/AzureDevOpsRole (for OIDC)
```

#### Variable Group: `azure-secrets`
```
STORAGE_ACCOUNT_NAME: yourStorageAccount
STORAGE_ACCOUNT_KEY: (generate from Azure Storage account)
```

---

## Pipeline Structure & Stages

### Stage 1: Agent Validation (5 mins)

**Purpose:** Verify build agent has all required tools

**What it does:**
- Displays build information
- Validates Java, Maven, Docker, Terraform, Trivy
- Reports disk space and Docker resources

**Success Criteria:**
- All tools installed and accessible
- Agent OS is Linux
- JDK version is 17+

**Troubleshooting:**
```bash
# On build agent, verify installations:
java -version          # Should be Java 17+
mvn --version          # Maven 3.6+
docker version         # Docker installed
terraform version      # Terraform 1.0+
trivy version          # Trivy for scanning

# If missing:
# Ubuntu/Debian
sudo apt-get update
sudo apt-get install openjdk-17-jdk maven docker.io

# RedHat/CentOS
sudo yum install java-17-openjdk maven docker
```

---

### Stage 2: Static Code Analysis (15 mins)

**Purpose:** Scan source code for vulnerabilities and code quality issues

**What it does:**
1. Downloads Maven settings.xml from secure file
2. Runs SonarQube analysis during Maven build
3. Publishes results to SonarQube dashboard
4. **Production deployments**: Enforces quality gate (build breaks if gate fails)

**Key Configuration:**
```yaml
sonar.exclusions: **/test/**        # Skip tests
sonar.coverage.exclusions: **       # Optional coverage
sonar.quality.gate.wait: true       # Wait for gate result
```

**Success Criteria:**
- All unit tests pass
- No blocker issues
- Code coverage > 70% (configurable)

**Troubleshooting:**
```bash
# If SonarQube analysis fails:
# 1. Check credentials
mvn sonar:sonar -Dsonar.login={token}

# 2. Check network connectivity
curl -u {token}: https://sonarqube-server/api/system/status

# 3. Review SonarQube logs
# In SonarQube: Administration → System → System Logs
```

---

### Stage 3: Build & Publish Artifacts (20 mins)

**Purpose:** Compile, package, and stage the application

**What it does:**
1. Cleans previous builds
2. Downloads and configures Maven settings
3. Compiles source code
4. Runs unit & integration tests
5. Packages as JAR
6. Publishes to Azure Artifacts

**Output:**
- `jar-artifacts`: Full Maven target directory
- `app-jar`: Final `app.jar` (for deployment)

**Troubleshooting:**
```bash
# If Maven build fails:
# 1. Check dependencies
mvn dependency:resolve

# 2. Compile only (skip tests)
mvn clean compile

# 3. View detailed output
mvn clean package -X

# 4. Check for corrupted ~/.m2 cache
rm -rf ~/.m2/repository
mvn clean install

# If settings.xml issues:
# - Verify secure file exists in project
# - Check path in DownloadSecureFile task
# - Ensure .m2 directory exists with 755 permissions
```

---

### Stage 4: Container Build & Security Scan (20 mins)

**Purpose:** Build Docker image and scan for vulnerabilities

**What it does:**
1. Builds Docker image using Dockerfile
2. Scans image for CRITICAL vulnerabilities
3. Scans for HIGH, MEDIUM severities separately
4. **Fails if CRITICAL vulnerabilities found**
5. Publishes scan reports

**Dockerfile Requirements:**
```dockerfile
FROM openjdk:17-slim-bullseye

WORKDIR /app

# Copy JAR from build stage
COPY app.jar app.jar

EXPOSE 8080

ENTRYPOINT ["java", "-jar", "app.jar"]
```

**Trivy Scan Output:**
```json
{
  "ArtifactType": "image",
  "Vulnerabilities": [
    {
      "VulnerabilityID": "CVE-2021-1234",
      "Severity": "CRITICAL",
      "Title": "Remote Code Execution",
      "Description": "..."
    }
  ]
}
```

**Handling Vulnerabilities:**
```bash
# 1. CRITICAL: Must fix before pushing
# Update base image or dependencies

# 2. HIGH: Fix if possible, document if not
# Review trivy-reports artifact for details

# 3. MEDIUM/LOW: Track but don't block
# Create issue for future remediation

# View full report:
trivy image --format json my-image:latest | jq .
```

**Troubleshooting:**
```bash
# If Dockerfile build fails:
# 1. Test locally
docker build -t myapp:test .

# 2. Check file permissions
ls -la Dockerfile

# 3. Verify JAR location
ls -la target/

# If Trivy fails to install:
# Manual install on agent:
wget -qO - https://aquasecurity.github.io/trivy-repo/deb/public.key | sudo apt-key add -
echo "deb https://aquasecurity.github.io/trivy-repo/deb $(lsb_release -sc) main" | sudo tee -a /etc/apt/sources.list.d/trivy.list
sudo apt-get update && sudo apt-get install trivy
```

---

### Stage 5: Push to Registries (10 mins)

**Purpose:** Distribute container image to registries

**What it does:**
1. Logs into Azure ACR
2. Pushes image with version tag and `latest` tag
3. **Dev branch only**: Also pushes to Docker Hub

**Image Naming Convention:**
```
Azure ACR: devsecopsacrtest.azurecr.io/spring-boot-app:1.0.0.123
Docker Hub: docker.io/yourname/spring-boot-app:1.0.0.123 (dev only)
```

**Troubleshooting:**
```bash
# If login fails:
# 1. Check ACR service connection
az acr login --name devsecopsacrtest

# 2. Verify credentials
az account show

# 3. Check image exists locally
docker images | grep spring-boot-app

# If push fails due to size:
docker image prune -a
docker system prune -a
```

---

### Stage 6: Distribute Artifacts (10 mins)

**Purpose:** Copy JAR to cloud storage for backup & deployment

**What it does:**
1. Uploads JAR to Azure Blob Storage
2. Uploads JAR to AWS S3 bucket
3. Sets metadata tags for versioning

**Storage Structure:**
```
Azure Blob: artifacts/spring-boot-app/1.0.0.123/app.jar
AWS S3:     s3://artifacts-bucket/spring-boot-app/1.0.0.123/app.jar
```

**Troubleshooting:**
```bash
# If Azure upload fails:
# 1. Check storage account exists
az storage account show --name yourStorageAccount

# 2. List containers
az storage container list --account-name yourStorageAccount

# 3. Verify SAS key (not account key)
az storage account keys list --name yourStorageAccount

# 4. Test upload locally
az storage blob upload \
  --account-name yourStorageAccount \
  --account-key {key} \
  --container-name artifacts \
  --name test.jar \
  --file ~/test.jar

# If AWS S3 upload fails:
# 1. Check credentials
aws sts get-caller-identity

# 2. Check bucket permissions
aws s3api get-bucket-policy --bucket artifacts-bucket

# 3. Test upload
aws s3 cp test.jar s3://artifacts-bucket/ --region us-east-1
```

---

### Stage 7: Deploy to Staging (10 mins)

**Purpose:** Deploy JAR to staging environment for testing

**What it does:**
1. Downloads JAR artifact
2. Stops existing running JAR process
3. Starts new JAR with Spring profile=staging
4. Performs health check on actuator endpoint

**Deployment VM Requirements:**
- Java 17+ installed
- `/var/log/spring-app/` directory with write permissions
- Port 8080 open

**Health Check Endpoint:**
```bash
curl http://localhost:8080/actuator/health

# Expected response:
{
  "status": "UP",
  "components": {
    "db": { "status": "UP" },
    "diskSpace": { "status": "UP" }
  }
}
```

**Troubleshooting:**
```bash
# If deployment fails:
# 1. SSH into staging VM
ssh ubuntu@staging-vm

# 2. Check Java process
ps aux | grep java

# 3. Check application logs
tail -100 /var/log/spring-app/app.log

# 4. Test JAR manually
java -jar /tmp/app.jar --server.port=8080

# 5. Check port availability
netstat -tln | grep 8080

# Health check not responding:
# - Verify Spring Boot actuator enabled in application.properties
# - management.endpoints.web.exposure.include=health,info,metrics
# - Check database connectivity in logs
# - Increase health check timeout (currently 30 attempts × 2 sec)
```

---

### Stage 8: Security Testing (30 mins)

**Purpose:** Dynamic security testing with OWASP ZAP

**What it does:**
1. Pulls latest OWASP ZAP Docker image
2. Runs baseline scan against staging application
3. Generates HTML and JSON reports
4. Publishes reports as artifacts

**Scan Coverage:**
- SQL injection
- Cross-site scripting (XSS)
- Authentication bypass
- Sensitive data exposure
- Security misconfiguration

**Report Interpretation:**
```bash
# View report
jq '.site[0] | {alerts: (.alerts | length)}' report.json

# Filter by severity
jq '.site[0].alerts[] | select(.riskcode == 3)' report.json  # CRITICAL
```

**Troubleshooting:**
```bash
# If ZAP scan fails to start:
# 1. Check Docker daemon
docker ps

# 2. Pull image manually
docker pull ghcr.io/zaproxy/zaproxy:stable

# 3. Test scan locally
docker run --rm \
  -v $(pwd):/zap/wrk:rw \
  ghcr.io/zaproxy/zaproxy:stable \
  zap-baseline.py -t http://target:8080 -r report.html

# If staging hostname not found:
# - Verify $(STAGING_HOST) variable is set
# - Check DNS resolution: nslookup staging-vm
# - Test connectivity: telnet staging-vm 8080

# If no alerts but still fails:
# - Check ZAP exit code (0 = pass, >0 = issues found)
# - Review HTML report manually for findings
```

---

### Stage 9: Production Deployment (15 mins)

**Purpose:** Deploy to production with backup and verification

**Deployment Strategy:**
1. Creates backup of current running version
2. Graceful shutdown of existing application
3. Starts new JAR with production configuration
4. Performs extended health checks
5. Verifies application is healthy before marking complete

**Production VM Setup:**
```bash
# Create backup directory
sudo mkdir -p /opt/backups/spring-boot-app
sudo chmod 755 /opt/backups/spring-boot-app

# Create log directory
sudo mkdir -p /var/log/spring-app
sudo chmod 755 /var/log/spring-app

# Install Java 17
sudo apt-get install openjdk-17-jdk

# Create systemd service (optional but recommended)
sudo tee /etc/systemd/system/spring-app.service > /dev/null <<EOF
[Unit]
Description=Spring Boot Application
After=network.target

[Service]
Type=simple
User=ubuntu
WorkingDirectory=/opt/app
ExecStart=/usr/bin/java -Xmx2048m -jar /opt/app/app.jar
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF
```

**Java Tuning:**
```bash
# Heap settings for different VM sizes:
# Small (2GB RAM):  -Xms512m -Xmx1024m
# Medium (4GB RAM): -Xms1024m -Xmx2048m
# Large (8GB RAM):  -Xms2048m -Xmx4096m

# GC settings:
-XX:+UseG1GC                    # G1 garbage collector
-XX:MaxGCPauseMillis=200        # Target pause time
-XX:+UnlockDiagnosticVMOptions  # Enable diagnostics
-XX:G1NewCollectionPercentage=30
```

**Troubleshooting:**
```bash
# If production deployment fails:
# 1. SSH to production VM
ssh ubuntu@prod-vm

# 2. Check logs
sudo journalctl -u spring-app -n 50
tail -100 /var/log/spring-app/app.log

# 3. Check process
ps aux | grep java

# 4. Manual rollback
# Stop current: sudo systemctl stop spring-app
# Restore backup: sudo cp /opt/backups/spring-boot-app/backup-*.jar /opt/app/app.jar
# Start old: sudo systemctl start spring-app

# 5. Database migration issues
# Check if Liquibase/Flyway migrations failed
# Review database logs: MySQL, PostgreSQL, etc.

# Health check fails in production:
# - Database connectivity (timeout, credentials)
# - Memory constraints (increase -Xmx)
# - Port conflicts (sudo netstat -tln)
# - Firewall rules (sudo iptables -L)
```

---

### Stage 10: Notification & Summary

**Purpose:** Final status report and artifact summary

**Outputs:**
- Build number, commit hash, trigger info
- Application version and Docker image tag
- Environment (Dev/UAT/Prod)
- Artifact locations

---

## Environment Variables Reference

### Build Variables
```yaml
Build.BuildId              # Unique build number (123)
Build.BuildNumber          # Build name (20240401.1)
Build.SourceBranch         # Git branch (refs/heads/development)
Build.SourceVersion        # Git commit SHA
Build.QueuedBy             # User who queued the build
Agent.Name                 # Build agent hostname
Pipeline.Workspace         # Working directory on agent
```

### Application Variables
```yaml
appName                    # spring-boot-app
global_version             # 1.0.0
appVersion                 # 1.0.0.123 (version.buildId)
imageTag                   # Docker image tag
```

### Conditional Variables
```yaml
isDev                      # true if branch = development
isUAT                      # true if branch = uat
isProd                     # true if branch = production
```

---

## Security Best Practices

### 1. Secret Management
- ✅ Store credentials in Variable Groups (encrypted)
- ❌ Never hardcode secrets in YAML
- ✅ Use OIDC for AWS (no secrets in logs)
- ✅ Mask sensitive values with `##vso[task.setvariable]`

### 2. Credential Handling
```yaml
# Example: Masking AWS credentials
- script: |
    # This hides the value in logs
    echo "##vso[task.setvariable variable=AWS_SECRET;issecret=true]actual-secret"
```

### 3. Code Quality Gates
- ✅ Enforce SonarQube quality gate on production builds
- ✅ Fail on critical vulnerabilities (Trivy)
- ✅ Require all tests to pass
- ✅ Block merges from failing builds

### 4. Container Security
- ✅ Scan images before pushing to registries
- ✅ Use minimal base images (alpine, distroless)
- ✅ Run containers as non-root user
- ✅ Remove build tools from production image

### 5. Deployment Safety
- ✅ Always backup before production deployment
- ✅ Use health checks before marking deployment complete
- ✅ Implement graceful shutdown (SIGTERM handling)
- ✅ Keep rollback procedure documented

---

## Troubleshooting Common Issues

### Build Timeouts
```bash
# Increase timeout in pipeline
timeoutInMinutes: 30  # Increase from default

# Check for hanging processes
ps aux | grep maven

# Kill hanging process
kill -9 {PID}
```

### Docker Image Not Found
```bash
# Ensure Dockerfile exists in repo root
ls -la Dockerfile

# Check JAR path in Dockerfile
# Should match output from Maven build

# Build manually to test
docker build -t test:latest .
```

### Health Check Failures
```bash
# Manual health check
curl -v http://localhost:8080/actuator/health

# Check application startup
tail -50 /var/log/spring-app/app.log

# Enable debug logging in application.properties
logging.level.root=DEBUG
```

### AWS S3 Upload Errors
```bash
# Verify bucket exists
aws s3 ls | grep artifacts-bucket

# Check IAM permissions
aws iam get-user-policy --user-name cicd-user --policy-name s3-upload

# Test S3 access
aws s3 ls s3://artifacts-bucket --region us-east-1
```

---

## Customization Guide

### Adding a New Stage

```yaml
- stage: CustomStage
  displayName: "My Custom Stage"
  dependsOn: BuildAndPublishArtifacts
  condition: and(succeeded(), eq(variables.isDev, true))
  pool:
    name: ProdAgentPool
  
  jobs:
    - job: CustomJob
      displayName: "Custom Job"
      timeoutInMinutes: 10
      
      steps:
        - script: echo "Custom step"
          displayName: "Custom Step"
```

### Modifying Deployment Targets

```yaml
# Change staging endpoint
environment:
  name: Staging
  resourceType: VirtualMachine
  tags: "staging,custom-tag"

# Add more tags for filtering
```

### Adjusting Timeouts

```yaml
# Per stage
timeoutInMinutes: 30

# Per job
timeoutInMinutes: 20

# Per task
timeout: 600  # seconds
```

### Changing Artifact Destinations

```yaml
# Azure Blob Storage
--container-name your-container
--account-name your-storage

# AWS S3
--bucket my-bucket
--region eu-west-1
```

---

## Monitoring & Observability

### Build Pipeline Metrics
- Track pipeline execution time
- Monitor stage duration
- Alert on repeated failures
- Measure artifact sizes

### Application Logs
- Spring Boot application logs: `/var/log/spring-app/app.log`
- Deployment logs: Azure DevOps pipeline output
- Trivy scan logs: `$(Pipeline.Workspace)/trivy-reports/`

### Health Monitoring
```bash
# Once deployed, monitor health endpoint
watch -n 5 'curl -s http://localhost:8080/actuator/health | jq .'

# Monitor disk usage
watch -n 5 'df -h'

# Monitor process
watch -n 5 'ps aux | grep java'
```

---

## Support & Resources

- **Azure DevOps Documentation**: https://docs.microsoft.com/en-us/azure/devops/
- **SonarQube Setup**: https://docs.sonarqube.org/latest/
- **Trivy Documentation**: https://aquasecurity.github.io/trivy/
- **OWASP ZAP**: https://www.zaproxy.org/
- **Azure CLI Reference**: https://docs.microsoft.com/en-us/cli/azure/

---

## Change Log

| Version | Date | Changes |
|---------|------|---------|
| 1.0 | 2024-04-06 | Initial production-grade pipeline |

