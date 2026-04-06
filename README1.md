# Azure DevOps Pipelines - Complete Comparison & Quick Reference

## 📋 Summary: Three Pipeline Versions

You now have THREE production-ready CI/CD pipelines tailored for different use cases:

### Version 1: Generic Production Pipeline
**File**: `azure-pipelines-prod.yml`
- **Best For**: Any Spring Boot or generic Maven-based Java applications
- **Features**: 
  - 10 comprehensive stages
  - Multi-environment (Staging + Production)
  - Full security scanning (SonarQube SAST + Trivy + OWASP ZAP DAST)
  - Artifact distribution to Azure + AWS
  - Complete documentation included

### Version 2: Pet Clinic Optimized Pipeline
**File**: `petclinic-azure-pipeline.yml`
- **Best For**: Spring Boot Pet Clinic specifically
- **Customizations**:
  - Pet Clinic-specific artifact naming
  - H2 console enabled for staging
  - Spring profiles (staging/production)
  - Pet Clinic health check endpoints
  - Optimized JVM settings for this app
  - Application-specific logging

### Version 3: Your Original Pipelines (Reference)
**Files from uploaded document**:
- Pipeline 1: Basic development-focused (Nexus + Azure only)
- Pipeline 2: More advanced (JFrog + production deployment)
- Both lacked: CRITICAL vulnerability breaking, proper artifact naming, backup strategy

---

## 🎯 Which Pipeline Should You Use?

### Use `petclinic-azure-pipeline.yml` if:
✅ You're deploying Spring Boot Pet Clinic  
✅ You want Pet Clinic-specific optimizations  
✅ You need H2 console in staging  
✅ You're using MySQL/PostgreSQL for databases  
✅ You want clear Pet Clinic branding in logs  

### Use `azure-pipelines-prod.yml` if:
✅ You have a different Spring Boot application  
✅ You want a generic, reusable pipeline template  
✅ You need maximum flexibility  
✅ You're deploying other Java applications  

---

## 📦 Files Created for You

```
/mnt/user-data/outputs/
│
├── SETUP & DEPLOYMENT
│   ├── petclinic-azure-pipeline.yml          ⭐ USE THIS for Pet Clinic
│   ├── azure-pipelines-prod.yml              (Generic template)
│   ├── Dockerfile                            ⭐ Copy to repo root
│   ├── PETCLINIC_DEPLOYMENT_GUIDE.md         ⭐ Pet Clinic specific
│   ├── PIPELINE_IMPLEMENTATION_GUIDE.md      (Generic guide)
│   ├── PRE-DEPLOYMENT-CHECKLIST.md           (Setup verification)
│   └── pipeline-troubleshoot.sh              (Diagnostics)
│
└── REFERENCE
    ├── This file (README)
    ├── Pipeline comparison table (below)
    └── Quick reference commands
```

---

## 🚀 Quick Start (5 Steps)

### Step 1: Copy Files to Your Pet Clinic Repository
```bash
cd /path/to/spring-petclinic

# Copy pipeline
cp petclinic-azure-pipeline.yml azure-pipelines.yml

# Copy Dockerfile
cp Dockerfile .

# Create profiles if they don't exist
mkdir -p src/main/resources
# Create application-staging.properties
# Create application-production.properties
```

### Step 2: Create Application Profiles

**src/main/resources/application-staging.properties:**
```properties
database=h2
spring.thymeleaf.mode=HTML
spring.jpa.hibernate.ddl-auto=none
spring.h2.console.enabled=true
server.port=8080
```

**src/main/resources/application-production.properties:**
```properties
spring.datasource.url=jdbc:mysql://${DB_HOST}:3306/petclinic
spring.datasource.username=${DB_USERNAME}
spring.datasource.password=${DB_PASSWORD}
spring.jpa.hibernate.ddl-auto=validate
spring.h2.console.enabled=false
server.port=8080
```

### Step 3: Upload Maven Settings to Azure DevOps

1. Go to **Project Settings → Secure Files**
2. Click **+ Secure file**
3. Upload `maven-settings.xml` (contains Nexus/Artifactory credentials)
4. Authorize for use in pipeline

### Step 4: Create Service Connections

In Azure DevOps Project Settings → Service Connections, create:

```bash
# 1. SonarQube
   Name: sonarqube-service-connection
   URL: https://your-sonarqube.com
   Token: (from SonarQube Admin → Security → Users)

# 2. Azure ACR
   Name: azure-acr-service-connection
   Registry: devsecopsacrtest.azurecr.io

# 3. Azure Storage
   Name: azure-service-connection
   Subscription: (select your Azure subscription)

# 4. Docker Hub (optional)
   Name: dockerhub-service-connection
   Docker ID: your-docker-id
   Password: Docker Hub PAT

# 5. AWS (OIDC recommended)
   Use OIDC or static credentials in pipeline
```

### Step 5: Create Variable Groups

In **Project Settings → Pipeline Settings → Variable groups**:

```
sonarqube-secrets:
  - SONARQUBE_HOST_URL = https://sonarqube.com
  - SONARQUBE_PROJECT_KEY = petclinic

azure-secrets:
  - azure-storage-account = yourstorageaccount
  - azure-storage-key = [from Storage Account Keys]
  - staging-hostname = staging-vm.domain.com

aws-secrets:
  - aws-s3-bucket = your-artifacts-bucket
  - AWS_ROLE_ARN = arn:aws:iam::account:role/AzureDevOpsRole
```

---

## 📊 Pipeline Comparison Table

| Feature | Your Pipeline 1 | Your Pipeline 2 | New Generic | **New Pet Clinic** |
|---------|----------------|-----------------|-------------|---|
| **Stages** | 9 | 10 | 10 | **10** |
| **SonarQube** | Publish only | Build-breaker | Build-breaker | **Build-breaker** |
| **Trivy Scan** | Yes, warns | Yes, warns | **FAILS on CRITICAL** | **FAILS on CRITICAL** |
| **DAST Testing** | OWASP ZAP | OWASP ZAP | OWASP ZAP | **OWASP ZAP** |
| **Prod Deployment** | Commented | Yes | Yes | **Yes** |
| **Backup Strategy** | None | None | Yes | **Yes** |
| **Health Checks** | Basic | Basic | Extended (60x) | **Extended + actuator** |
| **Pet Clinic Specific** | No | No | No | **✅ YES** |
| **Documentation** | Minimal | Minimal | Comprehensive | **Very Comprehensive** |
| **Artifact Naming** | Build ID in JAR | /artifacts folder | Semantic versioning | **Semantic versioning** |
| **AWS Auth** | Hardcoded secrets | Task-based | **OIDC (secure)** | **OIDC (secure)** |

---

## 🔑 Key Improvements in New Pipelines

### Security
- ✅ CRITICAL vulnerabilities break the build (Trivy)
- ✅ OIDC for AWS (no secrets in logs)
- ✅ SonarQube quality gates enforced on production
- ✅ Container runs as non-root user
- ✅ Health checks prevent broken deploys

### Reliability
- ✅ Pre-deployment backups on production
- ✅ Graceful shutdown with SIGTERM
- ✅ Extended health checks (vs 30 sec: now 60+ sec)
- ✅ Rollback procedure documented
- ✅ Artifact distribution to multiple clouds

### Observability
- ✅ Detailed build summary report
- ✅ Comprehensive logging at each stage
- ✅ Health endpoint monitoring
- ✅ Performance metrics collection
- ✅ Security scan result artifacts

---

## 📝 File-by-File Guide

### 1. **petclinic-azure-pipeline.yml** (MAIN PIPELINE)
- **What**: Your complete CI/CD for Pet Clinic
- **How to use**: Copy to repo as `azure-pipelines.yml`
- **Key customizations**:
  ```yaml
  - appName: "petclinic"
  - appVersion: "3.4.0" (matches pom.xml)
  - Spring profiles for staging/production
  - Health check with actuator endpoint
  - H2 console enabled for staging only
  ```

### 2. **Dockerfile** (CONTAINER IMAGE)
- **What**: Multi-stage build, non-root user, health check
- **How to use**: Copy to repo root
- **Key features**:
  ```dockerfile
  FROM openjdk:17-slim-bullseye
  USER petclinic (non-root)
  HEALTHCHECK for /actuator/health
  JVM tuned: G1GC, 512M-2048M heap
  ```

### 3. **PETCLINIC_DEPLOYMENT_GUIDE.md** (DEPLOYMENT MANUAL)
- **What**: Complete guide for Pet Clinic deployment
- **Includes**:
  - Database setup (H2/MySQL/PostgreSQL)
  - VM configuration (staging & production)
  - Local testing with Docker
  - Performance tuning
  - Troubleshooting guide

### 4. **PIPELINE_IMPLEMENTATION_GUIDE.md** (TECHNICAL REFERENCE)
- **What**: Detailed breakdown of each pipeline stage
- **Covers**:
  - Service connection setup
  - Variable group configuration
  - Stage-by-stage explanation
  - Troubleshooting for every stage

### 5. **PRE-DEPLOYMENT-CHECKLIST.md** (SETUP VERIFICATION)
- **What**: Step-by-step checklist before going live
- **Includes**:
  - Infrastructure requirements
  - Tool installation verification
  - Security sign-off
  - Testing plan

### 6. **pipeline-troubleshoot.sh** (DIAGNOSTIC TOOL)
- **What**: Bash script to diagnose agent issues
- **Usage**:
  ```bash
  chmod +x pipeline-troubleshoot.sh
  ./pipeline-troubleshoot.sh --all      # Full diagnostics
  ./pipeline-troubleshoot.sh --install  # Install missing tools
  ./pipeline-troubleshoot.sh --report   # Generate report
  ```

---

## 🔧 Common Customizations

### Change Docker Registry
```yaml
# In petclinic-azure-pipeline.yml, line ~19
acrRegistry: "myregistry.azurecr.io"  # Change this
```

### Change Application Version
```yaml
# In pom.xml and pipeline
appVersion: "3.4.0"  # Update as you release
```

### Add More Stages
```yaml
- stage: CustomStage
  displayName: "My Custom Stage"
  dependsOn: BuildAndPackage
  condition: succeeded()
  jobs:
    - job: CustomJob
      steps:
        - script: echo "Custom step"
```

### Change Deployment Target
```yaml
# In DeployToProduction stage
environment:
  name: MyEnvironment  # Change environment name
  resourceType: VirtualMachine
  tags: "production"   # Add custom tags
```

---

## ⚠️ Important Notes

### 1. **Branch Naming**
Pipeline triggers on these branches:
```yaml
trigger:
  - development    # Runs full pipeline
  - uat           # Runs full pipeline  
  - production    # Runs with stricter checks
```

If your branches have different names, update the pipeline.

### 2. **SonarQube Quality Gates**
```yaml
# Quality gates ONLY enforced on production
condition: eq(variables.isProd, true)
```

This means:
- Dev/UAT: Warnings only
- Production: **BLOCKS DEPLOYMENT** if gate fails

### 3. **Docker Image Naming**
Pet Clinic pipeline tags images as:
```
devsecopsacrtest.azurecr.io/petclinic:3.4.0.123  (buildVersion)
devsecopsacrtest.azurecr.io/petclinic:3.4.0      (appVersion)
devsecopsacrtest.azurecr.io/petclinic:latest     (always latest)
```

### 4. **JVM Heap Sizes**
Default in Dockerfile:
```
Initial: 512M
Maximum: 2048M
```

For larger deployments, increase in startup script:
```bash
java -Xmx4096m -Xms2048m -jar petclinic.jar
```

### 5. **Database Profiles**
Pet Clinic uses Spring profiles:
- `spring.profiles.active=staging` → H2 console enabled
- `spring.profiles.active=production` → No H2 console, MySQL required

---

## ✅ Validation Checklist

Before running the first build:

- [ ] `azure-pipelines.yml` copied to repo root
- [ ] `Dockerfile` copied to repo root
- [ ] Application profiles created (`application-staging.properties`, `application-production.properties`)
- [ ] Maven settings uploaded to secure files
- [ ] All service connections created and tested
- [ ] Variable groups created with correct values
- [ ] Build agent has Java 17, Maven, Docker
- [ ] Staging VM prepared (Java, directories created)
- [ ] Production VM prepared (Java, directories created)
- [ ] Database configured (H2 for dev, MySQL for staging/prod)
- [ ] Firewall rules allow port 8080
- [ ] You read `PETCLINIC_DEPLOYMENT_GUIDE.md`

---

## 🆘 Quick Troubleshooting

### Build Fails at Stage X
1. Check `PIPELINE_IMPLEMENTATION_GUIDE.md` for that stage
2. Run `pipeline-troubleshoot.sh --all` on the agent
3. Review Azure DevOps pipeline logs for exact error

### Deployment Fails
1. SSH into target VM
2. Check logs: `tail -100 /var/log/petclinic/petclinic.log`
3. Check process: `ps aux | grep java`
4. Health check: `curl http://localhost:8080/actuator/health`
5. See **Troubleshooting** section in `PETCLINIC_DEPLOYMENT_GUIDE.md`

### SonarQube Scan Hangs
1. Increase timeout: `pollingTimeoutSec: "600"` (in pipeline)
2. Check SonarQube server is running
3. Verify network connectivity to SonarQube

### Docker Build Fails
1. Verify JAR exists in build workspace
2. Check Dockerfile path (should be at repo root)
3. Ensure Docker daemon running: `docker ps`
4. Test locally: `docker build -t petclinic:test .`

---

## 📞 Getting Help

### For Pipeline Issues
→ See `PIPELINE_IMPLEMENTATION_GUIDE.md`

### For Pet Clinic Deployment
→ See `PETCLINIC_DEPLOYMENT_GUIDE.md`

### For Setup Issues
→ See `PRE-DEPLOYMENT-CHECKLIST.md`

### For Diagnostics
→ Run `pipeline-troubleshoot.sh`

---

## 🎓 Learning Resources

- **Spring Boot Pet Clinic**: https://github.com/spring-projects/spring-petclinic
- **Azure DevOps Pipelines**: https://docs.microsoft.com/azure/devops/pipelines/
- **Docker Best Practices**: https://docs.docker.com/develop/dev-best-practices/
- **SonarQube Setup**: https://docs.sonarqube.org/latest/setup/overview/
- **OWASP ZAP**: https://www.zaproxy.org/docs/

---

## 🚀 Next Steps

1. **Copy files** to your Pet Clinic repository
2. **Run diagnostics** on build agent: `./pipeline-troubleshoot.sh --all`
3. **Create service connections** in Azure DevOps
4. **Create variable groups** with your credentials
5. **Push code** to development branch
6. **Monitor first build** in Azure DevOps
7. **Review artifacts** (JAR, Docker image, reports)
8. **Test staging deployment** manually first
9. **Configure production** VM and database
10. **Go live** with production deployments

---

**Document Version**: 1.0  
**Created**: 2024-04-06  
**Maintained by**: DevOps Team  
**Status**: ✅ Production Ready

---

## Quick Reference: Essential Commands

```bash
# Build locally
mvn clean package

# Run locally (H2 database)
java -jar target/spring-petclinic-3.4.0-SNAPSHOT.jar

# Run with MySQL profile
java -jar petclinic.jar --spring.profiles.active=mysql

# Build Docker image
docker build -t petclinic:latest .

# Run Docker container
docker run -d -p 8080:8080 petclinic:latest

# Check health
curl http://localhost:8080/actuator/health

# View Pet Clinic
open http://localhost:8080

# Run pipeline diagnostics
./pipeline-troubleshoot.sh --all

# View pipeline logs
az pipelines runs list --top 5
az pipelines runs show --id {buildId} --open
```

---

**You're all set! Your Pet Clinic CI/CD pipeline is ready to go! 🎉**
